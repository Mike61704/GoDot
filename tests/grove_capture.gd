extends SceneTree
func _initialize():
	run.call_deferred()

func run():
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(16,6.35,25)
	cam.look_at(Vector3(16,8,11))
	cam.fov = 58
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("398fe8")
	sky.sky_horizon_color = Color("c5e6fb")
	sky.ground_horizon_color = sky.sky_horizon_color
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = .62
	cam.environment = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46,-28,0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var rd := preload("res://tests/mesher_test.gd")._blank_rd()
	for x in 32:
		for z in 32:
			WorldGen.set_block(rd,x,4,z,Blocks.Id.GRASS)
			var roll := WorldGen._hash2(104,x,z)
			if roll%100 < 55:
				WorldGen.set_block(rd,x,5,z,Blocks.Id.GRASS_TUFT if roll%8 else Blocks.Id.FLOWER_RED+int(roll%5))
	for spec in [[5,10,4],[11,13,0],[17,9,3],[24,12,2],[28,6,4]]:
		var shape := WorldGen.tree_shape(spec[2]<<12)
		for off: Vector3i in shape:
			WorldGen.set_block(rd,spec[0]+off.x,5+off.y,spec[1]+off.z,shape[off])
	WorldGen.set_block(rd,15,5,20,Blocks.Id.SAPLING)
	for x in 2:
		for z in 2:
			var mesh := MeshInstance3D.new()
			mesh.mesh = WorldRoot.build_column_geometry(rd,x,z).mesh
			root.add_child(mesh)
	for i in 8: await RenderingServer.frame_post_draw
	var path := "res://artifacts/grove.png"
	var err := root.get_texture().get_image().save_png(path)
	if err == OK: print("CAPTURE_OK ",path)
	quit(err)
