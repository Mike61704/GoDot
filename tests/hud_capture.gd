extends Node3D
## M4 visual gate (task t_9d2d568c): the streamed, textured world WITH the
## playable HUD — crosshair dead-center, F3 debug panel on, reach highlight
## box over the aimed stone. Viewpoint = M3a2's physics-ray-probed lit stone
## bank (STONEPROBE_OK eye=(198.5,48.85,42.5) yaw=-90 pitch=-38; capture_view.gd
## owns that pose and its 645ab564 pin stays untouched — this scene adds the
## HUD layer on top and pins its own hud_capture.png sha instead).
##
## Must run WINDOWED (headless uses the dummy driver; texture reads then
## unreliable — skill). Run:
##   <console exe> --path . res://tests/hud_capture.tscn
## Waits for streaming settle near the camera (CAPTURE_WAIT progress lines),
## grabs at FRAME, asserts highlight-aims-stone + crosshair pixel delta,
## prints CAPTURE_OK with the sha, quits 0.

const L := preload("res://scripts/world_root.gd")

const STAND := Vector3(198.5, 48.85, 42.5)   # M3a2 proven viewpoint (capture_view.gd)
const YAW_DEG := -90.0
const PITCH_DEG := -38.0
const FRAME := 300                            # shimmer + streaming warm
const WATCHDOG := 2500
const OUT := "res://artifacts/hud_capture.png"
const SETTLE_R := 48.0                        # radius whose work must finish

var wr: WorldRoot
var _n := 0


func _ready() -> void:
	var win := get_window()
	# 4.7 idiom (the WINDOW_MODE_* enum family is gone; borderless is a
	# member — legacy pins use exactly this). Mirror capture_view.gd
	# bit-for-bit: borderless at the screen's native 2560x1440 so this
	# image aligns pixel-for-pixel with terrain_capture.png for auditing.
	win.borderless = true
	win.size = DisplayServer.screen_get_size()
	win.position = Vector2i.ZERO
	wr = L.new()
	wr.streaming = true
	wr.scripted_drive = true        # no live input needed: the world is the set piece
	wr.show_hud = true              # M4 subject: crosshair + debug + highlight
	wr.world_seed = 1337
	wr.save_root = "res://cache/m4_capture_seed"  # scratch; never dirtied (no edits)
	wr.spawn_valid = true
	wr.spawn_point = STAND
	wr.mesh_radius_blocks = SETTLE_R
	add_child(wr)
	if wr.player == null:
		push_error("HUD-CAP: WorldRoot did not spawn a player (make_player?)")
		return
	# The external-drive pattern from capture_view/M3b: pose set once after
	# add_child (world + collision built synchronously inside it), then
	# physics never fights the scripted camera.
	wr.player.rotation = Vector3.ZERO
	wr.player.rotation.y = deg_to_rad(YAW_DEG)
	var cam: Camera3D = wr.player.get_node("Camera3D")
	cam.rotation = Vector3.ZERO
	cam.rotation.x = deg_to_rad(PITCH_DEG)
	wr.hud.set_debug(true)  # debug panel IN the proof image


func _process(_dt: float) -> void:
	if wr == null or wr.player == null:
		return
	_n += 1
	if _n > WATCHDOG:
		print("CAPTURE_FAIL watchdog: HUD never got a settled frame by frame %d stats=%s" % [_n, str(wr.stream_stats())])
		get_tree().quit(2)
		return
	if _n < FRAME:
		return
	if not wr.streaming_settled(SETTLE_R):
		if _n % 60 == 0:
			var st := wr.stream_stats()
			print("CAPTURE_WAIT frame=%d regions=%d cols=%d pending_gen=%d pending_cols=%d" % [
				_n, st["regions"], st["cols"], st["pending_gen"], st["pending_cols"]])
		return
	_grab()


func _grab() -> void:
	var img := get_viewport().get_texture().get_image()
	var w := img.get_width()
	var h := img.get_height()
	var hs: Dictionary = wr.hud.hud_state()
	var bt: Array = hs["block_target"]
	var ok := true
	# 1) data-side: the center-screen ray must aim a solid GROUND block at
	#    the probe bank. (M3a2's physics probe reported STONE for this
	#    face; raycast_voxel's DDA attributes the entry point to the
	#    adjacent DIRT voxel — physics position-in-cell vs DDA first-enter
	#    differ by one step at face boundaries, so the gate accepts any
	#    solid ground id and prints the actual one.)
	var id := wr.get_block_world(int(bt[0]), int(bt[1]), int(bt[2]))
	var hilite_ok := bool(hs["crosshair"]) and id in WorldRoot.GROUND_IDS \
		and bool(hs["debug"]) and str(hs["debug_text"]).length() > 20
	if not hilite_ok:
		ok = false
		print("CAPTURE_FAIL highlight/aim: target=(%d,%d,%d) id=%d cross=%s debug=%s text=%d" % [
			bt[0], bt[1], bt[2], id, str(hs["crosshair"]), str(hs["debug"]),
			str(hs["debug_text"]).length()])
	# 2) pixel-side: crosshair bar vs same row 24 px off-bar (outside the
	#    12 px arms). White-on-stone delta must be obvious.
	var luma_in := img.get_pixelv(Vector2i(w / 2, h / 2)).get_luminance()
	var luma_out := img.get_pixelv(Vector2i(w / 2 + 24, h / 2)).get_luminance()
	var delta := absf(luma_in - luma_out)
	if delta < 0.10:
		ok = false
		print("CAPTURE_FAIL crosshair invisible: in=%.3f out=%.3f delta=%.3f" % [luma_in, luma_out, delta])
	img.save_png(OUT)
	var raw := FileAccess.get_file_as_bytes(OUT)
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(raw)
	var sha := ctx.finish().hex_encode()
	if not ok:
		get_tree().quit(1)
		return
	var st2 := wr.stream_stats()
	print("CAPTURE_OK %s size=%dx%d bytes=%d sha256=%s" % [OUT, w, h, raw.size(), sha])
	print("CAPTURE_HUD fps=%.1f regions=%d worst_frame_ms=%.1f highlight_cell=(%d,%d,%d) block=%s crosshair_luma_delta=%.3f debug_chars=%d mouse_captured=%s" % [
		hs["fps"], st2["regions"], st2["worst_frame_ms"], bt[0], bt[1], bt[2],
		Blocks.NAMES[id], delta, str(hs["debug_text"]).length(), str(hs["mouse_captured"])])
	get_tree().quit(0)
