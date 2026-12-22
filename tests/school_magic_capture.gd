extends 'res://tests/school_magic_test.gd'
## Windowed Forward+ --audio-driver Dummy. Keep the same camera for each pair.
func run():
	setup()
	live.get_node('Status').hide()
	var sun := DirectionalLight3D.new()
	world.add_child(sun)
	sun.rotation_degrees = Vector3(-48,32,0)
	sun.shadow_enabled = true
	var sky := Environment.new()
	sky.background_mode = Environment.BG_COLOR
	sky.background_color = Color('394962')
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color = Color('b5c9f2')
	sky.ambient_light_energy = .64
	eye.environment = sky
	for i in 24:
		var slab := MeshInstance3D.new()
		slab.mesh = BoxMesh.new()
		slab.mesh.size = Vector3(1,.25,30)
		slab.material_override = StandardMaterial3D.new()
		slab.material_override.albedo_color = Color('68675e') if i%2 else Color('73726c')
		world.add_child(slab)
		slab.position = Vector3(i-11.5,-.125,0)
	check(bond(),'bond')
	live.wolf_friend.wolf.node.position = FEET+Vector3(-1.45,0,-2.1)
	live.add_actor('foe','enemy','orc',FEET+Vector3(0,0,-3.9))
	live.add_actor('boss','boss','troll',FEET+Vector3(2.2,0,-3.35))
	live.add_actor('guard','town','guard',FEET+Vector3(-2.8,0,-4.1))
	live.health = 1
	eye.rotation.x = -.22
	await snap('before')
	for key in ['heal','ward','fire','frost']:
		check(magic.cast(live,key,3),'cast '+key)
		step(.18)
		await snap(key)
		step(.25)
		await snap(key+'_late')
		if key!='heal':
			var local := eye.transform
			eye.global_position = FEET+Vector3(0,8.8,6.5)
			eye.look_at(FEET+Vector3.FORWARD*.75)
			await snap(key+'_above')
			eye.transform = local
		step(8)
	await snap('after')
	print('SCHOOL_MAGIC_CAPTURE ',OS.get_user_data_dir(),' failures=',failures)
	await finish()

func snap(tag:String):
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image.save_png('user://school_'+tag+'.png')==OK,'save '+tag)
