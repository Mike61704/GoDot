extends SceneTree
# Optional contact sheet: --resolution 1600x1440 --script res://tests/adventure49_test.gd -- <output.png>

func _initialize() -> void:
	call_deferred("check")

func check() -> void:
	var path := "res://scripts/adventure49.gd"
	if not ResourceLoader.exists(path):
		print("Missing adventure models")
		quit(1)
		return
	var props = load(path)
	var entries: Dictionary = props.catalog()
	var names := {}
	var shapes := {}
	for id in range(1100,1190):
		if not entries.has(id):
			print("Missing adventure entry ", id)
			quit(1)
			return
		var entry: Array = entries[id]
		assert(not entry[0].is_empty() and not names.has(entry[0]))
		names[entry[0]] = true
		var count := 0
		assert(entry[1].size() <= 5)
		for cost in entry[1]:
			assert(cost is int and cost >= 0)
			if cost: count += 1
		assert(count in range(1,5))
		var mesh: Mesh = props.model(id)
		assert(mesh and mesh == props.model(id) and mesh.get_surface_count() == 1, str(id))
		var bounds := mesh.get_aabb()
		assert(bounds.is_finite() and bounds.has_volume() and absf(bounds.position.y)<0.001)
		assert(Vector2(bounds.get_center().x,bounds.get_center().z).length()<0.001)
		inspect_parts(props,id)
		var signature := hash(mesh.get_faces())
		assert(not shapes.has(signature), str(id))
		shapes[signature] = true
	assert(entries.size() == shapes.size())
	assert(props.model(1099) == null and props.model(1190) == null)
	print("ADVENTURE49_OK ", shapes.size(), " distinct cached meshes")
	if OS.get_cmdline_user_args():
		await gallery(props, entries)
	quit()

func gallery(props, entries: Dictionary) -> void:
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 18
	cam.position.z = 15
	cam.environment = Environment.new()
	cam.environment.background_mode = Environment.BG_COLOR
	cam.environment.background_color = Color("324054")
	cam.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	cam.environment.ambient_light_color = Color.WHITE
	cam.environment.ambient_light_energy = 0.56
	root.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50,-35,0)
	sun.light_energy = 1.15
	root.add_child(sun)
	for id in entries:
		var item := MeshInstance3D.new()
		item.mesh = props.model(id)
		var turn := Basis(Vector3.RIGHT,0.39)*Basis(Vector3.UP,-0.54)
		var box := Transform3D(turn,Vector3.ZERO)*item.mesh.get_aabb()
		var scale := 1.88/maxf(box.size.x,box.size.y)
		var cell := Vector3(2*(id%10)-9,8-2*floori((id-1100)/10.0),0)
		item.transform = Transform3D(turn.scaled(Vector3.ONE*scale),cell-box.get_center()*scale)
		root.add_child(item)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var result := image.save_png(OS.get_cmdline_user_args()[0])
	assert(result == OK)

# Conservative check: every cluster must reach the floor through touching bounds.
func inspect_parts(props, id: int) -> void:
	var builder = props.new()
	builder.build(id)
	var parts := {}
	var floor_y := INF
	var boxes := []
	for part in builder.parts:
		assert(not parts.has(part[0]), "Duplicate geometry in %d" % id)
		parts[part[0]] = true
		var box: AABB = part[0]*AABB(-Vector3.ONE*0.5,Vector3.ONE)
		floor_y = minf(floor_y,box.position.y)
		boxes.append(box.grow(0.08))
	var grounded := []
	for box in boxes.duplicate():
		if box.position.y <= floor_y+0.1:
			grounded.append(box)
			boxes.erase(box)
	while grounded:
		var part = grounded.pop_back()
		for box in boxes.duplicate():
			if part.intersects(box):
				grounded.append(box)
				boxes.erase(box)
	assert(boxes.is_empty(), "Detached cluster in %d" % id)
