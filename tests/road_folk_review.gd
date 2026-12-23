extends 'res://tests/road_folk_test.gd'
## --windowed --resolution 1280x720 --audio-driver Dummy --max-fps 60
func box(q:Vector3,size:Vector3,tint:Color):
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.material_override = StandardMaterial3D.new()
	node.material_override.albedo_color = tint
	world.add_child(node)
	node.position = q

func capture(tag:String):
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var file := 'user://road_folk_'+tag+'.png'
	check(root.get_texture().get_image().save_png(file)==OK,'save '+tag)
	print(ProjectSettings.globalize_path(file))

func run():
	root.add_child(world)
	world.add_child(world.player)
	world.add_child(world._inventory)
	world.add_child(live)
	live.set_physics_process(false)
	live.get_node('Status').hide()
	folk = live.road_folk
	var road := PackedVector3Array()
	for x in range(16,113,2): road.append(Vector3(x+.5,8,64.5))
	pair(road)
	step(35)
	var center := Vector3(64.5,8,64.5)
	for t in folk.travelers:
		t.node.position = center+Vector3(-2.4*t.dir,0,-.76*t.dir)
		t.i = 24
	for i in range(-24,25):
		box(center+Vector3(i,-.5,0),Vector3(.985,1,5),Color('94643e').lightened(posmod(i,3)*.035))
		if i%4==0:
			box(center+Vector3(i,0,-2.36),Vector3(.24,1.9,.24),Color('533b2c'))
	box(center+Vector3(0,.74,-2.36),Vector3(48,.18,.18),Color('6e4a2b'))
	box(center+Vector3(0,-2,0),Vector3(200,.1,200),Color('3d7894'))
	var sun := DirectionalLight3D.new()
	world.add_child(sun)
	sun.rotation_degrees = Vector3(-45,35,0)
	sun.shadow_enabled = true
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.environment = Environment.new()
	cam.environment.background_mode = Environment.BG_COLOR
	cam.environment.background_color = Color('a8cfe0')
	cam.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	cam.environment.ambient_light_color = Color('ffeddd')
	cam.environment.ambient_light_energy = .58
	cam.fov = 52
	cam.position = center+Vector3(2,1.66,4.6)
	cam.look_at(center+Vector3.UP*1.25)
	step(4)
	await capture('passing')
	step(5)
	await capture('stride')
	var rider:Dictionary = folk.travelers[0] if folk.travelers[0].mounted else folk.travelers[1]
	for t in folk.travelers:
		if not t.mounted: t.node.hide()
	rider.look = 0
	live.add_actor('wild','animal','wolf',rider.node.position+Vector3.RIGHT*rider.dir*1.45)
	var wolf:Dictionary = live.actors.wild
	wolf.node.rotation.y = PI if rider.dir==1 else 0
	cam.position = rider.node.position+Vector3(1,1.65,5)
	cam.look_at(rider.node.position+Vector3(.5,1.45,0))
	for i in 20:
		step(1)
		if wolf.hp<wolf.max_hp: break
	check(wolf.hp<wolf.max_hp,'impact shown')
	var strike:Transform3D = rider.node.spear.global_transform
	await capture('strike')
	check(strike.is_equal_approx(rider.node.spear.global_transform),'idle pose cannot overwrite strike')
	for t in folk.travelers: t.node.free()
	folk.travelers.clear()
	live.remove_actor('wild')
	var deck := PackedVector3Array()
	for x in range(16,113): deck.append(Vector3(x+.5,8,64.5))
	var roads := [deck]
	world.regions[Vector2i.ZERO] = {'king_roads':roads}
	for role in ['carriage','merchant','family']:
		check(folk._spawn(live,Vector2i.ZERO,roads,deck,48,1,role,516),'show '+role)
		step(8)
		cam.position = center+Vector3(3.05,1.66,5.55)
		cam.look_at(center+Vector3.UP*1.26)
		await capture(role)
		step(4)
		await capture(role+'_stride')
		cam.position = center+Vector3(-3,1.9,5.5)
		cam.look_at(center+Vector3.UP*1.23)
		await capture(role+'_rear')
		folk.travelers[0].node.free()
		folk.travelers.clear()
	world.free()
	if not failed: print('ROAD_FOLK_REVIEW_OK')
	quit(int(failed))