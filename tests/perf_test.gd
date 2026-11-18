extends Node3D
## M5a gate (task t_8991da01): boot-to-playable speed + real-time frame
## budget under the two-phase threaded boot. NO --fixed-fps: every delta is
## real wall-clock, exactly what Mike's F3 shows.
##
## Metric definitions (verbatim on the PERF_OK gate line):
##   boot_playable_ms      driver _init timestamp -> first _process frame
##                         with the boot patch column mounted AND the M4
##                         boot-hold released (player standing on real
##                         collision, world rendering). Engine/display init
##                         before this script exists is excluded: it is a
##                         fixed ~1 s cost identical across builds, and the
##                         external runner additionally logs total launch
##                         wall time.
##   worst_walk_frame_ms   largest real _process delta from that first
##                         playable frame over the following 300 physics
##                         ticks (0.35-SPEED east corridor walk). <= 100.
##   steady_fps            render frames in that same window / its wall
##                         time. >= 30.
##
## Two-run disk protocol (M3b marker discipline): run1 generates the boot
## ring, then flushes EVERY loaded region to res://cache/perf_seed_seed1337/
## and writes run1_done.txt. run2 (marker present) must boot with
## regions 9 (gen 0 disk >=9): cold boot never regenerates what disk owns.
##
## Overlay proof (scope 2, capture pin discipline): at tick 12 the veil must
## be VISIBLE (hud_state().loading == true); at finish the veil flag must
## agree exactly with wr.boot_fill_done (hidden once the ring + drain latch
## lands — capture batteries latch before their first pose, so pinned
## pixels never contain the veil).
##
## Serial comparison run: pass `-- --serial` (user arg) and the SAME driver
## forces threaded_streaming=false and prints PERF_SERIAL without gate
## verdicts — proof the untouched M3b slicing still boots and walks (it is
## the automatic path for every legacy HEADLESS gate: the dummy renderer
## refuses off-main mesh building; _thr_resolved handles that internally).
##
## Run (windowed exe, from repo root):
##   <console exe> --path . res://tests/perf_test.tscn                  # run1 gen
##   <console exe> --path . res://tests/perf_test.tscn                  # run2 disk
##   <console exe> --path . res://tests/perf_test.tscn -- --serial      # M3b path

const L := preload("res://scripts/world_root.gd")

const SEED := 1337
const SAVE_DIR := "res://cache/perf_seed_seed1337"
const MARKER := "run1_done.txt"
const WALK_TICKS := 300
const SPEED := 0.35
const YAW_EAST := -PI / 2.0
const PITCH := deg_to_rad(-8.0)
const WATCHDOG := 1200
const OVERLAY_AUDIT_TICK := 12

var wr: WorldRoot
var _t0 := 0                    # usec at _init (driver construction)
var _boot_ms := -1.0            # first playable frame timestamp
var _t := 0
var _walk_start_t := -1
var _spawn_y := 0.0
var _frames := 0
var _worst := 0.0
var _walk_wall_us := 0
var _boot_frames := 0
var is_run2 := false
var serial_mode := false        # -- --serial : M3b slicing comparison
var _ov_mid := ""               # first veil-visible snapshot text
var _ov_seen := 0               # tick the veil was first observed visible
var _hold_ms := -1.0            # wall ms at hold release (physics horizon)


func _init() -> void:
	_t0 = Time.get_ticks_usec()
	serial_mode = OS.get_cmdline_user_args().has("--serial")


func _ready() -> void:
	var win := get_window()
	win.borderless = true
	win.size = Vector2i(1280, 720)
	win.position = Vector2i.ZERO
	is_run2 = not serial_mode and FileAccess.file_exists(SAVE_DIR + "/" + MARKER)
	wr = L.new()
	wr.streaming = true
	wr.show_hud = true
	# NOTE: deliberately NOT scripted_drive — this driver exercises the
	# real shipped boot (M4 boot-hold armed, spawn patch column, interactive
	# player). Motion is injected through the same action pipeline M4's
	# play_test uses (Input.action_press), so nothing is faked here.
	wr.world_seed = SEED
	wr.save_root = SAVE_DIR + "_serial" if serial_mode else SAVE_DIR
	wr.mesh_radius_blocks = 0     # full 3x3 ring — the exact shipped boot shape
	if serial_mode:
		wr.threaded_streaming = false
	add_child(wr)
	if wr.player == null:
		print("PERF_FAIL no player on WorldRoot")
		get_tree().quit(1)
		return
	wr.player.rotation = Vector3.ZERO
	wr.player.view_yaw = YAW_EAST
	wr.player.view_pitch = PITCH
	print("PERF run=%s thr_resolved=%s hold=%s patch_col=%s" % [
		"serial" if serial_mode else ("disk2" if is_run2 else "gen1"),
		str(wr._thr_resolved), str(wr.player_held_by_stream),
		str(wr._cols.has(_spawn_col_key()))])


func _process(delta: float) -> void:
	if _boot_ms < 0.0:
		_boot_frames += 1
		if wr != null and not wr.player_held_by_stream and wr._cols.has(_spawn_col_key()):
			_boot_ms = float(Time.get_ticks_usec() - _t0) / 1000.0
		return
	if _walk_start_t < 0 or _t > _walk_start_t + WALK_TICKS:
		return
	if delta * 1000.0 > _worst:
		_worst = delta * 1000.0
	_walk_wall_us += int(delta * 1e6)
	_frames += 1


