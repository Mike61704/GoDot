extends "res://tests/sea_shark_test.gd"
## Exercise interruptions just before contact without spending another minute
## under real-time audio. Only the idle delay is skipped between trials.
const Shark = preload('res://scripts/sea_shark.gd')
var hunter

func step(count:int):
	for i in count:
		hunter.tick(live,world.player.position-Vector3.UP*.84,1.0/60)

func charge():
	live.hurt_until = 0
	hunter.wait = 0
	for i in 360:
		step(1)
		if hunter.phase==Shark.Phase.LUNGE: break
	check(hunter.phase==Shark.Phase.LUNGE,"No lunge to interrupt")
	step(6)

func _run() -> void:
	if not await boot():
		push_error("Startup failed")
		quit(1)
		return
	hunter = live.sea_shark
	world.player.position = SEA
	world.player.velocity = Vector3.ZERO
	for i in 32: await physics_frame
	var player = world.player
	var p:Vector3 = player.position
	var column := Vector2i(202>>4,234>>4)
	var entry = world._cols[column]
	# A diagonal across a chunk corner clips this column for less than
	# a tenth of a block. Both ends are in other, loaded columns.
	var a := Vector3(207.20,88.5,240.75)
	var b := Vector3(208.80,88.5,239.15)
	check(hunter._lane(world,a,b),'Expected open diagonal water')
	world._cols.erase(column)
	check(not hunter._lane(world,a,b),'Bite path skipped unloaded corner')
	world._cols[column] = entry
	for reason in ['wall','unmounted column','placeholder','held','creative','riding','boarding','shore','shallow','stream out']:
		charge()
		var hp:int = live.health
		match reason:
			'wall': WorldRoot.apply_edit_static(world.rd,202,88,233,Blocks.Id.STONE)
			'unmounted column': world._cols.erase(column)
			'placeholder': world._cols[column] = {}
			'held': world.player_held_by_stream = true
			'creative': world._inventory.set_creative(true)
			'riding': live.horse_ride.mounted = true
			'boarding': live.rowboat.mounted = true # still at swim height
			'shore': player.position = p+Vector3.UP*1.6
			'shallow': WorldRoot.apply_edit_static(world.rd,202,86,234,Blocks.Id.SAND)
			'stream out':
				world.regions.erase(Vector2i.ZERO)
				live._physics_process(1.0/60)
				world.regions[Vector2i.ZERO] = world.rd
		step(72)
		check(live.health==hp and hunter.phase==Shark.Phase.IDLE,"Attack survived "+reason)
		world.player_held_by_stream = false
		world._inventory.set_creative(false)
		live.horse_ride.mounted = false
		live.rowboat.mounted = false
		player.position = p
		world._cols[column] = entry
		WorldRoot.apply_edit_static(world.rd,202,88,233,Blocks.Id.WATER)
		WorldRoot.apply_edit_static(world.rd,202,86,234,Blocks.Id.WATER)
		step(100)
		check(live.health==hp,"Pending bite after "+reason)
	# A placed solid can occlude the body without changing a voxel.
	charge()
	var hp_before:int = live.health
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(4,3,.25)
	wall.add_child(shape)
	wall.position = SEA+Vector3.FORWARD*1.2
	world.add_child(wall)
	await physics_frame
	step(72)
	check(live.health==hp_before and hunter.phase==Shark.Phase.IDLE,'Attack through a physical wall')
	wall.queue_free()
	await physics_frame
	await arc_obstacle()
	await defense()
	await depth_lock()
	await moving_swimmer()
	await evict()
	await close_world()
	if failures==0: print("SEA_SHARK_SAFETY_OK")
	quit(1 if failures else 0)

func arc_obstacle():
	# Sample an open arc, then obstruct only its middle, not the radial attack lane.
	hunter.cancel()
	var original_turn:float = hunter.turn
	hunter.turn = 1
	hunter.wait = 0
	step(100)
	check(hunter.phase==Shark.Phase.CIRCLE,'Missing clear arc')
	var midpoint:Vector3 = hunter.body.position
	hunter.cancel()
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(.65,3,.65)
	wall.add_child(shape)
	wall.position = midpoint
	world.add_child(wall)
	await physics_frame
	hunter.turn = 1
	hunter.wait = 0
	step(1)
	check(hunter.phase==Shark.Phase.CIRCLE,'Obstacle blocked the start, not the arc')
	step(220)
	check(hunter.phase==Shark.Phase.IDLE,'Shark crossed a solid in the middle of its circle')
	hunter.cancel()
	hunter.turn = original_turn
	wall.queue_free()
	await physics_frame

