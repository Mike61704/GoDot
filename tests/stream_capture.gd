extends Node3D
## M3b gate 5: windowed continuity proof — one camera frame across the
## region (0,0)/(1,0) border at world x=256 in the STREAMED infinite world.
## Run: <editor> --path . --scene res://tests/stream_capture.tscn
## Seed 4242, fresh save_root (all-regions generated, so no scripted dig hole
## from stream_test lives in this shot). The player is frozen (scripted_drive)
## on a t=43 ridge crest at (250,107) looking east: the border plane x=256
## crosses mid-frame with region (0,0) slope in the near field and region
## (1,0) valley + hills beyond, all one continuous surface. Shot fires only
## after the streamer fully drains (9 regions, zero pending columns) +
## stabilization, so no unmeshed holes exist anywhere in the frustum. Prints
## CAPTURE_OK.

const SEED := 4242
# Ridge-top overlook vantage (probe_line/probe_vantage data): standing on the
# t=43 crest at z=107 and looking east DOWN into the t=31..35 valley, the
# x=256 region border crosses the frame mid-shot with terrain of BOTH regions
# continuously in view (near slope = region (0,0), valley + far hills east =
# region (1,0)); every other border vantage is a saddle cut with walls <15 m.
const STAND := Vector3(250.5, 45.45, 107.5)
const YAW_DEG := -90.0   # face +X (east), straight across the border (M2 yaw convention)
const PITCH_DEG := -12.0
const OUT := "res://artifacts/stream_capture.png"
const MAX_ITERS := 4000  # streamer work dominates frames; generous ceiling
const STABILIZE := 45    # rendered frames after full drain (shadows/temporal)

var _n := 0
var _drain_iters := 0
var _captured := false
var wr  # WorldRoot


func _ready() -> void:
	# Borderless, exactly the virtual screen (session-0 display is 1024x768;
	# oversized windows get engine-padded with black pillarbox strips).
	get_window().borderless = true
	get_window().size = DisplayServer.screen_get_size()
	get_window().position = Vector2i.ZERO
	var WRG := preload("res://scripts/world_root.gd")
	wr = WRG.new()
	wr.streaming = true
	wr.world_seed = SEED
	wr.save_root = "res://cache/stream_capture"  # isolated: never touches test saves
	wr.scripted_drive = true                     # frozen camera; no fall drift
	wr.spawn_valid = true
	wr.spawn_point = STAND
	add_child(wr)  # tree active: _ready runs now, incl. boot region + first slice
	assert(wr.player != null, "player missing after add_child")
	wr.player.rotation = Vector3.ZERO
	wr.player.rotation.y = deg_to_rad(YAW_DEG)
	var cam: Camera3D = wr.player.get_node("Camera3D")
	cam.rotation.x = deg_to_rad(PITCH_DEG)


func _process(_dt: float) -> void:
	_n += 1
	if _captured:
		return
	var st: Dictionary = wr.stream_stats()
	var drained := (st["regions"] as int) >= 9 and (st["pending_gen"] as int) == 0 \
		and (st["pending_cols"] as int) == 0
	_drain_iters = _drain_iters + 1 if drained else 0
	if _n > MAX_ITERS:
		print("CAPTURE_FAIL watchdog iters=%d stats=%s" % [_n, str(st)])
		get_tree().quit(2)
		return
	if _drain_iters < STABILIZE:
		return
	_captured = true
	DirAccess.make_dir_recursive_absolute("res://artifacts")
	var img := get_viewport().get_texture().get_image()
	if img.save_png(OUT) != OK:
		print("CAPTURE_FAIL save err path=", OUT)
		get_tree().quit(1)
		return
	var bytes := FileAccess.get_file_as_bytes(OUT)
	var hc := HashingContext.new()
	hc.start(HashingContext.HASH_SHA256)
	hc.update(bytes)
	print("CAPTURE_OK %s size=%dx%d bytes=%d sha256=%s streamed=regions:%d cols:%d gen:%d worst_frame_ms:%.1f" % [
		OUT, img.get_width(), img.get_height(), bytes.size(), hc.finish().hex_encode(),
		st["regions"], st["cols"], st["gen"], st["worst_frame_ms"]])
	get_tree().quit()
