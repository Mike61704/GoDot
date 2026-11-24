extends SceneTree
## M4 gate (task t_9d2d568c): drive the REAL game loop headless — named
## input actions, injected raw mouse events, HUD snapshot, quit-save.
## Run twice in fresh processes (marker: cache/m4_play_seed/.run1):
##   run 1: seed 4242 (M3b's proven dead-flat z=99 corridor straddling the
##          region (0,0)/(1,0) border), internal-drive player (NOT
##          external_drive — this tests the shipped input path):
##          capture-mode assert, mouse-look yaw/pitch deltas from an
##          InputEventMouseMotion push, LMB break through world_root's
##          raycast edit, WASD moves along the LOOKED direction via
##          Input.action_press, F3 debug toggle through the input pipeline,
##          ESC capture RELEASE then ESC-to-menu save-return (M6 two-step),
##          hud_state() numbers,
##          the ESC-to-menu flush writes r_0_0.gdr under seed_4242/ (M6:
##          after the flush the game returns to the main menu, no quit).
##          Prints INPUT_OK / HUD_OK / MENU_RETURN_FLUSH / PLAY_FLUSH_OK,
##          marker records the dig.
##   run 2: region (0,0) must load from DISK with run 1's dug cell AIR
##          (PLAY_RELOAD_OK — quit-save round trip), then the same battery
##          digs the NEXT cell (256,31,99) — lands in region (1,0), also
##          exercising the cross-region border rebuild path.
## Quit-save note (M6 re-pin, task t_ee253a23): the disk file now comes from
## the ESC-to-menu flush_dirty() - the EXACT same call the WM_CLOSE/PREDELETE
## quit paths fire - so the quit-to-save promise stays proven through the same
## code, and the run-2 reload remains the durable assertion.

const L := preload("res://scripts/world_root.gd")

const SEED := 4242
const SPAWN := Vector3(254.5, 23.45, 99.5)    # M3b stream_test corridor (M13e: top y=21, was 31)
const YAW0 := -PI / 2.0                        # face down +X corridor
const SAVE_DIR := "res://cache/m4_play_seed"
const MARKER := "res://cache/m4_play_seed/.run1"
const MAX_TICKS := 3000
const SETTLE_MAX := 1500
const REL := Vector2(-40, 360)                 # mouse: +0.1 yaw, -0.9 pitch
const YAW_D := 0.1
const PITCH_D := -0.9
const WALK_TICKS := 15

var wr: WorldRoot
var driver: RunDriver
var is_run1 := false
var failed := false
var dug_run1 := Vector3i(9999, 9999, 9999)     # parsed from marker in run 2


## DirAccess 4.7 has no recursive remove (see stream_test for the story).
static func _wipe_dir(path: String) -> void:
	var da := DirAccess.open(path)
	if da == null:
		return
	da.list_dir_begin()
	while true:
		var e := da.get_next()
		if e.is_empty():
			break
		if e == "." or e == "..":
			continue
		var p := path.path_join(e)
		if da.current_is_dir():
			_wipe_dir(p)
		else:
			DirAccess.remove_absolute(p)
	da.list_dir_end()
	DirAccess.remove_absolute(path)


func _initialize() -> void:
	is_run1 = not FileAccess.file_exists(MARKER)
	if is_run1:
		_wipe_dir(SAVE_DIR)
		DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	else:
		var f := FileAccess.open(MARKER, FileAccess.READ)
		if f == null:
			_fail("marker unreadable: " + MARKER)
			return
		var w := f.get_line().split(" ")
		f.close()
		if w.size() != 4 or w[0] != "dug":
			_fail("marker malformed: " + MARKER)
			return
		dug_run1 = Vector3i(int(w[1]), int(w[2]), int(w[3]))
	wr = L.new()
	wr.streaming = true
	wr.world_seed = SEED
	wr.save_root = SAVE_DIR
	wr.flush_interval = 1e9          # only the explicit flush + quit hooks write
	wr.scripted_drive = false        # the shipped internal input loop, for real
	wr.show_hud = true
	wr.mesh_radius_blocks = 48.0     # settle only near the spawn corridor
	wr.spawn_valid = true
	wr.spawn_point = SPAWN
	root.add_child(wr)
	# _ready is DEFERRED to frame 1 in --script mode (M2/M3b lesson): the
	# driver gates on wr.player != null in its OWN first physics tick.
	driver = RunDriver.new()
	driver.wr = wr
	driver.host = self
	root.add_child(driver)


func _fail(msg: String) -> void:
	if not failed:
		failed = true
		print("PLAY_FAIL %s" % msg)
		quit(1)


# ---------------------------------------------------------------------------

