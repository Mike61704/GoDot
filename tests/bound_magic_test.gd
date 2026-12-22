extends SceneTree
## Run with --audio-driver Dummy --max-fps 60 and a disposable APPDATA.
## Windowed runs also capture first-person poses under user://.
const Living = preload('res://scripts/living_world.gd')
const Audio = preload('res://scripts/play_audio.gd')
const FEET := Vector3(.5,0,.5)

class Yard extends 'res://tests/conjure_test.gd'.Yard:
	var ground := true
	func get_block_world(_x:int,y:int,z:int) -> int:
		return Blocks.Id.STONE if (ground and y<0) or (wall and z==-1) else Blocks.Id.AIR

var world := Yard.new()
var live := Living.new()
var cam := Camera3D.new()
var magic
var failures := 0

func _initialize(): run.call_deferred()

func check(ok:bool, note:String):
	if not ok:
		print('FAIL ',note)
		failures += 1

func step(seconds:float):
	live.clock += seconds
	magic.tick(live,FEET)

func capture(pose:String):
	if DisplayServer.get_name()=='headless': return
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png('user://bound_'+pose+'.png')==OK,'save '+pose)

func setup():
	set_meta('audio_probe',true)
	root.add_child(world)
	world.add_child(world.player)
	world.add_child(world._inventory)
	world._living = live
	world.add_child(live)
	live.set_physics_process(false)
	world.player.position = FEET+Vector3.UP*.84
	cam.name = 'Camera3D'
	world.player.add_child(cam)
	cam.position.y = .75
	world._spawn_arm_view()
	world._arm_view.set_held_item(205)
	var sun := DirectionalLight3D.new()
	world.add_child(sun)
	sun.rotation_degrees = Vector3(-52,28,0)
	sun.shadow_enabled = true
	cam.environment = Environment.new()
	cam.environment.background_mode = Environment.BG_COLOR
	cam.environment.background_color = Color('334263')
	cam.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	cam.environment.ambient_light_energy = .55
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = PlaneMesh.new()
	floor_mesh.mesh.size = Vector2(40,40)
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color('756d61')
	floor_mesh.material_override = stone
	world.add_child(floor_mesh)

func actor(key:String,group:String,kind:String,offset:Vector3) -> Dictionary:
	live.add_actor(key,group,kind,FEET+offset)
	var a:Dictionary = live.actors[key]
	a.hp = 100
	a.max_hp = 100
	return a

func bow(front:Dictionary,friend:Dictionary):
	var arrows:int = world._inventory.count_of(206)
	cam.look_at(front.node.global_position+Vector3.UP)
	world.wall = true
	check(not magic.cast(live,'bow',1),'covered shot refused')
	world.wall = false
	cam.rotation.y = .7
	check(not magic.cast(live,'bow',1),'aim matters')
	cam.rotation.y = 0
	for rank in [1,2,3]:
		front.hp = 100
		check(magic.cast(live,'bow',rank),'bow cast')
		step(.08)
		if rank==1: await capture('draw')
		step(.18)
		if rank==1: await capture('flight')
		check(front.hp==100,'arrow still airborne')
		step(.4)
		check(front.hp==100-[12,17,22][rank-1] and world._arm_view.visible,'one spirit impact, grip restored')
	check(Audio.deadlines.has('combat.bow') and world._inventory.count_of(206)==arrows,'release cue without ammunition')
	check(magic.cast(live,'bow',1),'shot before cover')
	step(.14)
	world.wall = true
	step(.6)
	world.wall = false
	check(front.hp==78,'new wall stops a flying arrow')
	check(magic.cast(live,'bow',1),'shot before sidestep')
	step(.18)
	friend.node.position = front.node.position
	front.node.position.x += 4
	step(.6)
	check(front.hp==78 and friend.hp==100,'missed shot cannot home or hurt friend')
	check(not magic.cast(live,'bow',1),'friendly only refused')
	friend.node.position = FEET+Vector3.RIGHT*4
	front.node.position = FEET+Vector3.FORWARD*30
	check(not magic.cast(live,'bow',1),'out of bow range')

func armor():
	check(not magic.cast(live,'armor',0) and not magic.cast(live,'armor',4),'rank bounds')
	for rank in [1,2,3]:
		var expected:int = [75,65,55][rank-1]
		check(magic.cast(live,'armor',rank),'ward cast')
		step(.25)
		if rank==3: await capture('armor')
		check(magic.mitigate(100)==expected and magic.mitigate(1)==1,'ranked reduction')
		step(14.74)
		check(magic.mitigate(100)==expected,'armor active to 14.99')
		step(.011)
		check(magic.mitigate(100)==100,'armor expires after 15s')
	check(magic.cast(live,'armor',3),'ward before defeat')
	magic.clear()
	check(magic.mitigate(100)==100,'defeat removes armor')

func traps(front:Dictionary, friend:Dictionary):
	var spot := FEET+Vector3.FORWARD*3
	cam.rotation = Vector3.ZERO
	check(not magic.cast(live,'trap',1),'no ground aimed')
	cam.look_at(FEET+Vector3.FORWARD*10)
	check(not magic.cast(live,'trap',1),'distant ground refused')
	cam.look_at(spot)
	world.wall = true
	check(not magic.cast(live,'trap',1),'no planting through cover')
	world.wall = false
	world.ground = false
	check(not magic.cast(live,'trap',1),'no planting over a void')
	world.ground = true
	for rank in [1,2,3]:
		front.node.position = spot+Vector3.FORWARD*3
		front.hp = 100
		friend.node.position = spot+Vector3.RIGHT*.85
		check(magic.cast(live,'trap',rank),'plant a ground rune')
		step(.4)
		if rank==1: await capture('rune')
		check(friend.hp==100 and front.hp==100,'friendly cannot trigger')
		front.node.position = spot
		step(.08)
		step(.2)
		if rank==1: await capture('blast')
		step(1)
		check(friend.hp==100 and front.hp==100-[15,22,29][rank-1],'only hostile damaged once')
	check(Audio.deadlines.has('magic.ember'),'rune impact cue')
	check(magic.cast(live,'trap',2),'rune before support mined')
	world.ground = false
	step(.6)
	world.ground = true
	step(.6)
	check(front.hp==71,'support lost disarms trap')
	check(magic.cast(live,'trap',3),'rune before defeat')
	magic.clear()
	step(.6)
	check(front.hp==71,'defeat disarms trap')