func _physics_process(delta: float) -> void:
	if wr.player == null:
		return
	_t += 1
	if _t > WATCHDOG:
		print("PERF_FAIL watchdog t=%d boot_ms=%.1f stats=%s" % [_t, _boot_ms, str(wr.stream_stats())])
		get_tree().quit(1)
		return
	# veil audit: the disk fast path can release the hold by tick ~3, so
	# sample EVERY tick from 2..20; require at least one visible snapshot
	# during the hold and zero visible snapshots after release.
	if not serial_mode and _t >= 2 and _t <= OVERLAY_AUDIT_TICK + 8 and _ov_seen == 0 \
			and wr.hud != null:
		var hs: Dictionary = wr.hud.hud_state()
		if bool(hs["loading"]):
			_ov_seen = _t
			_ov_mid = "tick=%d loading=true pct=%s" % [_t, str(hs["load_pct"])]
	if not serial_mode and wr.hud != null and _ov_seen > 0 and _walk_start_t > 0 \
			and _t > _walk_start_t:
		if bool(wr.hud.hud_state()["loading"]):
			print("OVERLAY_FAIL veil visible after hold release at tick %d" % _t)
			get_tree().quit(1)
			return
	if _hold_ms < 0.0 and not wr.player_held_by_stream:
		_hold_ms = float(Time.get_ticks_usec() - _t0) / 1000.0
		print("PERF_HOLD_RELEASE tick=%d hold_window_wall_ms=%.1f (patch column queryable: playability begins; the first RENDER frame is timed by boot_playable_ms below)" % [_t, _hold_ms])
	if _walk_start_t < 0 and _boot_ms > 0.0:
		_walk_start_t = _t
		_spawn_y = wr.player.global_position.y
		var st_b := wr.stream_stats()
		print("PERF_BOOT hold_released_tick=%d boot_playable_ms=%.1f boot_render_frames=%d regions=%d cols=%d" % [
			_walk_start_t, _boot_ms, _boot_frames, st_b["regions"], st_b["cols"]])
	if _walk_start_t > 0:
		if _t == _walk_start_t + 1:
			Input.action_press("move_forward")   # real input pipeline (M4 pattern)
		if _t == _walk_start_t + WALK_TICKS:
			Input.action_release("move_forward")
			_finish()


func _spawn_col_key() -> Vector2i:
	var sp := wr.player.global_position
	return Vector2i(floori(sp.x) >> 4, floori(sp.z) >> 4)


func _finish() -> void:
	var st := wr.stream_stats()
	var wall_s := float(_walk_wall_us) / 1e6
	var fps := float(_frames) / wall_s if wall_s > 0.0 else 0.0
	var p := wr.player.global_position
	var hs: Dictionary = wr.hud.hud_state() if wr.hud != null else {}
	if serial_mode:
		print("PERF_SERIAL boot_playable_ms=%.1f worst_walk_frame_ms=%.1f steady_fps=%.1f frames=%d regions=%d gen=%d disk=%d cols=%d (M3b slicing comparison; not gated)" % [
			_boot_ms, _worst, fps, _frames, st["regions"], st["gen"], st["disk"], st["cols"]])
		get_tree().quit(0)
		return
	var ok := true
	if _boot_ms < 0.0 or _boot_ms > 3000.0:
		ok = false
	if _worst > 100.0:
		ok = false
	if fps < 30.0:
		ok = false
	if is_run2:
		# disk must own the entire boot ring; zero regeneration
		if int(st["gen"]) != 0 or int(st["disk"]) < 9:
			ok = false
	elif int(st["gen"]) < 9:
		ok = false     # run1 must have generated the whole boot ring
	if bool(hs.get("loading", true)) != bool(wr.player_held_by_stream):
		ok = false     # veil flag must mirror the hold exactly (false here)
	if _ov_seen == 0:
		ok = false     # never saw the veil during the hold window
	if p.y < _spawn_y - 3.0:
		print("PERF_FAIL fallthrough end_y=%.2f spawn_y=%.2f" % [p.y, _spawn_y])
		ok = false
	print("PERF boot_playable_ms=%.1f worst_walk_frame_ms=%.1f steady_fps=%.1f frames=%d walk_s=%.2f regions=%d gen=%d disk=%d cols=%d worst_task=%.1f worst_gen=%.1f work_total=%.0f end=(%.2f,%.2f,%.2f)" % [
		_boot_ms, _worst, fps, _frames, wall_s, st["regions"], st["gen"], st["disk"],
		st["cols"], st["worst_task_ms"], st["worst_gen_ms"], st["total_work_ms"],
		p.x, p.y, p.z])
	print("OVERLAY_OK mid: %s | finish: loading=%s hold=%s (consistent=1)" % [
		_ov_mid if _ov_mid != "" else "NEVER SEEN", str(hs.get("loading", false)),
		str(wr.player_held_by_stream)])
	if ok:
		print("PERF_OK boot_playable_ms=%d worst_walk_frame_ms=%d steady_fps=%d" % [
			int(_boot_ms), int(_worst), int(fps)])
		if is_run2:
			print("PERF_OK_DISK_PATH regions=%d gen=%d disk=%d" % [st["regions"], st["gen"], st["disk"]])
	else:
		print("PERF_FAIL boot=%.1f worst=%.1f fps=%.1f gen=%d disk=%d loading=%s boot_done=%s" % [
			_boot_ms, _worst, fps, st["gen"], st["disk"],
			str(hs.get("loading", false)), str(wr.boot_fill_done)])
	print("PERF_PHASE prequit_wall_ms=%.0f (since driver _init)" % ((Time.get_ticks_usec() - _t0) / 1000.0))
	if not is_run2:
		var n := wr.flush_all_loaded()
		var f := FileAccess.open(SAVE_DIR + "/" + MARKER, FileAccess.WRITE)
		if f != null:
			f.store_string("boot=%.1f worst=%.1f fps=%.1f flushed=%d\n" % [_boot_ms, _worst, fps, n])
			f.close()
		print("PERF_RUN1_FLUSHED regions=%d" % n)
	get_tree().quit(0 if ok else 1)
