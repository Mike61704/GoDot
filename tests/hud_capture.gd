extends Node3D
## M4 visual gate (task t_9d2d568c), rev 2 per orchestrator steer 23:45:
## the streamed, textured world WITH the playable HUD (crosshair dead-center,
## F3 debug panel on, reach highlight over the aimed block), photographed
## CLOSE-RANGE so texture grain is legible, and proven with the boundary-
## foolproof grain metric computed IN-ENGINE: whole-frame unique-color count
## and adjacent-pixel change rate (close textured frames must score
## uniq>2000 or change>10%; a flat/distant panorama cannot fake those).
##
## Design: after streaming settles, the driver walks a small battery of
## candidate poses around M3a2's physics-probed stone bank (lit -X face at
## x~196.9, seed 1337), measures each, picks the best PASSING pose that also
## aims a solid ground block, re-warms it, and fires the canonical shot.
## Then it hides the HUD (layer + highlight) and grabs a same-run no-HUD
## reference into res://cache/ for the control-zone pixel diff (hud_audit).
##
## Must run WINDOWED (headless = dummy driver, texture reads unreliable).
##   <console exe> --path . res://tests/hud_capture.tscn
## Prints POSE_METRICS x4, POSE_PICK, then CAPTURE_OK + CAPTURE_HUD +
## CAPTURE_GRAIN and NOHUD_OK; quits 0 on pass, 1 on any assert failure.

const L := preload("res://scripts/world_root.gd")

const FRAME := 300          # boot shimmer + streaming warm before probing
const W_PROBE := 75         # min frames to settle a probe pose
const T_PROBE := 600        # max frames a probe pose will wait for settle
const W_CANON := 150        # extra warm at the winning pose before the shot
const W_NOHUD := 90         # warm for the no-HUD reference
const WATCHDOG := 4200
const OUT := "res://artifacts/hud_capture.png"
const NOHUD := "res://cache/hud_nohud.png"
const SETTLE_R := 48.0      # radius whose work must finish (streaming gate)
const SETTLE_PROBE := 36.0  # tighter radius that must be done per shot

# Camera-eye poses; feet = eye - (0,0.75,0) (Camera3D local y). A is the old
# M3a2 pin pose (kept as battery control: it measured uniq=1616/change=2.38%
# -> FAILS the grain metric: at 1.6 blocks the 16-px wall texel magnifies to
# ~36 screen px, so NEAREST plateaus kill the adjacent-change rate).
var POSES: Array = [
	{"n": "A_base16",  "eye": Vector3(198.5, 49.6, 42.5), "yaw": -90.0, "pitch": -38.0},
	{"n": "B_wall3",   "eye": Vector3(200.1, 49.6, 42.5), "yaw": -90.0, "pitch": -24.0},
	{"n": "C_bank5",   "eye": Vector3(201.7, 50.4, 42.5), "yaw": -90.0, "pitch": -14.0},
	{"n": "D_wide7",   "eye": Vector3(204.3, 51.2, 41.4), "yaw": -93.0, "pitch": -12.0},
]

var wr: WorldRoot
var _n := 0
var _phase := 0            # 0 warm | 1 probe battery | 2 canonical | 3 nohud
var _pidx := 0
var _pt := 0
var _best := -1
var _best_score := -1.0
var _hud_off := false


func _ready() -> void:
	var win := get_window()
	# 4.7 idiom (the WINDOW_MODE_* enum family is gone; borderless is a
	# member). Native 2560x1440 borderless keeps this frame comparable
	# pixel-wise with terrain_capture.png / capture_view.gd's 645ab564 pin
	# wherever poses coincide, and the metric math runs on the real res.
	win.borderless = true
	win.size = DisplayServer.screen_get_size()
	win.position = Vector2i.ZERO
	wr = L.new()
	wr.streaming = true
	wr.scripted_drive = true        # external drive: poses pin every frame
	wr.show_hud = true              # M4 subject: crosshair + debug + highlight
	wr.world_seed = 1337
	wr.save_root = "res://cache/m4_capture_seed"  # scratch; never dirtied
	wr.spawn_valid = true
	wr.spawn_point = POSES[0]["eye"] - Vector3(0, 0.75, 0)
	wr.mesh_radius_blocks = SETTLE_R
	add_child(wr)
	if wr.player == null:
		push_error("HUD-CAP: WorldRoot did not spawn a player (make_player?)")
		return
	wr.hud.set_debug(true)  # debug panel IN the proof image


