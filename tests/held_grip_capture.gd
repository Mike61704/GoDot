extends SceneTree

func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	root.size = Vector2i(640,360)
	var cam := Camera3D.new()
	root.add_child(cam)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("829baa")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = .72
	cam.environment = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48,-38,0)
	root.add_child(sun)
	var av := ArmView.new()
	av.setup()
	cam.add_child(av)
	var sheet := Image.create(1600,720,false,Image.FORMAT_RGB8)
	var ids := [353,355,103,565,205,205,571,571]
	if "tools" in OS.get_cmdline_user_args():
		ids = [554,555,552,206,100,401,302,592]
	for i in ids.size():
		av.set_held_item(ids[i])
		var swing := ArmSwing.new()
		swing.configure(ids[i])
		av.tick_swing(0,0,false,swing)
		av.set_draw(true,1.0 if i in [5,7] else 0.0)
		for frame in 4:
			await RenderingServer.frame_post_draw
		var view := root.get_texture().get_image()
		view.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(view,Rect2i(240,0,400,360),Vector2i(i%4*400,floori(i/4.0)*360))
	var path := OS.get_environment("HELD_CAPTURE")
	if path.is_empty(): path = "user://held_grip.png"
	if sheet.save_png(path) != OK:
		quit(1)
		return
	print("HELD_CAPTURE_OK ",path)
	quit()
