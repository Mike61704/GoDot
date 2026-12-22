extends SceneTree
## Optional -- --icon rebuilds the transparent inventory texture without an editor import.
const Cart = preload("res://scripts/minecart.gd")

func _initialize():
	run.call_deferred()

func run():
	var view := SubViewport.new()
	view.size = Vector2i(512,512)
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var cam := Camera3D.new()
	view.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 1.34
	cam.position = Vector3(1.65,1.94,3)
	cam.look_at(Vector3(0,.36,0))
	cam.environment = Environment.new()
	cam.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	cam.environment.ambient_light_color = Color("efedff")
	cam.environment.ambient_light_energy = .78
	var sun := DirectionalLight3D.new()
	view.add_child(sun)
	sun.rotation_degrees = Vector3(-44,-28,0)
	sun.light_energy = 1.75
	sun.shadow_enabled = true
	var part := MeshInstance3D.new()
	view.add_child(part)
	for loaded in [false,true]:
		part.mesh = Cart.mesh(loaded)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var image := view.get_texture().get_image()
		var path := ProjectSettings.globalize_path("user://minecart_%s.png" % loaded)
		assert(image.save_png(path)==OK)
		print(path)
		if not loaded and "--icon" in OS.get_cmdline_user_args():
			image.resize(96,96,Image.INTERPOLATE_LANCZOS)
			image.fix_alpha_edges()
			assert(ResourceSaver.save(ImageTexture.create_from_image(image),"res://assets/icons/minecart.res",ResourceSaver.FLAG_COMPRESS)==OK)
	view.free()
	quit()
