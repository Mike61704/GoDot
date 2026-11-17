extends Node3D
## W3 visual proof: player eye view of the walk-test level, windowed run.
## Run: <editor> --path <repo> --scene res://tests/capture_w3.tscn
## Prints CAPTURE_OK <path> after saving res://artifacts/player_capture.png.

const PLAYER_SCENE := preload("res://scenes/player.tscn")
const TEST_LEVEL := preload("res://scripts/test_level.gd")

var _player: CharacterBody3D
var _t := 0.0


func _ready() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.30, 0.50, 0.85)
	sky_mat.sky_horizon_color = Color(0.72, 0.76, 0.80)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 34, 0)
	sun.light_energy = 1.1
	add_child(sun)
	add_child(TEST_LEVEL.new())
	_player = PLAYER_SCENE.instantiate()
	_player.external_drive = true
	# Standing on the far landing (top 2.5 m) at the pit's edge, looking back
	# down the level (-X): pit gap at the feet, upper platform, staircase and
	# spawn floor all in view.
	_player.position = Vector3(23.0, 3.50, 0.0)
	add_child(_player)


func _physics_process(delta: float) -> void:
	_player.move_and_turn(delta, Vector2.ZERO, PI / 2.0, -0.22)
	_t += delta
	if _t >= 1.2:
		DirAccess.make_dir_recursive_absolute("res://artifacts")
		var path := "res://artifacts/player_capture.png"
		var img: Image = get_viewport().get_texture().get_image()
		if img.save_png(path) == OK:
			print("CAPTURE_OK ", path)
		else:
			print("CAPTURE_FAIL save_png ", path)
		get_tree().quit()
