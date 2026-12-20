extends SceneTree

func _initialize() -> void:
	call_deferred("check")

func check() -> void:
	var kit = load("res://scripts/nature48.gd")
	if kit == null or not kit.can_instantiate():
		quit(1)
		return
	var entries: Dictionary = kit.catalog()
	var names := {}
	var shapes := {}
	var models := []
	var detached := 0
	for id in range(1000,1100):
		if not entries.has(id):
			push_error("Missing entry %d" % id)
			quit(1)
			return
		var item: Array = entries[id]
		var costs: Array = item[1]
		var count := 0
		for n in costs:
			if n is not int or n < 0:
				quit(1)
				return
			if n: count += 1
		if count not in range(1,5) or costs.size()>5 or names.has(item[0]) or item[0].is_empty():
			push_error("Invalid catalog item %d" % id)
			quit(1)
			return
		names[item[0]] = true
		var mesh: Mesh = kit.model(id)
		if not mesh or mesh != kit.model(id) or mesh.get_surface_count()!=1:
			push_error("Missing or uncached mesh %d" % id)
			quit(1)
			return
		var a := mesh.get_aabb()
		if id in range(1055,1075) and (absf(a.size.x-1)+absf(a.size.z-1)>.001):
			print("Crop overflow ",id," ",a.size)
			detached += 1
		var center := a.get_center()
		var vertices: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var key := hash(vertices)
		if shapes.has(key) or not a.is_finite() or not a.has_volume() or absf(a.position.y)+absf(center.x)+absf(center.z)>.001 or vertices.size()<200:
			push_error("Bad geometry %d: %s" % [id,a])
			quit(1)
			return
		shapes[key] = true
		models.append(mesh)
		if unsupported(kit.new(),id): detached += 1
	if detached or entries.size()!=100 or kit.model(999) or kit.model(1100):
		quit(1)
		return
	print("NATURE48_OK models=",models.size())
	if OS.get_cmdline_user_args().size(): await sheet(models)
	quit()

func sheet(models: Array) -> void:
	var side := ceili(sqrt(models.size()))
	var view := SubViewport.new()
	view.size = Vector2i.ONE * side * (160 if side>1 else 384)
	view.msaa_3d = Viewport.MSAA_4X
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var camera := Camera3D.new()
	view.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = side
	camera.position.z = 3
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("344556")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = .52
	camera.environment = env
	var light := DirectionalLight3D.new()
	view.add_child(light)
	light.rotation_degrees = Vector3(-48,-35,0)
	light.light_energy = 1.3
	for i in models.size():
		var obj := MeshInstance3D.new()
		view.add_child(obj)
		obj.mesh = models[i]
		obj.basis = Basis(Vector3.RIGHT,.42)*Basis(Vector3.UP,-.46)
		var bounds := obj.transform*obj.get_aabb()
		obj.scale *= .96/maxf(bounds.size.x,bounds.size.y)
		obj.position = Vector3(i%side-(side-1)*.5,(side-1)*.5-floorf(float(i)/side),0)-obj.basis*obj.get_aabb().get_center()
	for frame in 4: await RenderingServer.frame_post_draw
	print("Sheet: ",view.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0]))
# Conservative support check: even loose clusters need a path to the floor.
func unsupported(builder, id:int) -> bool:
	builder.build(id-1000)
	var boxes: Array[AABB] = []
	var bottom := INF
	for part in builder.parts:
		var a: AABB = Transform3D(part[3],part[0])*AABB(-part[1]*.5,part[1])
		boxes.append(a.grow(.03))
		bottom = minf(bottom,a.position.y)
	var stack: Array[AABB] = []
	for i in range(boxes.size()-1,-1,-1):
		if boxes[i].position.y <= bottom+.75: stack.append(boxes.pop_at(i))
	while not stack.is_empty():
		var a: AABB = stack.pop_back()
		for i in range(boxes.size()-1,-1,-1):
			if boxes[i].intersects(a): stack.append(boxes.pop_at(i))
	if boxes.size(): print("Detached ",id," count=",boxes.size()," at ",boxes[0].get_center())
	return not boxes.is_empty()
