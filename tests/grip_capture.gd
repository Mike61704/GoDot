extends SceneTree

func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	root.size = Vector2i(960,540)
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
	av.set_held_item(103)
	print("MODEL ", av._held.get_child(0).name)
	var cross := Label.new()
	cross.text = "+"
	cross.position = Vector2(474,257)
	root.add_child(cross)
	for i in 6:
		await process_frame
	var folder := OS.get_environment("GRIP_FRAMES")
	for i in 36:
		if i > 0:
			av.tick_swing(1.0/60,0,i<=21)
		await RenderingServer.frame_post_draw
		if i == 0 or i == 17 or folder != "":
			var path := "res://artifacts/grip_%02d.png" % i if folder == "" else folder + "/%02d.png" % i
			if root.get_texture().get_image().save_png(path) != OK:
				quit(1)
				return
			print("CAPTURE_OK ",path)
	quit()
