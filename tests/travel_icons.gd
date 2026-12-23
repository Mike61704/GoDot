extends SceneTree
## Optional -- --icon rebuilds the transparent inventory textures without an editor import.
const Gear = preload("res://scripts/travel_gear.gd")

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
	cam.environment = Environment.new()
	cam.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	cam.environment.ambient_light_color = Color("efedff")
	cam.environment.ambient_light_energy = .78
	var sun := DirectionalLight3D.new()
	view.add_child(sun)
	sun.rotation_degrees = Vector3(-44,-28,0)
	sun.light_energy = 1.38
	sun.shadow_enabled = true
	var part := MeshInstance3D.new()
	view.add_child(part)
	for id in [640,641,642,643,644]:
		if "--wolf" in OS.get_cmdline_user_args() and id != 644: continue
		cam.size = {640:.93,641:.85,642:.73,643:1.04,644:.87}[id]
		var target := Vector3(0,{640:6,641:5,642:9,643:4,644:7}[id]/32.0,0)
		cam.position = target + {640:Vector3(1.35,1.2,3),641:Vector3(.7,.45,3),642:Vector3(1,.85,3),643:Vector3(1.8,2.5,3),644:Vector3(1.7,1.95,3)}[id]
		cam.look_at(target)
		part.mesh = Gear.mesh(id)
		var name := Items.item_name(id).to_snake_case()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var image := view.get_texture().get_image()
		var path := ProjectSettings.globalize_path("user://%s.png" % name)
		assert(image.save_png(path)==OK)
		print(path)
		if "--icon" in OS.get_cmdline_user_args():
			image.resize(96,96,Image.INTERPOLATE_LANCZOS)
			image.fix_alpha_edges()
			var icon := ImageTexture.create_from_image(image)
			assert(ResourceSaver.save(icon,"res://assets/icons/%s.res" % name,ResourceSaver.FLAG_COMPRESS)==OK)
	view.free()
	quit()
