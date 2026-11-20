extends SceneTree
## Menu GUI -> internal-drive walking -> captured mouse -> production edit.
var wr: WorldRoot
var stage := "baseline"
var failures := 0
var mined: Array[Vector3i] = []
var late := true

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
			stage = arg.trim_prefix("--stage=")
		if arg == "--late":
			late = true
		if arg == "--early":
			late = false
	print("BUILD_STAMP mike_repro stage=%s revision=%s" % [stage, OS.get_environment("MIKE_BUILD_SHA")])
	call_deferred("_run")

func frames(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame

func button(pos: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	# ENGINE-PROVEN (mike_repro fix v2, 11-20 15:25): a button_index=NONE
	# release makes the Input singleton ERROR (mouse_button_to_mask) and
	# starves the menu click chain — "menu did not start world". The
	# pre-M9 form below ran this harness green for days: releases carry
	# the real button_index + button_mask = still-held set (0). The game's
	# release handler accepts both this and the OS mask-only form.
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = pos
	e.global_position = pos
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	Input.parse_input_event(e)

func click(pos: Vector2) -> void:
	button(pos, true)
	await frames(1)
	button(pos, false)
	await frames(2)

## M9-FIX v4: a human stops holding the instant the block pops; the fixed
## 90-frame hold tunneled into the NEXT block (correct game behavior, wrong
## probe: it broke 3 blocks per "single" break and starved later stages).
## Poll target cell -> AIR, release immediately, settle 4 frames.
func hold_until_broken(pos: Vector2, target: Vector3i) -> void:
	button(pos, true)
	var gone := false
	for i in 25:  # 25 x 6 frames = 150 frames = 2.5 s ceiling (> stone 1.2 s)
		for j in 6:
			await physics_frame
		if wr.get_block_world(target.x, target.y, target.z) == int(Blocks.Id.AIR):
			gone = true
			break
	button(pos, false)
	await frames(4)
	print("MIKE_HOLD target=%s gone=%s" % [str(target), str(gone)])

func gui_click(name_: String) -> void:
	var b := current_scene.find_child(name_, true, false) as Button
	await click(b.get_global_rect().get_center())

func key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)

func aim(yaw: float, pitch: float) -> void:
	var e := InputEventMouseMotion.new()
	e.relative = Vector2((wr.player.view_yaw - yaw) / wr.player.mouse_sensitivity,
		(wr.player.view_pitch - pitch) / wr.player.mouse_sensitivity)
	Input.parse_input_event(e)
	await frames(3)

func capture(label_: String, terrain_only := false) -> Image:
	# Additional terrain-only pairs prevent HUD/highlight motion false passes.
	# Production HUD and reach highlight remain enabled for input and native shots.
	if terrain_only:
		wr.hud.set_process(false)
		wr.hud.set_physics_process(false)
		wr.hud.hide()
		wr.hud._highlight.hide()
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := "res://artifacts/mike_%s_%s.png" % [stage, label_]
	img.save_png(path)
	print("CAPTURE_OK %s" % path)
	if terrain_only:
		wr.hud.show()
		wr.hud.set_process(true)
		wr.hud.set_physics_process(true)
	return img

func changed(a: Image, b: Image) -> int:
	var n := 0
	var origin := Vector2i(a.get_width() / 2 - 120, a.get_height() / 2 - 90)
	for y in range(origin.y, origin.y + 180):
		for x in range(origin.x, origin.x + 240):
			if a.get_pixel(x, y) != b.get_pixel(x, y):
				n += 1
	return n

func _run() -> void:
	DirAccess.make_dir_recursive_absolute("res://artifacts")
	change_scene_to_file("res://scenes/menu.tscn")
	await frames(12)
	await gui_click("SinglePlayerButton")
	await frames(6)
	var start := current_scene.find_child("StartButton", true, false) as Button
	start.pressed.connect(func(): WorldConfig.save_root = "res://cache/mike_" + stage)
	var pos := start.get_global_rect().get_center()
	button(pos, true)
	await frames(1)
	button(pos, false)
	await frames(6)
	wr = current_scene as WorldRoot
	if wr == null:
		print("MIKE_REPRO_FAIL menu did not start world")
		quit(1)
		return
	var ticks := 0
	while wr.player_held_by_stream or not wr.streaming_settled(48.0) or (late and not wr.boot_fill_done):
		await frames(1)
		ticks += 1
		if ticks > 18000:
			print("MIKE_REPRO_FAIL boot timeout")
			quit(1)
			return
	print("MIKE_BOOT held=%s fill=%s stats=%s" % [wr.player_held_by_stream, wr.boot_fill_done, wr.stream_stats()])
	print("MIKE_SAVE_ROOT %s" % wr._save_base)
	var ownership_errors := 0
	for wk in wr._cols:
		var expected := Vector2i(wk.x >> 4, wk.y >> 4)
		if wr._cols[wk].cell != expected:
			ownership_errors += 1
	print("MIKE_OWNERSHIP errors=%d" % ownership_errors)
	if ownership_errors > 0:
		failures += 1
	var edits: int = wr._edit_counter
	key(KEY_ESCAPE, true)
	await frames(1)
	key(KEY_ESCAPE, false)
	await click(Vector2(640, 400))
	print("MIKE_CAPTURE edits=%d captured=%s" % [wr._edit_counter - edits, wr.player.captured()])
	await aim(-PI / 2, 0.0)
	var start_pos := wr.player.global_position
	key(KEY_W, true)
	await frames(36)
	key(KEY_W, false)
	await frames(5)
	print("MIKE_WALK from=%s to=%s internal=%s" % [start_pos, wr.player.global_position, not wr.player.external_drive])
	if wr.player.global_position.distance_to(start_pos) < 1.0:
		print("MIKE_REPRO_FAIL walk stalled")
		quit(1)
		return
	await aim(-PI / 2, -0.55)
	for i in 5:
		var cam := root.get_camera_3d()
		var h := wr.raycast_voxel(cam.global_position, -cam.global_basis.z, wr.REACH)
		if h.is_empty():
			print("MIKE_REPRO_FAIL no target break=%d" % (i + 1))
			failures += 1
			break
		var b: Vector3i = h.block
		await capture("%d_native_before" % (i + 1))
		var before := await capture("%d_before" % (i + 1), true)
		var ec: int = wr._edit_counter
		await hold_until_broken(Vector2(640, 400), b)
		await frames(3)
		await capture("%d_native_after" % (i + 1))
		var after := await capture("%d_after" % (i + 1), true)
		var n := changed(before, after)
		var ok: bool = n > 0 and wr.get_block_world(b.x, b.y, b.z) == Blocks.Id.AIR and wr._edit_counter == ec + 1
		print("MIKE_REPRO pixels_changed=%d break=%d stage=%s block=%s data=%d edit_delta=%d pass=%s" % [n, i + 1, stage, b, wr.get_block_world(b.x,b.y,b.z), wr._edit_counter - ec, ok])
		if not ok:
			failures += 1
		mined.append(b)
	key(KEY_S, true)
	await frames(18)
	key(KEY_S, false)
	await frames(1260)
	for b in mined:
		if wr.get_block_world(b.x,b.y,b.z) != Blocks.Id.AIR:
			failures += 1
	await capture("after_flush")
	print("MIKE_REPRO_%s stage=%s breaks=%d failures=%d flushes=%d" % ["OK" if failures == 0 else "FAIL", stage, mined.size(), failures, wr.stream_stats().flushes])
	wr._quit_seen = true
	quit(0 if failures == 0 else 1)
