extends SceneTree
## Windowed Forward+. Recolour an opaque marker without changing water or lighting.
const I := Blocks.Id
const RAYS := "res://scripts/water_rays.gdshader"
var player = preload("res://scenes/player.tscn").instantiate()
var marker := StandardMaterial3D.new()
var failed := false

func _initialize() -> void:
	run.call_deferred()

func capture(label: String) -> Image:
	for i in 12:
		await RenderingServer.frame_post_draw
	var times := PackedInt64Array()
	var gpu := PackedFloat64Array()
	var start := Time.get_ticks_usec()
	for i in 180:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
		times.append(now - start)
		start = now
	times.sort()
	gpu.sort()
	var image := root.get_texture().get_image()
	var path := OS.get_user_data_dir().path_join("water_rays_" + label + ".png")
	if label in ['before','after']:
		var proof := 'res://artifacts/water_rays_'+label+'.png'
		if image.save_png(proof)==OK: print('CAPTURE_OK '+proof)
	print(path, " ", image.get_size(), " median_us=", times[90], " p95_us=", times[170], " GPU_ms=", gpu[90])
	if image.save_png(path) != OK:
		failed = true
	return image

func run() -> void:
	if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_method() != "forward_plus":
		push_error("Run windowed with Forward+")
		player.free()
		quit(1)
		return
	var settings := SettingsStore.current()
	settings["graphics/ray_reflections"] = false
	settings["graphics/textures"] = true
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var data := preload("res://tests/mesher_test.gd")._blank_rd()
	for z in 16:
		for x in 16:
			var bank := z < 2 or z > 13 or x == 0 or x == 15
			for y in range(4, 10 if bank else 9):
				var id := I.GRASS if y == 9 else I.SAND
				WorldGen.set_block(data, x, y, z, I.WATER if not bank and y > 4 else id)
	var terrain := MeshInstance3D.new()
	terrain.mesh = WorldRoot.build_column_geometry(data, 0, 0).mesh
	root.add_child(terrain)
	var water := terrain.mesh.surface_get_material(1) as ShaderMaterial
	var signpost := MeshInstance3D.new()
	signpost.mesh = BoxMesh.new()
	signpost.mesh.size = Vector3(3, 3, 1)
	signpost.position = Vector3(8, 11.5, 1.5)
	marker.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	marker.albedo_color = Color.RED
	signpost.material_override = marker
	root.add_child(signpost)
	player.external_drive = true
	player.position = Vector3(8, 10, 14.5)
	root.add_child(player)
	var cam: Camera3D = player.camera()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("9bd2eb")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	cam.environment = env
	cam.look_at(Vector3(8, 9, 2))
	if water.shader.resource_path != "res://scripts/water.gdshader":
		failed = true
	await capture("before")
	if not ResourceLoader.exists(RAYS):
		push_error("Missing water reflection variant")
		quit(1)
		return
	settings["graphics/ray_reflections"] = true
	terrain.mesh = WorldRoot.build_column_geometry(data, 0, 0).mesh
	var rays := terrain.mesh.surface_get_material(1) as ShaderMaterial
	if rays.shader.resource_path != RAYS:
		failed = true
	var red := await capture("after")
	marker.albedo_color = Color.BLUE
	var blue := await capture("blue")
	var center := Vector2i(cam.unproject_position(Vector3(8, 6.5, 2)))
	var changed := 0
	for y in range(center.y - 20, center.y + 20):
		for x in range(center.x - 20, center.x + 20):
			var delta := red.get_pixel(x,y) - blue.get_pixel(x,y)
			if delta.r > .06 and delta.b < -.06:
				changed += 1
	print("Mirrored marker pixels: ", changed, "/1600 at ", center)
	if changed < 1000:
		failed = true
	marker.albedo_color = Color.RED
	rays.set_shader_parameter("phase", 1.6)
	var later := await capture("later")
	if later.get_data() == red.get_data():
		failed = true
	cam.look_at_from_position(Vector3(8, 7, 12), Vector3(8, 11, 3))
	rays.set_shader_parameter("phase", 0.0)
	var submerged := await capture("submerged")
	settings["graphics/ray_reflections"] = false
	terrain.mesh = WorldRoot.build_column_geometry(data, 0, 0).mesh
	var original := await capture("submerged_original")
	print("Underwater metrics: ", submerged.compute_image_metrics(original, false))
	if submerged.get_data() != original.get_data():
		failed = true
	if not failed:
		print("WATER_RAYS_OK")
	quit(int(failed))
