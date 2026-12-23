extends SceneTree

func _initialize() -> void:
	call_deferred("review")

func review() -> void:
	var path := "res://scripts/architecture46.gd"
	if not ResourceLoader.exists(path):
		print("Missing architecture models")
		quit(1)
		return
	var kit = load(path)
	var seen := {}
	var shapes := {}
	var entries: Dictionary = kit.catalog()
	assert(entries.size() == 100)
	var args := OS.get_cmdline_user_args()
	for id in range(800,900):
		var entry: Array = entries[id]
		assert(not entry[0].is_empty() and not seen.has(entry[0]))
		seen[entry[0]] = true
		var cost: Array = entry[1]
		assert(cost.size() <= 5 and cost.size() - cost.count(0) in range(1,5))
		for n in cost: assert(n is int and n >= 0)
		var mesh: Mesh = kit.model(id)
		assert(mesh != null and mesh == kit.model(id))
		var bounds := mesh.get_aabb()
		var center := bounds.get_center()
		assert(absf(center.x)+absf(center.z)+absf(bounds.position.y)<.0001, str(id,bounds))
		var vertices := mesh.get_faces()
		var key := hash(vertices)
		assert(not shapes.has(key), str(id))
		shapes[key] = true
		assert(bounds.size.x <= 1.001 and bounds.size.z <= 1.001 and bounds.size.y <= 1.001,str(id,bounds))
		if id in range(806,812): assert(is_equal_approx(bounds.size.y,.5))
		if id < 806:
			var low := 0.0
			var high := 0.0
			for v in vertices:
				if v.z > .4: low = maxf(low,v.y)
				if v.z < -.4: high = maxf(high,v.y)
			assert(low < .4 and is_equal_approx(high,1.0))
		if id==865:
			for x in [-.25,.25]:
				for i in range(0,vertices.size(),3):
					var hit = Geometry3D.ray_intersects_triangle(Vector3(x,.42,1),Vector3.FORWARD,vertices[i],vertices[i+1],vertices[i+2])
					assert(hit==null,"Both arcade openings must be clear")
		if not args.is_empty():
			var item := MeshInstance3D.new()
			item.mesh = mesh
			root.add_child(item)
			item.rotation = Vector3(.40,-.46,0)
			item.scale = Vector3.ONE / bounds.size[bounds.size.max_axis_index()]
			item.position = Vector3((id%10-4.5)*1.6,(4.5-floorf((id-800)/10.0))*1.6,0)-item.basis*center
	if not args.is_empty():
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 16
		cam.position.z = 6
		root.add_child(cam)
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color("344053")
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color.WHITE
		env.ambient_light_energy = .7
		cam.environment = env
		var sun := DirectionalLight3D.new()
		sun.rotation = Vector3(-.65,-.6,0)
		sun.light_energy = 1.4
		root.add_child(sun)
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(args[0]) == OK)
	print("ARCH46_OK ", shapes.size())
	quit()
