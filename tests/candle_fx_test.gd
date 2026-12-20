extends SceneTree

const COUNTS := {525:3, 934:1, 935:3, 980:1, 992:12, 1110:2, 1115:20, 1117:2,
	1135:2, 1144:5, 1149:2, 1156:1}

func _initialize() -> void:
	check.call_deferred()
	create_timer(30).timeout.connect(func(): quit(1))

func model(id: int) -> Mesh:
	if id == 525:
		var source := preload("res://assets/models/beeswax_candles.glb").instantiate()
		var mesh: Mesh = source.find_children("*", "MeshInstance3D", true, false)[0].mesh
		source.free()
		return mesh
	if id < 1000: return preload("res://scripts/interiors47.gd").model(id)
	return preload("res://scripts/adventure49.gd").model(id)

func check() -> void:
	var path := "res://scripts/candle_fx.gd"
	var fx = load(path) if FileAccess.file_exists(path) else null
	var args := OS.get_cmdline_user_args()
	if args:
		await capture(fx, args[0])
	if not fx:
		push_error("Missing candle animation")
		quit(1)
		return
	var count := 0
	for id in COUNTS:
		var item := MeshInstance3D.new()
		var original := model(id)
		item.mesh = original
		var surface := 4 if id == 525 else 0
		var initial := original.surface_get_material(surface)
		fx.mount(item, id)
		var mat := item.get_surface_override_material(surface) as ShaderMaterial
		assert(mat != null and mat.get_shader_parameter("count") == COUNTS[id])
		fx.mount(item, id)
		assert(item.get_surface_override_material(surface) == mat and not item.get_child_count())
		assert(item.mesh == original and original.surface_get_material(surface) == initial)
		if id == 525:
			assert(item.get_surface_override_material(5) == mat)
			for i in 4: assert(not item.get_surface_override_material(i))
		# Verify every mask actually covers the baked flame, not stray gold trim.
		var points: PackedVector3Array = mat.get_shader_parameter("centres")
		var surfaces := []
		for index in range(surface, original.get_surface_count()):
			surfaces.append(original.surface_get_arrays(index))
		for i in COUNTS[id]:
			var hits := 0
			for arrays in surfaces:
				var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				for j in arrays[Mesh.ARRAY_INDEX]:
					if vertices[j].distance_to(points[i]) >= .049: continue
					if id == 525 or arrays[Mesh.ARRAY_COLOR][j].r > .8: hits += 1
			var expected := 168 if id == 525 else (36 if id >= 1100 else 144)
			assert(hits == expected, "ID %d wick %d matched %d vertices" % [id,i,hits])
		count += COUNTS[id]
		item.free()
	var other := MeshInstance3D.new()
	other.mesh = model(936)
	fx.mount(other, 936)
	assert(not other.get_surface_override_material(0) and not other.get_child_count())
	other.free()
	print("CANDLE_FX_OK props=", COUNTS.size(), " flames=", count)
	quit()

# Windowed: --resolution 960x540 --script res://tests/candle_fx_test.gd -- <file-prefix>
func capture(fx, prefix: String) -> void:
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.48
	camera.position = Vector3(0,1.35,4)
	camera.look_at(Vector3(0,.54,0))
	var light := DirectionalLight3D.new()
	root.add_child(light)
	light.rotation_degrees = Vector3(-42, -30, 0)
	light.light_energy = .65
	var props := {}
	for pair in [[525,-.9],[935,-.32],[1115,.62]]:
		var item := MeshInstance3D.new()
		item.mesh = model(pair[0])
		item.position.x = pair[1]
		root.add_child(item)
		props[pair[0]] = item
	for frame in 3:
		if frame == 1 and fx:
			for id in props: fx.mount(props[id], id)
		await create_timer(.22).timeout
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(prefix + str(frame) + ".png") == OK)
