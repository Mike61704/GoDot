extends Node3D
## Windowed visual proof for W2 (AGENTS.md verify loop).
## Run: <editor> --path . --scene res://tests/mesher_render.tscn
## Meshes the lake band of seed 1337 region (0,0) (terrain + transparent water),
## waits ~90 frames, saves artifacts/mesher_capture.png, prints CAPTURE_OK.
## Headless logic proof lives in tests/mesher_test.gd — this is purely the render.

const FRAMES := 90

var _n := 0
var _captured := false


func _ready() -> void:
	get_window().size = Vector2i(1280, 720)

	var rd := WorldGen.generate_region(1337, 0, 0)

	# Sky + ambient from sky so shaded blocks read properly.
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, -35.0, 0.0)
	sun.light_energy = 1.2
	add_child(sun)

	# Chunk window cx 4..11, cz 4..12, all height — brackets the lake at
	# x~100-140, z~128 seen in W1's cross-section. Meshes are chunk-local,
	# so every MeshInstance3D sits at its chunk origin (region-local world).
	for cx in range(4, 12):
		for cz in range(4, 13):
			for cy in 4:
				var mi := MeshInstance3D.new()
				mi.mesh = Mesher.build_chunk_mesh(rd, cx, cy, cz)
				mi.position = Vector3(cx * 16, cy * 16, cz * 16)
				add_child(mi)

	var cam := Camera3D.new()
	cam.position = Vector3(228.0, 62.0, 252.0)
	add_child(cam)
	cam.look_at(Vector3(112.0, 16.0, 122.0), Vector3.UP)


func _process(_dt: float) -> void:
	_n += 1
	if _n >= FRAMES and not _captured:
		_captured = true
		var img := get_viewport().get_texture().get_image()
		var p := "res://artifacts/mesher_capture.png"
		var err := img.save_png(p)
		if err != OK:
			print("CAPTURE_FAIL err=%d" % err)
		else:
			print("CAPTURE_OK ", p, " size=%dx%d" % [img.get_width(), img.get_height()])
		get_tree().quit()