func _set_pose(p: Dictionary) -> void:
	var eye: Vector3 = p["eye"]
	wr.player.global_position = eye - Vector3(0, 0.75, 0)
	wr.player.velocity = Vector3.ZERO
	wr.player.rotation = Vector3.ZERO
	wr.player.rotation.y = deg_to_rad(float(p["yaw"]))
	var cam: Camera3D = wr.player.get_node("Camera3D")
	cam.rotation = Vector3.ZERO
	cam.rotation.x = deg_to_rad(float(p["pitch"]))


func _process(_dt: float) -> void:
	if wr == null or wr.player == null:
		return
	_n += 1
	if _n > WATCHDOG:
		print("CAPTURE_FAIL watchdog: never produced the HUD shot; stats=%s" % str(wr.stream_stats()))
		get_tree().quit(2)
		return
	match _phase:
		0:
			if _n < FRAME:
				return
			if not wr.streaming_settled(SETTLE_R):
				if _n % 60 == 0:
					var st := wr.stream_stats()
					print("CAPTURE_WAIT frame=%d regions=%d cols=%d pending_gen=%d pending_cols=%d" % [
						_n, st["regions"], st["cols"], st["pending_gen"], st["pending_cols"]])
				return
			_phase = 1
			_pt = 0
		1:
			_set_pose(POSES[_pidx])
			_pt += 1
			if _pt < W_PROBE:
				return
			if not wr.streaming_settled(SETTLE_PROBE) and _pt < T_PROBE:
				return
			if _pt >= T_PROBE:
				print("POSE_WARN %s settle timeout at frame %d (shooting anyway; metric judges)" % [str(POSES[_pidx]["n"]), _pt])
			_probe()
		2:
			_set_pose(POSES[_best])
			_pt += 1
			if _pt < W_CANON:
				return
			if not wr.streaming_settled(SETTLE_PROBE):
				return
			_grab_final()
		3:
			_set_pose(POSES[_best])
			_pt += 1
			if _pt < W_NOHUD:
				return
			_grab_nohud()


func _aim_check(img: Image) -> Dictionary:
	# center-ray aims a solid GROUND block (DDA vs physics differ by one cell
	# at face boundaries -> accept any ground id, print the actual one) and
	# the white crosshair bar beats the same row 24 px off-bar.
	var hs: Dictionary = wr.hud.hud_state()
	var bt: Array = hs["block_target"]
	var id := wr.get_block_world(int(bt[0]), int(bt[1]), int(bt[2]))
	var w := img.get_width()
	var h := img.get_height()
	var luma_in := img.get_pixelv(Vector2i(w / 2, h / 2)).get_luminance()
	var luma_out := img.get_pixelv(Vector2i(w / 2 + 24, h / 2)).get_luminance()
	var delta := absf(luma_in - luma_out)
	var ok := bool(hs["crosshair"]) and id in WorldRoot.GROUND_IDS and bool(hs["debug"]) \
		and str(hs["debug_text"]).length() > 20 and delta >= 0.10
	return {"ok": ok, "bt": bt, "id": id, "delta": delta, "hs": hs}


func _probe() -> void:
	var img := get_viewport().get_texture().get_image()
	var m := _img_metrics(img)
	var ac := _aim_check(img)
	var uniq := int(m[0])
	var chg := float(m[1])
	var score := maxf(float(uniq) / 2000.0, chg / 10.0)
	print("POSE_METRICS %s uniq=%d change=%.2f%% score=%.3f aim_ok=%s block=%s" % [
		str(POSES[_pidx]["n"]), uniq, chg, score, str(bool(ac["ok"])), str(Blocks.NAMES[int(ac["id"])])])
	if bool(ac["ok"]) and score > _best_score:
		_best_score = score
		_best = _pidx
	_pidx += 1
	_pt = 0
	if _pidx >= POSES.size():
		if _best < 0:
			print("CAPTURE_FAIL no probe pose aimed a ground block with HUD on")
			get_tree().quit(1)
			return
		if _best_score < 1.0:
			print("CAPTURE_GRAIN_FAIL best pose score %.3f (uniq/2000 or change/10) — retune POSES battery" % _best_score)
			get_tree().quit(1)
			return
		print("POSE_PICK %s score=%.3f" % [str(POSES[_best]["n"]), _best_score])
		_phase = 2
		_pt = 0


