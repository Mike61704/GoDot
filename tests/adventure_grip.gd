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
	var sheet := Image.create(1280,1080,false,Image.FORMAT_RGB8)
	var ids := [563,565,569,571,575,582]
	for i in ids.size():
		av.set_held_item(ids[i])
		for frame in 6:
			av.tick_swing(1.0/60,0,false)
			await RenderingServer.frame_post_draw
		var view := root.get_texture().get_image()
		view.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(view,Rect2i(0,0,640,360),Vector2i(i%2*640,floori(i/2.0)*360))
	var path := "res://artifacts/adventure_grip.png"
	if sheet.save_png(path) != OK:
		quit(1)
		return
	print("CAPTURE_OK ",path)
	quit()
