extends SceneTree
## Review every registered block through the production column renderer.
func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 12.0
	cam.position = Vector3(0,0,16)
	root.add_child(cam)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("1a2631")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = .67
	cam.environment = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48,-30,0)
	root.add_child(sun)
	var rd := preload("res://tests/mesher_test.gd")._blank_rd()
	for id in range(1,Blocks.COUNT):
		var k := id-1
		var px := float(k%6)*2.0 - 5.0
		var py := 5.0 - floorf(k/6.0)*2.0 + .12
		WorldGen.set_block(rd,2,4,2,id)
		var geom := WorldRoot.build_column_geometry(rd,0,0)
		var holder := Node3D.new()
		holder.position = Vector3(px,py,0)
		holder.rotation_degrees = Vector3(24,-32,0)
		root.add_child(holder)
		var cube := MeshInstance3D.new()
		cube.mesh = geom.mesh
		cube.position = Vector3(-2.5,-4.5,-2.5)
		holder.add_child(cube)
		var label := Label.new()
		label.text = Blocks.NAMES[id].capitalize()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.size = Vector2(176,24)
		label.position = Vector2(root.size.x*.5-88,root.size.y*.5) + Vector2(px, .72-py)*root.size.y/cam.size
		label.add_theme_font_size_override("font_size", 13)
		label.add_theme_color_override("font_color",Color("efe4cb"))
		root.add_child(label)
	for i in 8:
		await RenderingServer.frame_post_draw
	var path := "res://artifacts/block_review.png"
	if root.get_texture().get_image().save_png(path) != OK:
		quit(1)
		return
	print("CAPTURE_OK ",path)
	quit()
