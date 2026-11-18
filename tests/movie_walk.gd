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
	# See capture_view.gd note: borderless at native screen size; the movie
	# writer scales content to its own target, same 16:9 => no bars.
	get_window().borderless = true
	get_window().size = DisplayServer.screen_get_size()
	get_window().position = Vector2i.ZERO
	var WRG := preload("res://scripts/world_root.gd")
	wr = WRG.new()
	var wwin: Array[int] = [0, 16, 0, 16]  # full region: no window-edge void
	wr.walk_window = wwin                  # columns in the wide-FOV pan view
	wr.scripted_drive = true
	add_child(wr)
	assert(wr.player != null, "player missing after add_child")


func _physics_process(delta: float) -> void:
	if _n > SETTLE + WALK + 600:  # watchdog (~20 s extra): never hang
		print("MOVIE_FAIL watchdog ticks=%d" % _n)
		get_tree().quit(2)
		return
	if wr == null or wr.player == null:
		return  # _ready of WorldRoot not done yet (first frame)
	_n += 1
	if _n <= SETTLE:
		wr.player.move_and_turn(delta, Vector2.ZERO, -PI / 2.0, deg_to_rad(PITCH_DEG))
	elif _n <= SETTLE + WALK:
		var yaw := -PI / 2.0
		var left := SETTLE + WALK - _n
		if left < 150:  # last 2.5 s: ease view east->SSE (dir -140 deg = +X+Z)
			# sweep lands on the lake band (water cells ~x 100-140, z 128-176;
			# bearing from ~(90,62) is ~-142 deg in this yaw convention)
			yaw = lerp(-PI / 2.0, deg_to_rad(-140.0), 1.0 - float(left) / 150.0)
		wr.player.move_and_turn(delta, Vector2(0.0, 0.4), yaw, deg_to_rad(PITCH_DEG))
	else:
		var p: Vector3 = wr.player.position
		print("MOVIE_OK ticks=%d walk_frames=%d end_pos=(%.3f, %.3f, %.3f)" % [
			_n, WALK, p.x, p.y, p.z])
		get_tree().quit()
