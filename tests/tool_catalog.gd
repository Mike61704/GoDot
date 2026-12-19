extends SceneTree
## Orthographic catalogue uses the actual grip loader and active item names.
func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	root.size = Vector2i(1360,940)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.35
	cam.position.z = 3
	root.add_child(cam)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("182531")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = .68
	cam.environment = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38,-36,0)
	root.add_child(sun)
	var av := ArmView.new()
	av.setup()
	root.add_child(av)
	av.visible = false
	for row in 4:
		for col in (6 if row == 3 else 5):
			var id := 101 + row*5 + col if row < 3 else 200 + col
			av.set_held_item(id)
			var mount := av._held.get_node("ToolMount") as Node3D
			var pivot := Node3D.new()
			root.add_child(pivot)
			mount.reparent(pivot,false)
			pivot.position = Vector3(-1.12 + col*.56 - (.28 if row == 3 else 0.0), .777-row*.58, 0)
			if id == 205:
				pivot.position.y += .147
			pivot.rotation_degrees = Vector3(-11,-22,-18)
			var label := Label.new()
			label.text = Items.item_name(id)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.position = Vector2(680+pivot.position.x*400-104,196+row*232)
			label.size = Vector2(208,26)
			label.add_theme_color_override("font_color",Color("ebdfc5"))
			root.add_child(label)
	for i in 8:
		await RenderingServer.frame_post_draw
	var path := "res://artifacts/tool_catalog.png"
	if root.get_texture().get_image().save_png(path) != OK:
		quit(1)
		return
	print("CAPTURE_OK ",path)
	quit()