func defense():
	var player = world.player
	var hp:int = live.health
	world._inventory.select_item(202)
	for action in ['sidestep','sword']:
		hunter.wait = 0
		for i in 300:
			step(1)
			if hunter.phase==Shark.Phase.TELL: break
		check(hunter.phase==Shark.Phase.TELL,'Missing warning for '+action)
		step(46)
		if action=='sidestep':
			Input.action_press('move_right')
			for i in 106: await physics_frame
			Input.action_release('move_right')
			check(player.position.x>SEA.x+3 and live.health==hp,'Sidestep failed')
			player.position = SEA
			player.velocity = Vector3.ZERO
			step(130)
			continue
		var target:Vector3 = hunter.body.position
		player.view_yaw = atan2(SEA.x-target.x,SEA.z-target.z)
		player.view_pitch = -.04
		await physics_frame
		var cam:Camera3D = player.camera()
		check(not live.strike(cam,1,false),'Remote strike')
		WorldRoot.apply_edit_static(world.rd,202,89,233,Blocks.Id.STONE)
		check(not live.strike(cam,4,false),'Melee through cover')
		WorldRoot.apply_edit_static(world.rd,202,89,233,Blocks.Id.AIR)
		check(live.strike(cam,4,false) and hunter.phase==Shark.Phase.TELL,'Unable to target shark')
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		world._unhandled_input(click)
		click.pressed = false
		world._unhandled_input(click)
		for i in 10: await physics_frame
		check(hunter.phase==Shark.Phase.TELL,'Retreat before sword contact')
		for i in 10: await physics_frame
		check(hunter.phase==Shark.Phase.DIVE and not live.strike(cam,4,false),'Sword did not interrupt once')
		await shot('parry')
		for i in 110: await physics_frame
		check(live.health==hp and not hunter.body.visible,'Interrupted bite still dealt damage')

func depth_lock():
	var player = world.player
	var hp:int = live.health
	var deep := SEA-Vector3.UP*2.6
	hunter.wait = 0
	step(219)
	check(hunter.phase==Shark.Phase.TELL,'No tell before dive')
	player.position = deep
	step(260)
	check(live.health==hp,'Charge homed in after a dive')
	hunter.wait = 0
	step(166)
	await physics_frame
	await shot('below')
	charge()
	step(60)
	check(live.health<hp,'Stationary submerged swimmer not threatened')
	step(90)

func moving_swimmer():
	var player = world.player
	player.position = SEA+Vector3.BACK*9
	player.velocity = Vector3.ZERO
	player.view_pitch = 0
	player.view_yaw = 0
	await physics_frame
	hunter.wait = 0
	var hp:int = live.health
	Input.action_press('move_forward')
	var last := -1
	for i in 405:
		await physics_frame
		if last!=hunter.phase:
			last = hunter.phase
			print('SHARK_SWIM frame=',i,' phase=',last,' pos=',player.position,' shark=',hunter.body.position)
		if live.health<hp: break
	Input.action_release('move_forward')
	check(player.position.z<SEA.z-4 and live.health<hp,'Swimming straight through the jaws avoided damage')
	var clipped := false
	for i in 94:
		await physics_frame
		if hunter.body.visible and hunter.body.contact(player.camera(),.12)<.12: clipped = true
	check(not clipped,'Dorsal fin clipped through the camera after contact')

func evict():
	world.player.position = SEA
	world.player.velocity = Vector3.ZERO
	world.unload_margin = 0
	charge()
	var hp:int = live.health
	world.player.position.z = 280.5
	for frame in 240:
		await physics_frame
		if world.regions.has(Vector2i.DOWN) and not world.regions.has(Vector2i.ZERO): break
	check(world.regions.has(Vector2i.DOWN) and not world.regions.has(Vector2i.ZERO),'Old region never evicted')
	check(live.health==hp and not hunter.body.visible,'Attack followed through region eviction')
	world.player.position = SEA
	world.player.velocity = Vector3.ZERO
	for frame in 240:
		await physics_frame
		if world.regions.has(Vector2i.ZERO) and world._cols.has(Vector2i(202>>4,234>>4)): break
	check(world.get_block_world(202,88,234)==Blocks.Id.WATER,'Water did not stream back')
	for i in 60: await physics_frame
	check(live.health==hp and not hunter.body.visible,'Evicted lunge resumed')
