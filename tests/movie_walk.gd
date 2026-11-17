extends Node3D
## M2 gate 5: windowed scripted walkthrough for --write-movie capture.
## Run: <editor> --path . --scene res://tests/movie_walk.tscn \
##        --write-movie <abs path>/artifacts/walkthrough.avi --fixed-fps 30
## Spawns via find_spawn on the proven 24-block flat corridor (seed 1337,
## (77.5, ., 64.5), yaw -PI/2 = +X) and drives forward at 0.8 speed for
## SETTLE+WALK fixed ticks (bit-reproducible integration physics; 0.8*25 =
## 20 m < 24 m corridor so the player never touches the end wall).
## Prints MOVIE_OK with tick count; frame count is echoed by the engine's
## movie writer in the same run log.

const SETTLE := 60
const WALK := 600  # 10.0 s of footage: --fixed-fps caps RENDER/movie at 30fps
                   # but PHYSICS stays at the project's 60 Hz (2 ticks/frame),
                   # so 600 ticks = 300 movie frames. Speed 0.4*5 = 2 m/s ->
                   # 20 m travelled < 24 m corridor: end wall never touched.
const PITCH_DEG := -5.0

var _n := 0
var wr


func _ready() -> void:
	get_window().size = Vector2i(1280, 720)
	var WRG := preload("res://scripts/world_root.gd")
	wr = WRG.new()
	var wwin: Array[int] = [3, 7, 3, 7]  # corridor + margin: x[48,112) z[48,112)
	wr.walk_window = wwin
	wr.scripted_drive = true
	add_child(wr)
	assert(wr.player != null, "player missing after add_child")


func _physics_process(delta: float) -> void:
	if wr == null or wr.player == null:
		return  # _ready of WorldRoot not done yet (first frame)
	_n += 1
	if _n <= SETTLE:
		wr.player.move_and_turn(delta, Vector2.ZERO, -PI / 2.0, deg_to_rad(PITCH_DEG))
	elif _n <= SETTLE + WALK:
		wr.player.move_and_turn(delta, Vector2(0.0, 0.4), -PI / 2.0, deg_to_rad(PITCH_DEG))
	else:
		var p: Vector3 = wr.player.position
		print("MOVIE_OK ticks=%d walk_frames=%d end_pos=(%.3f, %.3f, %.3f)" % [
			_n, WALK, p.x, p.y, p.z])
		get_tree().quit()
