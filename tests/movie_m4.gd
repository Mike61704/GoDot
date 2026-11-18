extends Node3D
## M4 gate (task t_9d2d568c): 30-second scripted movie through the finished
## PLAYABLE build — infinite streaming world, textures, HUD crosshair + reach
## highlight live on screen the whole ride. Seed 1337 corridor: idle while
## regions stream in, 9 s east along the dead-flat z=64.5 corridor, yaw sweep,
## 9 s west back, 4 s lake look. 1280x720 borderless keeps the AVI inside the
## 25 MB board-attach cap.
##
## --fixed-fps 30 caps RENDER/movie rate only; physics still runs 60 Hz =>
## exactly 2 physics ticks per movie frame (M2 lesson). 1800 ticks = 900
## frames = 30.00 s. The pattern is keyed to TICK counts (fixed-dt physics
## is deterministic); the only machine-dependent part — streaming settle —
## is ASSERTED at tick T_SETTLE, never assumed.
##
## Run (windowed; the AVI path must be absolute — 4.7 lands relative paths
## oddly, and always FIND the *.avi afterwards before calling it missing):
##   <console exe> --path . res://tests/movie_m4.tscn \
##       --write-movie C:/abs/path/m4_walk_30s.avi --fixed-fps 30

const L := preload("res://scripts/world_root.gd")

const SIZE := Vector2i(1280, 720)
const T_SETTLE := 360          # 6 s: world pops in, crosshair aims at ground, box live
const T_WALK1_END := 900       # +9 s east  (x ~77.5 -> ~93, corridor to ~102)
const T_TURN_END := 1020       # +2 s yaw sweep east -> west, standing still
const T_WALK2_END := 1560      # +9 s west  (back near spawn, ~x78)
const T_TAIL_LERP_END := 1620  # +1 s yaw sweep toward the lake
const T_QUIT := 1800           # hold; exactly 900 movie frames
const WATCHDOG := 4200

const YAW_EAST := -PI / 2.0
const YAW_WEST := PI / 2.0
const YAW_LAKE := deg_to_rad(-140.0)
const PITCH := deg_to_rad(-8.0)
const SPEED := 0.35            # fraction of walk speed (M2 movie convention)
const SETTLE_R := 48.0

var wr: WorldRoot
var _t := 0


func _ready() -> void:
	var win := get_window()
	win.borderless = true  # 4.7: borderless is a member, not a WINDOW_MODE enum
	win.size = SIZE
	win.position = Vector2i.ZERO
	wr = L.new()
	wr.streaming = true
	wr.scripted_drive = true     # external-drive player: this driver owns motion
	wr.show_hud = true           # crosshair + highlight IN the movie (M4 subject)
	wr.world_seed = 1337         # the shipped world (README PLAYING section)
	wr.save_root = "res://cache/m4_movie_seed"  # scratch; no edits, nothing dirtied
	wr.mesh_radius_blocks = SETTLE_R
	add_child(wr)
	if wr.player == null:
		push_error("MOVIE-M4: no player on WorldRoot (make_player?)")
		return
	wr.player.rotation = Vector3.ZERO


func _physics_process(delta: float) -> void:
	if wr.player == null:
		return
	_t += 1
	if _t > WATCHDOG:
		print("MOVIE_FAIL watchdog=%d stats=%s" % [_t, str(wr.stream_stats())])
		get_tree().quit(1)
		return
	if _t == T_SETTLE and not wr.streaming_settled(SETTLE_R):
		print("MOVIE_FAIL streaming not settled by tick %d stats=%s" % [_t, str(wr.stream_stats())])
		get_tree().quit(1)
		return
	var yaw := YAW_EAST
	var mv := Vector2.ZERO
	if _t > T_SETTLE and _t <= T_WALK1_END:
		mv = Vector2(0.0, SPEED)                       # east
	elif _t > T_WALK1_END and _t <= T_TURN_END:
		var f1 := float(_t - T_WALK1_END) / float(T_TURN_END - T_WALK1_END)
		yaw = lerp(YAW_EAST, YAW_WEST, clampf(f1, 0.0, 1.0))
	elif _t > T_TURN_END and _t <= T_WALK2_END:
		yaw = YAW_WEST
		mv = Vector2(0.0, SPEED)                       # west, back along the corridor
	else:
		yaw = YAW_WEST
		if _t <= T_TAIL_LERP_END:
			var f2 := float(_t - T_WALK2_END) / float(T_TAIL_LERP_END - T_WALK2_END)
			yaw = lerp(YAW_WEST, YAW_LAKE, clampf(f2, 0.0, 1.0))
	wr.player.move_and_turn(delta, mv, yaw, PITCH, false)
	if _t == T_SETTLE:
		var st0 := wr.stream_stats()
		print("MOVIE_M4_CHECK tick=%d settled=1 regions=%d cols=%d" % [_t, st0["regions"], st0["cols"]])
	if _t >= T_QUIT:
		var st := wr.stream_stats()
		var p := wr.player.global_position
		print("MOVIE_OK ticks=%d frames_target=%d end_pos=(%.3f, %.3f, %.3f) seed=%d settled=%s stream=(regions=%d gen=%d disk=%d worst_frame_ms=%.1f worst_gen_ms=%.1f)" % [
			_t, _t / 2, p.x, p.y, p.z, 1337, str(wr.streaming_settled(SETTLE_R)),
			st["regions"], st["gen"], st["disk"], st["worst_frame_ms"], st["worst_gen_ms"]])
		get_tree().quit()
