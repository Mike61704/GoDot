extends Node3D

# Qwen4 face oracle (Mike law 12-17: decisions go through Qwen4, and the
# evidence must be unambiguous). Headless probes cannot see the runtime-built
# mesh of a BoxMesh (resource reports surfaces=1), so the surface-index ->
# world-face map is decided by RENDERING: cube S{i} has surface index i in
# RED, all else green; two views per cube cover all 6 faces. Qwen4 reads the
# shots and tells us which face is red.
#   run: FACEID_CAPTURE=1 -> artifacts/faceid/s{i}_{A|B}.png, prints SHOT lines
#        + FACEID_OK.

var _cam: Camera3D
var _n := 0
var _shots_taken := 0
const CUBE_DX := 3.0
const SHOT_EVERY := 5
const MAX_FRAMES := 90

var _mat_red: StandardMaterial3D
var _mat_green: StandardMaterial3D

func _ready() -> void:
	var env := Environment.new()
	env.background_mode = 1
	env.background_color = Color(0.55, 0.68, 0.85)
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0); sun.light_energy = 1.3
	add_child(sun)
	_mat_red = StandardMaterial3D.new(); _mat_red.albedo_color = Color(0.9, 0.04, 0.04)
	_mat_green = StandardMaterial3D.new(); _mat_green.albedo_color = Color(0.04, 0.6, 0.08)
	for i in 6:
		var c := Vector3(i * CUBE_DX, 1.0, 0)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(1.6, 1.6, 1.6)
		mi.mesh = bm
		mi.position = c
		mi.material_override = _mat_green
		mi.set("surface_material_override/%d" % i, _mat_red)
		add_child(mi)
		var lab := Label3D.new()
		lab.text = "S%d" % i
		lab.position = c + Vector3(0, 1.6, 0)
		lab.billboard = 1
		lab.pixel_size = 0.02
		lab.font_size = 64
		lab.modulate = Color(1, 1, 0.2)
		add_child(lab)
	_cam = Camera3D.new(); _cam.fov = 60.0; add_child(_cam); _cam.current = true

func _process(_dt: float) -> void:
	_n += 1
	if _n > MAX_FRAMES:
		print("FACEID_FAIL watchdog"); get_tree().quit(2); return
	if _n % SHOT_EVERY == 0 and _shots_taken < 12:
		var i := _shots_taken / 2
		var view_b := (_shots_taken % 2) == 1
		var c := Vector3(i * CUBE_DX, 1.0, 0)
		# view A sees px,py,pz; view B sees nx,ny,nz
		_cam.global_position = c + (Vector3(-1.7, -0.55, -1.7) if view_b else Vector3(1.7, 1.35, 1.7))
		_cam.look_at(c, Vector3.UP)
		await get_tree().process_frame
		await _shoot("s%d_%s" % [i, "B" if view_b else "A"])
		_shots_taken += 1
		if _shots_taken == 12:
			print("FACEID_OK"); get_tree().quit(0)

func _shoot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := "res://artifacts/faceid/%s.png" % tag
	if img.save_png(path) != OK:
		print("SAVE FAIL ", path)
	print("SHOT ", tag, " ", path)