func _grab_final() -> void:
	var img := get_viewport().get_texture().get_image()
	var m := _img_metrics(img)
	var uniq := int(m[0])
	var chg := float(m[1])
	var ac := _aim_check(img)
	var hs: Dictionary = ac["hs"]
	var bt: Array = ac["bt"]
	var ok := bool(ac["ok"])
	var pass_grain := uniq > 2000 or chg > 10.0
	if not pass_grain:
		ok = false
		print("CAPTURE_FAIL grain metric on the canonical shot: uniq=%d change=%.2f%%" % [uniq, chg])
	if not ok:
		img.save_png("res://cache/hud_fail.png")
		print("CAPTURE_FAIL final: target=(%d,%d,%d) id=%d delta=%.3f cross=%s debug=%s" % [
			bt[0], bt[1], bt[2], int(ac["id"]), float(ac["delta"]), str(hs["crosshair"]), str(hs["debug"])])
		get_tree().quit(1)
		return
	img.save_png(OUT)
	var raw := FileAccess.get_file_as_bytes(OUT)
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(raw)
	var sha := ctx.finish().hex_encode()
	var st2 := wr.stream_stats()
	var w := img.get_width()
	var h := img.get_height()
	print("CAPTURE_OK %s size=%dx%d bytes=%d sha256=%s" % [OUT, w, h, raw.size(), sha])
	print("CAPTURE_HUD pose=%s fps=%.1f regions=%d worst_frame_ms=%.1f highlight_cell=(%d,%d,%d) block=%s crosshair_luma_delta=%.3f debug_chars=%d mouse_captured=%s" % [
		str(POSES[_best]["n"]), float(hs["fps"]), int(st2["regions"]), float(st2["worst_frame_ms"]),
		int(bt[0]), int(bt[1]), int(bt[2]), str(Blocks.NAMES[int(ac["id"])]),
		float(ac["delta"]), str(hs["debug_text"]).length(), str(hs["mouse_captured"])])
	print("CAPTURE_GRAIN uniq=%d change=%.2f%% threshold=uniq>2000 or change>10.0 PASS" % [uniq, chg])
	wr.hud.visible = false
	if wr.hud._highlight != null:
		wr.hud._highlight.visible = false
	_hud_off = true
	_phase = 3
	_pt = 0


func _grab_nohud() -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(NOHUD)
	var raw := FileAccess.get_file_as_bytes(NOHUD)
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(raw)
	print("NOHUD_OK %s bytes=%d sha256=%s hud_off=%s" % [NOHUD, raw.size(), ctx.finish().hex_encode(), str(_hud_off)])
	get_tree().quit(0)


# Whole-frame unique RGB colors + horizontal adjacent-pixel change rate
# over the REAL render (boundary-foolproof: flat fills wash to a few
# hundred colors; magnified NEAREST plateaus and distance minification
# both fail at least one leg, and this gate needs one leg's PASS).
func _img_metrics(img: Image) -> Array:
	var w := img.get_width()
	var h := img.get_height()
	# The windowed viewport texture hands back RGB8 (3 B/px — proven by the
	# 11059200 = 2560*1440*3 out-of-bounds on the first attempt); force a
	# deterministic RGBA8 layout before doing byte math.
	img.convert(Image.FORMAT_RGBA8)
	var d := img.get_data()
	var seen := {}
	var chg := 0
	var tot := 0
	for y in h:
		var row: int = y * w * 4
		for x in w:
			var i: int = row + x * 4
			seen[(d[i] << 16) | (d[i + 1] << 8) | d[i + 2]] = true
			if x > 0:
				if d[i] != d[i - 4] or d[i + 1] != d[i - 3] or d[i + 2] != d[i - 2]:
					chg += 1
				tot += 1
	return [seen.size(), 100.0 * chg / float(tot)]