class RunDriver extends Node:
	var wr: WorldRoot
	var host            # outer SceneTree script
	var tick := 0
	var phase := 0      # 0 settle, 1 look-inject, 2 look-verify, 3 dig-push,
						# 4 dig-verify, 5 walk, 6 walk-verify, 7 f3-push,
						# 8 f3-verify+esc1, 9 esc2->menu-wait (M6), 10 report
	var extra := 0
	var yaw0 := 0.0
	var pitch0 := 0.0
	var walk_from := Vector3.ZERO
	var walk_dist := 0.0
	var walk_cos := 0.0
	var dig_cell := Vector3i.ZERO
	var dig_hold_frames := 0
	var dig_was := -99
	var esc_seen := 0
	var esc_menu_landed := false  # M6: phase 9 saw the menu as current_scene

	func _physics_process(_delta: float) -> void:
		if wr.player == null:
			return  # frame 1: WorldRoot._ready has not run yet
		if tick == 0:
			_boot_checks()
		tick += 1
		if tick > MAX_TICKS:
			host._fail("watchdog tick=%d phase=%d" % [tick, phase])
			return
		match phase:
			0:  # stream near the spawn before anything else
				if not wr.streaming_settled(48.0):
					if tick > SETTLE_MAX:
						host._fail("streaming never settled by tick %d" % tick)
					return
				extra += 1
				if extra >= 30:
					var st := wr.stream_stats()
					if st["regions"] < 4:
						host._fail("only %d regions loaded" % st["regions"])
						return
					if wr.player_held_by_stream:
						host._fail("M4 boot-hold never released after settle")
						return
					if is_src_ok():
						phase = 1
						extra = 0
			1:
				wr.player.view_yaw = YAW0  # corridor orientation, like walk gates
				wr.player.view_pitch = 0.0
				yaw0 = wr.player.view_yaw
				pitch0 = wr.player.view_pitch
				_push_motion(REL)
				phase = 2
			2:
				extra += 1
				if extra < 2:
					return
				var y: float = wr.player.view_yaw
				var p: float = wr.player.view_pitch
				if absf(y - (yaw0 + YAW_D)) > 1e-12:
					host._fail("mouse yaw delta %.12f != %.2f" % [y - yaw0, YAW_D])
					return
				if absf(p - (pitch0 + PITCH_D)) > 1e-12:
					host._fail("mouse pitch delta %.12f != %.1f" % [p - pitch0, PITCH_D])
					return
				var cam := wr.player.get_node("Camera3D") as Camera3D
				# rotation.x is EULER-EXTRACTED from the stored Basis on read,
				# so it can't be bit-identical to the written float (~1e-8
				# round-trip jitter measured) — 1e-6 still proves live tracking.
				if absf(cam.rotation.x - p) > 1e-6:
					host._fail("camera pitch %.6f != view pitch %.6f" % [cam.rotation.x, p])
					return
				phase = 3
			3:
				var cam := wr.player.get_node("Camera3D") as Camera3D
				var hit := L.raycast_voxel(cam.global_position,
					-cam.global_transform.basis.z, L.REACH)
				if hit.is_empty():
					host._fail("no dig target within %s m (pitch %.2f)" % [L.REACH, wr.player.view_pitch])
					return
				dig_cell = hit["block"]
				dig_was = wr.get_block_world(dig_cell.x, dig_cell.y, dig_cell.z)
				if not Blocks.is_solid(dig_was):
					host._fail("ray hit non-solid id=%d at %s" % [dig_was, str(dig_cell)])
					return
				if host.is_run1:
					if dig_cell == host.dug_run1:
						host._fail("unreachable: run1 dig == marker cell")
					if wr.region_source(0, 0) != "gen":
						host._fail("run1 start region(0,0) src=%s (fresh dir expected gen)"
							% wr.region_source(0, 0))
						return
				else:
					if wr.region_source(0, 0) != "disk":
						host._fail("run2 region(0,0) src=%s (quit-save file never written?)"
							% wr.region_source(0, 0))
						return
					if wr.get_block_world(host.dug_run1.x, host.dug_run1.y, host.dug_run1.z) != Blocks.Id.AIR:
						host._fail("run2: run-1 dug cell %s not AIR on disk-loaded data"
							% str(host.dug_run1))
						return
					if dig_cell == host.dug_run1:
						host._fail("run2 ray did not advance past the persisted hole")
						return
					print("PLAY_RELOAD_OK seed=%d region(0,0)=disk dug1=%s confirmed_AIR cross-process (next cell %s is this run's LMB target)" % [
						SEED, str(host.dug_run1), str(dig_cell)])
				_push_mouse_button(MOUSE_BUTTON_LEFT)
				# M9 HOLD-TO-MINE HARNESS LAW: stone breaks at 1.2 s, so a
				# press + a few ticks asserts a mechanic that no longer
				# exists. Hold 90 frames @60 Hz = 1.5 s > stone (mike_repro
				# proven), then release + 2 settle ticks before the AIR read.
				dig_hold_frames = 90
				phase = 4
			4:
				# LMB stays DOWN here (same flag semantics as mike_repro
				# hold_click); swing state machine ticks unconditionally.
				if dig_hold_frames > 0:
					dig_hold_frames -= 1
					if dig_hold_frames == 0:
						var ru := InputEventMouseButton.new()
						ru.button_index = MOUSE_BUTTON_LEFT
						ru.pressed = false
						ru.global_position = Vector2(640, 360)
						get_tree().root.push_input(ru)
						phase = 45
					return
			45:
				extra += 1
				if extra < 2:
					return
				if wr.get_block_world(dig_cell.x, dig_cell.y, dig_cell.z) != Blocks.Id.AIR:
					host._fail("LMB break did not open the cell %s" % str(dig_cell))
					return
				var st := wr.stream_stats()
				if st["dirty"] < 1:
					host._fail("edit marked no region dirty")
					return
				walk_from = wr.player.global_position
				Input.action_press("move_forward")
				if not Input.is_action_pressed("move_forward"):
					host._fail("action_press not seen by Input map (project.godot?)")
					return
				phase = 5
			5:
				extra += 1
				if extra >= WALK_TICKS:
					Input.action_release("move_forward")
					phase = 6
			6:
				var d: Vector3 = wr.player.global_position - walk_from
				d.y = 0.0
				walk_dist = d.length()
				var dir := Basis(Vector3.UP, wr.player.view_yaw) * Vector3(0, 0, -1)
				if walk_dist < 0.4:
					host._fail("WASD forward moved only %.2f m" % walk_dist)
					return
				walk_cos = d.normalized().dot(dir.normalized())
				if walk_cos < 0.95:
					host._fail("walk dir %.4f off the looked heading (dot=%.4f)" % [wr.player.view_yaw, walk_cos])
					return
				_push_key(KEY_F3)
				phase = 7
			7:
				extra += 1
				if extra < 6:
					return
				var hs: Dictionary = host.hud_state()
				if not bool(hs["debug"]):
					host._fail("F3 press did not open the debug panel")
					return
				if str(hs["debug_text"]).length() < 20:
					host._fail("debug panel text empty")
					return
				_push_key(KEY_ESCAPE)
				phase = 8
			8:
				extra += 1
				if extra < 2:
					return
				if wr.player.captured():
					host._fail("ESC press did not clear capture intent")
					return
				esc_seen += 1
				_push_key(KEY_ESCAPE)
				phase = 9
			9:
				# M6 two-step (t_ee253a23): the second ESC press - intent already
				# released in phase 8 - SAVE-FLUSHES and scene-switches to the
				# main menu (WorldRoot.return_to_menu -> _do_menu_return on the
				# next WorldRoot tick, change_scene_to_file deferred one idle
				# frame). In THIS --script tree the old WorldRoot stays mounted
				# (it was never current_scene), which is exactly what lets the
				# report below keep reading wr/hud after the return.
				extra += 1
				var cs = get_tree().current_scene
				if cs == null or String(cs.name) != "Menu":
					if extra >= 12:
						host._fail("second ESC never landed on the menu (current_scene=%s pending=%s)" % [
							str(cs), str(wr.menu_return_pending)])
					return
				if wr.player.captured():
					host._fail("ESC-to-menu left capture intent armed")
					return
				var st9: Dictionary = wr.stream_stats()
				if int(st9["flushes"]) < 1 or int(st9["dirty"]) != 0:
					host._fail("ESC-to-menu did not flush (flushes=%d dirty=%d)" % [
						int(st9["flushes"]), int(st9["dirty"])])
					return
				esc_seen += 1
				esc_menu_landed = true
				phase = 10
			10:
				_report_and_finish()

	## tick-0 sanity: the input plumbing the gate depends on must be live.
	## Capture is asserted as the player's INTENT flag (captured()): the
	## headless dummy display server never accepts MOUSE_MODE_CAPTURED, so
	## the game logic keys off intent and merely best-effort syncs the
	## engine mode (verified true together on a real window).
	func _boot_checks() -> void:
		if not wr.player.captured():
			host._fail("shipped player._ready did not arm capture intent")
			return
		for a in ["move_forward", "move_back", "move_left", "move_right", "jump"]:
			if not InputMap.has_action(a):
				host._fail("input map missing action: " + a)
				return
		if wr.hud == null:
			host._fail("show_hud did not spawn the HUD")
			return

	func is_src_ok() -> bool:
		return true  # region-source checks happen at dig time (phase 3)

	func _push_motion(rel: Vector2) -> void:
		var ev := InputEventMouseMotion.new()
		ev.relative = rel
		ev.global_position = Vector2(640, 360)
		get_tree().root.push_input(ev)

	func _push_mouse_button(btn: int) -> void:
		var ev := InputEventMouseButton.new()
		ev.button_index = btn
		ev.pressed = true
		ev.global_position = Vector2(640, 360)
		get_tree().root.push_input(ev)

	func _push_key(k: int) -> void:
		var ev := InputEventKey.new()
		ev.keycode = k
		ev.pressed = true
		get_tree().root.push_input(ev)

	func _report_and_finish() -> void:
		# M6: the quit-save flush happened inside the ESC-to-menu return
		# (phase 9 asserted flushes>=1 AND dirty==0); the report READS the
		# counter instead of calling flush_dirty() a second time.
		var n := int(wr.stream_stats()["flushes"])
		if n < 1:
			host._fail("no region writes recorded (flushes=0)")
			return
		var fp := wr.region_file_path(dig_cell.x >> 8, dig_cell.z >> 8)
		if not FileAccess.file_exists(fp):
			host._fail("flush claimed %d regions but file missing: %s" % [n, fp])
			return
		if not fp.contains("seed_%d" % SEED):
			host._fail("save path not seed-scoped: " + fp)
			return
		var st := wr.stream_stats()
		if st["dirty"] != 0:
			host._fail("regions still dirty after flush")
			return
		var hs: Dictionary = host.hud_state()
		if hs.is_empty():
			host._fail("hud_state() empty")
			return
		if float(hs["fps"]) <= 0.0:
			host._fail("hud fps %.3f never ticked" % hs["fps"])
			return
		var pp: Vector3 = wr.player.global_position
		if absf(float(hs["pos"][0]) - pp.x) > 0.05 or absf(float(hs["pos"][1]) - pp.y) > 0.05 \
				or absf(float(hs["pos"][2]) - pp.z) > 0.05:
			host._fail("hud pos %s desynced from player %s" % [str(hs["pos"]), str(pp)])
			return
		# M6: the gate ENDS on the menu, so capture intent is RELEASED here
		# (was ARMED when the report ran pre-M6 - this is the honest touch:
		# the ESC two-step replaces the old recapture leg, see re-pin note).
		if bool(hs["mouse_captured"]) or int(hs["regions_loaded"]) < 4 \
				or int(hs["cols"]) <= 0 or not bool(hs["crosshair"]):
			host._fail("hud snapshot fields wrong: " + str(hs))
			return
		print("INPUT_OK seed=%d yaw_delta=%+.6f pitch_delta=%+.6f cam_track=OK walk_dist=%.2f walk_dir_dot=%.4f dig=%s %s->AIR esc_release=%d esc_menu_return=%d capture_intent=%s engine_captured=%d (dummy headless server: 0 expected, real window: 1)" % [
			SEED, YAW_D, PITCH_D, walk_dist, walk_cos, str(dig_cell),
			Blocks.NAMES[dig_was], int(esc_seen >= 1), int(esc_menu_landed),
			("RELEASED(menu-return)" if not wr.player.captured() else "ARMED"),
			int(wr.player.captured_engine())])
		print("HUD_OK fps=%.1f frames=%d regions_loaded=%d anchor=%s seed=%d cols=%d dirty=%d worst_frame_ms=%.1f pos=(%.2f, %.2f, %.2f) crosshair=1 debug=1 debug_text_chars=%d mouse_captured=%d" % [
			hs["fps"], hs["frames"], hs["regions_loaded"], str(hs["region"]),
			hs["seed"], hs["cols"], hs["dirty"], hs["worst_frame_ms"],
			hs["pos"][0], hs["pos"][1], hs["pos"][2], str(hs["debug_text"]).length(),
			int(hs["mouse_captured"])])
		if host.is_run1:
			var f := FileAccess.open(MARKER, FileAccess.WRITE)
			f.store_line("dug %d %d %d" % [dig_cell.x, dig_cell.y, dig_cell.z])
			f.close()
			print("PLAY_FLUSH_OK seed=%d file=%s flushes=%d dirty_after=0 (marker written; run-2 process must reload from disk)" % [
				SEED, fp, st["flushes"]])
		else:
			print("PLAY_SAVE_OK seed=%d file=%s flushes=%d dirty_after=0 reload_proved_in_this_process=PLAY_RELOAD_OK" % [
				SEED, fp, st["flushes"]])
		host.quit(0)


## HUD snapshot with a fresh debug text refresh (helper keeps RunDriver short
## and the SceneTree script the canonical host for host._fail / quit).
func hud_state() -> Dictionary:
	return wr.hud.hud_state()
