extends SceneTree
## All stages share the same camera and root height.
func _initialize() -> void:
	run.call_deferred()


func caption(title: String,x: float,y: float) -> void:
	var label := Label.new()
	label.text = title
	label.position = Vector2(x-100,y)
	label.size.x = 200
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",19)
	label.add_theme_color_override("font_color",Color("f3d394"))
	root.add_child(label)


func run() -> void:
	root.size = Vector2i(1120,760)
	root.msaa_3d = Viewport.MSAA_4X
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 3.8
	cam.position.z = 10
	root.add_child(cam)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("192535")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy = .82
	cam.environment = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40,-35,0)
	root.add_child(sun)
	for stage in 4:
		var px := 262+stage*235
		caption(["Sprout","Growing","Developing","Mature"][stage],px,9)
		for i in 3:
			var kind: String = ["wheat","flax","carrot"][i]
			if stage==0:
				caption(kind.capitalize(),84,158+i*232)
			var holder := Node3D.new()
			holder.rotation_degrees = Vector3(16,-15,0)
			holder.position = Vector3((px-560)/200.0,(380-209-i*232)/200.0,0)
			root.add_child(holder)
			var bed := MeshInstance3D.new()
			bed.mesh = preload("res://scripts/block_model.gd").cube(Blocks.Id.DIRT)
			bed.scale = Vector3(.85,.105,.78)
			bed.position.y = -.0525
			holder.add_child(bed)
			var scene := load("res://assets/models/crop_%s_%d.glb" % [kind,stage]) as PackedScene
			holder.add_child(scene.instantiate())
	for i in 6:
		await RenderingServer.frame_post_draw
	var path := "res://artifacts/trades_crops.png"
	if root.get_texture().get_image().save_png(path) != OK:
		quit(1)
		return
	print("CAPTURE_OK ",path)
	quit()
