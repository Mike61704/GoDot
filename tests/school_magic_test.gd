extends SceneTree
## Run with --max-fps 60 and disposable APPDATA. Uses real actors, inventory,
## save/load, cover and combat; advances the LivingWorld clock deterministically.
const Living = preload('res://scripts/living_world.gd')
const Yard = preload('res://tests/conjure_test.gd').Yard
const Audio = preload('res://scripts/play_audio.gd')
const FEET := Vector3(.5,0,.5)
var world := Yard.new()
var live
var magic
var eye:Camera3D
var failures := 0

func _initialize(): run.call_deferred()

func check(ok:bool, note:String):
	if not ok:
		print('FAIL ',note)
		failures += 1

func setup():
	root.add_child(world)
	world.player.free()
	world.player = preload('res://scenes/player.tscn').instantiate()
	world.player.external_drive = true
	world.add_child(world.player)
	world.player.position = FEET + Vector3.UP*.84
	eye = world.player.camera()
	world.add_child(world._inventory)
	reload_live()

func reload_live():
	if live: live.free()
	live = Living.new()
	world._living = live
	world.add_child(live)
	live.set_physics_process(false)
	magic = preload('res://scripts/school_magic.gd').new()

func step(seconds:float):
	live.clock += seconds
	magic.tick(live,world.player.position - Vector3.UP*.84)
	world._magic.tick(live,seconds)

func run():
	setup()
	healing()
	sanctuary()
	await elements()
	pitched_flame_fan()
	visuals()
	await finish()

func finish():
	await create_timer(2.0).timeout
	world.free()
	await process_frame
	await process_frame
	print('SCHOOL_MAGIC_TEST failures=',failures)
	quit(int(failures>0))

func healing():
	set_meta('audio_probe',true)
	check(not magic.cast(live,'heal',1) and not Audio.deadlines.has('magic.grove'),'full health silent refusal')
	live.health = 1
	check(not magic.cast(live,'heal',0) and not magic.cast(live,'unknown',1),'invalid casts refused')
	var before:float = live.mana
	for rank in [1,2,3]:
		live.health = 1
		check(magic.cast(live,'heal',rank) and live.health == 1+[6,10,14][rank-1],'heal rank '+str(rank))
		step(1)
	check(Audio.deadlines.has('magic.grove') and live.mana==before,'cast cue, caller owns debit')
	remove_meta('audio_probe')
	live.health = live.max_health-1
	check(magic.cast(live,'heal',1) and live.health==live.max_health,'heal capped')
	var wings := eye.get_child(-1)
	world.flush_dirty()
	reload_live()
	check(not is_instance_valid(wings) or wings.is_queued_for_deletion(),'reload interrupts Healing Light')
	check(live.health==live.max_health,'healed HP survives reload')

func bond() -> bool:
	live.add_actor('den','animal','wolf',FEET+Vector3.FORWARD*2)
	world._inventory.add(312)
	world._inventory.select_item(312)
	eye.look_at(FEET+Vector3.FORWARD*2+Vector3.UP*.65)
	live.wolf_friend.gear_hint(live,FEET,true)
	eye.rotation = Vector3.ZERO
	return not live.wolf_friend.wolf.is_empty()

func sanctuary():
	if not bond():
		check(false,'bond with a Bone')
		return
	var wolf:Node3D = live.wolf_friend.wolf.node
	Audio.deadlines.erase('magic.grove')
	set_meta('audio_probe',true)
	var data:Dictionary = live.state.wolf_friend
	for rank in [1,2,3]:
		live.health = 1
		data.hp = 1
		check(magic.cast(live,'ward',rank),'plant Sanctuary')
		check(Audio.deadlines.has('magic.grove'),'Sanctuary cue')
		if rank==1: remove_meta('audio_probe')
		step(1.999)
		check(live.health==1 and data.hp==1,'no early heal')
		step(.001)
		step(0)
		check(live.health==1+rank and data.hp==1+rank,'one pulse at 2s')
		step(6)
		step(2)
		check(live.health==1+4*rank and data.hp==1+4*rank,'four pulses only, rank '+str(rank))
	live.health = 5
	data.hp = 5
	world.player.position.x += 1
	magic.cast(live,'ward',3)
	world.player.position.x += 7
	step(2)
	check(live.health==5 and data.hp==8,'circle stays with wolf')
	world.player.position.x -= 7
	wolf.position = FEET+Vector3.RIGHT*7
	step(2)
	check(live.health==8 and data.hp==8,'reenter; distant wolf excluded')
	wolf.position = FEET+Vector3.RIGHT*4
	world.wall = true
	step(2)
	check(live.health==11 and data.hp==8,'wall stops healing')
	world.wall = false
	data.hp = 0
	step(2)
	check(live.health==14 and data.hp==0,'no resurrection')
	live.health = live.max_health-1
	data.hp = live.wolf_friend.profile(live).max_hp-1
	magic.cast(live,'ward',3)
	step(2)
	check(live.health==live.max_health and data.hp==live.wolf_friend.profile(live).max_hp,'both HP capped')
	world.player.position.x -= 1
	world.flush_dirty()
	reload_live()
	live.health = 4
	step(8)
	check(live.health==4 and live.wolf_friend.profile(live).hp==24,'HP persists, ward does not')
	magic.cast(live,'ward',2)
	magic.clear()
	step(8)
	check(live.health==4,'defeat cancels pulses')

