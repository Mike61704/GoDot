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
	var w := preload("res://tests/realms_test.gd").Fixture.new()
	root.add_child(w)
	w.setup()
	var region:Dictionary = w.regions[Vector2i.ZERO]
	var h:int = WorldGen.column_height(region,128,128)+1
	for z in range(3,13):
		for x in range(3,14):
			var part := MeshInstance3D.new()
			part.mesh = WorldRoot.build_column_geometry(region,x,z).mesh
			root.add_child(part)
	var live := preload("res://scripts/living_world.gd").new()
	w.add_child(live)
	live.set_physics_process(false)
	live.label.hide()
	live.populate(Vector3(128,h,128))
	var index := 0
	for spec in [["The royal keep",Vector3(117,33,110),Vector3(147,4,148)],
		["Market road",Vector3(128,4,131),Vector3(116,3,124)],
		["The great hall",Vector3(147.5,2,148),Vector3(147.5,1.6,160)],
		["Guest quarters",Vector3(140,1.7,153),Vector3(137,1,157)]]:
		camera.position = spec[1]+Vector3.UP*h
		camera.look_at(spec[2]+Vector3.UP*h)
		label.text = spec[0]
		for frame in 6:
			await RenderingServer.frame_post_draw
		var view := root.get_texture().get_image()
		view.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(view,Rect2i(0,0,800,450),Vector2i(index%2*800,(index>>1)*450))
		index += 1

	var path := "res://artifacts/capital.png"
	var err := sheet.save_png(path)
	if err == OK:
		print("CAPTURE_OK ",path)
	quit(err)
