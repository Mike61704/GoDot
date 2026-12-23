extends SceneTree

func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	root.size = Vector2i(800,450)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.fov = 62
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("528dd2")
	sky.sky_horizon_color = Color("cce0f2")
	sky.ground_horizon_color = sky.sky_horizon_color
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e2edff")
	env.ambient_light_energy = .72
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 75
	env.fog_depth_end = 127
	env.fog_light_color = Color("cce0f2")
	camera.environment = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42,-30,0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var sheet := Image.create(1600,900,false,Image.FORMAT_RGB8)
	var label := Label.new()
	label.position = Vector2(22,400)
	label.add_theme_font_size_override("font_size",22)
	label.add_theme_constant_override("outline_size",7)
	root.add_child(label)
	var index := 0
	for spec in [[0,0,"Spawn meadows",32], [-3,1,"River",42], [3,1,"Mesa",31], [-6,-8,"Alpine",36]]:
		var region := WorldGen.generate_region(1337,spec[0],spec[1])
		var group := Node3D.new()
		root.add_child(group)
		for z in range(4,13):
			for x in range(2,14):
				var part := MeshInstance3D.new()
				part.mesh = WorldRoot.build_column_geometry(region,x,z).mesh
				group.add_child(part)
		var center := WorldGen.column_height(region,128,128)
		var near_h := WorldGen.column_height(region,128,190)
		camera.position = Vector3(128,maxi(center,near_h)+spec[3],190)
		camera.look_at(Vector3(128,center,134))
		label.text = spec[2]
		for frame in 6:
			await RenderingServer.frame_post_draw
		var view := root.get_texture().get_image()
		view.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(view,Rect2i(0,0,800,450),Vector2i(index%2*800,(index>>1)*450))
		index += 1
		group.free()
	var path := "res://artifacts/landscape_views.png"
	var err := sheet.save_png(path)
	if err == OK:
		print("CAPTURE_OK ",path)
	quit(err)