func elements():
	live.add_actor('front','enemy','witch',FEET+Vector3.FORWARD*3)
	live.add_actor('edge','boss','troll',FEET+Vector3(2,0,-3))
	live.add_actor('back','enemy','zombie',FEET+Vector3.BACK*3)
	live.add_actor('wall','enemy','zombie',FEET+Vector3.RIGHT*4)
	live.add_actor('far','enemy','zombie',FEET+Vector3.FORWARD*9)
	live.add_actor('friend','town','witch',FEET+Vector3.FORWARD*2)
	live.add_actor('guard','citizen','guard',FEET+Vector3(-1,0,-2))
	live.add_actor('wild','animal','wolf',FEET+Vector3(1,0,-2))
	live.add_actor('hidden','enemy','ghost',FEET+Vector3.FORWARD)
	var actors:Dictionary = live.actors
	actors.hidden.node.hide()
	world.wall = true
	for rank in [1,2,3]:
		for a in actors.values(): a.hp = 80
		set_meta('audio_probe',true)
		check(magic.cast(live,'fire',rank),'cast fire')
		remove_meta('audio_probe')
		var hit_points:int = 80-[10,15,20][rank-1]
		check(actors.front.hp==hit_points and actors.edge.hp==hit_points and actors.back.hp==80,'frontal cone rank '+str(rank))
		step(1)
		set_meta('audio_probe',true)
		check(magic.cast(live,'frost',rank),'cast frost')
		remove_meta('audio_probe')
		var damage:int = [6,10,14][rank-1]
		check(actors.front.hp==hit_points-damage and actors.back.hp==80-damage,'radial damage rank '+str(rank))
		for key in ['friend','guard','wild','hidden','far','wall']:
			check(actors[key].hp==80 and not actors[key].has('frost_until'),'spared '+key)
		var foe:Dictionary = actors.back
		var origin:Vector3 = foe.node.position
		foe.goal = FEET
		live.walk(foe,.05,2.0)
		var slow := origin.distance_to(foe.node.position)
		step(4)
		foe.node.position = origin
		live.walk(foe,.05,2.0)
		check(slow>0 and is_equal_approx(slow*2,origin.distance_to(foe.node.position)),'movement halves then recovers')
		foe.node.position = origin
		check(foe.hp==80-damage,'no repeat hits')
	check(Audio.deadlines.has('magic.ember') and Audio.deadlines.has('magic.frost'),'element cues')
	eye.rotation.y = -PI/2
	magic.cast(live,'fire',1)
	check(actors.wall.hp==80,'wall stops aimed fire')
	world.wall = false
	magic.cast(live,'fire',1)
	check(actors.wall.hp==70,'aim rotates with camera')
	var door := StaticBody3D.new()
	var panel := CollisionShape3D.new()
	panel.shape = BoxShape3D.new()
	panel.shape.size = Vector3(.04,3,2)
	door.add_child(panel)
	world.add_child(door)
	door.position = FEET+Vector3(2,1,0)
	await physics_frame
	await physics_frame
	magic.cast(live,'fire',1)
	magic.cast(live,'frost',1)
	check(actors.wall.hp==70 and not actors.wall.has('frost_until'),'thin freestanding panel stops both spells')

func pitched_flame_fan():
	var close := FEET+Vector3.FORWARD
	live.add_actor('low','enemy','slime',close)
	live.add_actor('high','enemy','slime',close+Vector3.UP*2)
	var low:Dictionary = live.actors.low
	var high:Dictionary = live.actors.high
	low.hp = 80
	high.hp = 80
	eye.look_at(live.body_bounds(low).get_center())
	check(eye.rotation_degrees.x < -42,'close slime requires steep downward aim')
	magic.cast(live,'fire',1)
	check(low.hp==70 and high.hp==80,'downward Flame Fan hits only the same-level slime')
	low.hp = 80
	high.hp = 80
	eye.look_at(live.body_bounds(high).get_center())
	magic.cast(live,'fire',1)
	check(high.hp==70 and low.hp==80,'upward Flame Fan hits only the elevated slime')
	eye.rotation = Vector3.ZERO

func visuals():
	live.health = 1
	for key in ['heal','ward','fire','frost']:
		var host:Node = eye if key=='heal' else live
		magic.cast(live,key,1)
		var fx := host.get_child(-1) as MultiMeshInstance3D
		check(fx!=null and fx.multimesh.visible_instance_count>0,'visible '+key+' on commit')
		step(.18)
		if key=='ward': magic.clear()
		else: step(1)
		check(not is_instance_valid(fx) or fx.is_queued_for_deletion(),'clean up '+key)