func boundaries(front:Dictionary):
	var spot := FEET+Vector3.FORWARD*3
	var door := StaticBody3D.new()
	var panel := CollisionShape3D.new()
	panel.shape = BoxShape3D.new()
	panel.shape.size = Vector3(4,3,.04)
	door.add_child(panel)
	world.add_child(door)
	door.global_position = spot+Vector3(0,1.45,.38)
	front.node.position = spot
	cam.look_at(spot+Vector3.UP)
	await physics_frame
	await physics_frame
	for key in ['blade','bow']:
		check(not magic.cast(live,key,2),'thin door blocks '+key)
	cam.look_at(spot)
	check(not magic.cast(live,'trap',2),'thin door blocks planting')
	door.free()
	await physics_frame
	check(magic.cast(live,'trap',2),'plant after removing door')
	var divider := StaticBody3D.new()
	var barrier := CollisionShape3D.new()
	barrier.shape = BoxShape3D.new()
	barrier.shape.size = Vector3(.04,3,4)
	divider.add_child(barrier)
	world.add_child(divider)
	divider.global_position = spot+Vector3(.32,1.45,0)
	await physics_frame
	await physics_frame
	var covered := actor('covered','enemy','bandit',Vector3(.8,0,-3))
	step(.2)
	step(.2)
	check(covered.hp==100 and front.hp==49,'thin door occludes individual blast victim')
	divider.free()
	live.remove_actor('covered')
	cam.look_at(spot+Vector3.UP)
	check(magic.cast(live,'bow',2),'shot before defeat')
	step(.18)
	magic.clear()
	step(1)
	check(front.hp==49 and world._arm_view.visible,'defeat cancels projectile and restores glove')
	world._inventory.set_creative(true)
	check(magic.cast(live,'armor',3) and magic.cast(live,'blade',2),'creative bindings')
	world._inventory.set_creative(false)
	step(1)
	check(front.hp==49 and magic.mitigate(100)==100,'no free creative effects in Survival')
	front.hp = 1
	var xp:int = live.xp
	check(magic.cast(live,'blade',3),'finishing stroke')
	step(.5)
	check(not live.actors.has('front') and live.xp>xp,'lethal sweep uses player reward path')

func run():
	setup()
	var front := actor('front','enemy','orc',Vector3(0,0,-2.6))
	var side := actor('side','boss','witch',Vector3(-1.5,0,-2.1))
	var friend := actor('friend','town','witch',Vector3(1.45,0,-2.1))
	var behind := actor('rear','enemy','bandit',Vector3.BACK*2)
	await capture('before')
	magic = preload('res://scripts/bound_magic.gd').new()
	check(not magic.cast(live,'unknown',1),'no unregistered bindings')
	live.guarding = true
	check(not magic.cast(live,'blade',1),'no attack while guarding')
	live.guarding = false
	world.wall = true
	check(not magic.cast(live,'blade',1),'refuse covered sweep')
	world.wall = false
	for rank in [1,2,3]:
		front.hp = 100
		side.hp = 100
		check(magic.cast(live,'blade',rank),'blade cast')
		step(.07)
		if rank==1: await capture('blade')
		check(front.hp==100 and not world._arm_view.visible,'windup replaces equipped weapon')
		step(.10)
		if rank==1: await capture('sweep')
		step(.5)
		check(front.hp==100-[10,14,18][rank-1] and side.hp==front.hp,'single cleave per foe')
		check(friend.hp==100 and behind.hp==100 and world._arm_view.visible,'friendly and rear safe; grip restored')
	check(Audio.deadlines.has('combat.blade'),'blade cue')
	check(magic.cast(live,'blade',1),'start another sweep')
	world.wall = true
	step(.5)
	check(front.hp==82,'cover during swing')
	world.wall = false
	live.remove_actor('side')
	front.node.position = FEET+Vector3.FORWARD*8
	check(not magic.cast(live,'blade',1),'no unreachable sweep')
	if DisplayServer.get_name()!='headless': await create_timer(.8).timeout
	await bow(front,friend)
	if DisplayServer.get_name()!='headless': await create_timer(.8).timeout
	await armor()
	await traps(front,friend)
	await boundaries(front)
	magic.clear()
	await create_timer(1.6).timeout
	# No spell state follows a saved player into a fresh living world.
	check(magic.cast(live,'armor',3),'ward on reload')
	var exp:int = live.xp
	live.save()
	live.free()
	live = Living.new()
	world._living = live
	world.add_child(live)
	live.set_physics_process(false)
	magic = preload('res://scripts/bound_magic.gd').new()
	check(live.xp==exp and magic.mitigate(100)==100 and world._arm_view.visible,'reload preserves XP but not bindings')
	await create_timer(1.6).timeout
	world.free()
	await process_frame
	await process_frame
	if not failures: print('BOUND_MAGIC_OK ',OS.get_user_data_dir())
	else: print('BOUND_MAGIC_FAILED ',failures)
	quit(int(failures>0))