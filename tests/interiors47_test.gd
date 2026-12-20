extends SceneTree

func _initialize():
	call_deferred("check")
	# An assertion aborts its method, not the tree. Fail rather than hang CI.
	create_timer(30.0).timeout.connect(func(): quit(1))

func check():
	var path := "res://scripts/interiors47.gd"
	if not FileAccess.file_exists(path):
		push_error("Missing interiors catalog")
		quit(1)
		return
	var kit = load(path)
	var entries: Dictionary = kit.catalog()
	assert(kit.model(899) == null and kit.model(1000) == null)
	var names := {}
	var gaps := 0
	var shapes := {}
	assert(entries.size() == 100)
	for id in range(900, 900 + entries.size()):
		var entry: Array = entries[id]
		assert(not names.has(entry[0]) and not entry[0].is_empty())
		names[entry[0]] = true
		var cost: Array = entry[1]
		assert(cost.size() <= 5 and cost.size() - cost.count(0) in range(1, 5))
		for n in cost: assert(n is int and n >= 0)
		var mesh: Mesh = kit.model(id)
		assert(mesh != null and mesh == kit.model(id), str(id))
		var bounds := mesh.get_aabb()
		assert(bounds.has_volume() and absf(bounds.position.y) < .001)
		assert(Vector2(bounds.get_center().x, bounds.get_center().z).length() < .001)
		assert(bounds.size[bounds.size.max_axis_index()] <= 2.01, str(id))
		assert(mesh.get_surface_count() == 1)
		var shape := hash(mesh.get_faces())
		assert(not shapes.has(shape), str(id))
		shapes[shape] = true
		var loose = JointCheck.new().suspended(id)
		if loose.size():
			print(id, " loose: ", loose.size(), " at ", loose[0].get_center())
			gaps += 1
	assert(gaps == 0)
	if not OS.get_cmdline_user_args().is_empty():
		await preview(kit, entries)
	print("INTERIORS47_OK count=", shapes.size())
	quit()

func preview(kit, entries):
	var columns := ceili(sqrt(entries.size()))
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = columns
	cam.position.z = 5
	root.add_child(cam)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("34303a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = .42
	cam.environment = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -30, 0)
	sun.light_energy = 1.45
	root.add_child(sun)
	for id in entries:
		var node := MeshInstance3D.new()
		node.mesh = kit.model(id)
		node.rotation_degrees = Vector3(24,-29,0)
		var bounds: AABB = node.transform * node.get_aabb()
		node.scale *= .94 / maxf(bounds.size.x,bounds.size.y)
		var i: int = id - 900
		var mid := (columns - 1) * .5
		node.position = Vector3(i % columns - mid, mid - floori(float(i)/columns), 0) - node.transform * node.get_aabb().get_center()
		root.add_child(node)
	await RenderingServer.frame_post_draw
	var err := root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	assert(err == OK)

# Group the bounds of carpentry and turned pieces. A group with no contact
# with the floor or another piece indicates a disconnected detail.
class JointCheck extends "res://scripts/interiors47.gd":
	var groups: Array[AABB] = []
	func emit(faces: PackedVector3Array, pos: Vector3, rot: Basis, _tint: String):
		var piece := AABB(pos + rot * faces[0], Vector3.ZERO)
		for v in faces: piece = piece.expand(pos + rot * v)
		# Keep each piece separate: a merged AABB would bridge empty space.
		groups.append(piece.grow(.015))

	func suspended(id):
		lathe.radial_segments = 12
		lathe.rings = 0
		build(id)
		var floor_y := INF
		for piece in groups: floor_y = minf(piece.position.y, floor_y)
		var supported: Array[AABB] = []
		for piece in groups:
			if piece.position.y < floor_y + .25: supported.append(piece)
		for piece in supported: groups.erase(piece)
		while not supported.is_empty():
			var current: AABB = supported.pop_back()
			for i in range(groups.size()-1,-1,-1):
				if groups[i].intersects(current):
					supported.append(groups[i])
					groups.remove_at(i)
		return groups
