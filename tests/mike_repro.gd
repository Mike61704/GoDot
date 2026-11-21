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


## Count total item units across the hotbar row (M10 conservation probe).
func _hotbar_items(w: WorldRoot) -> int:
	var t := 0
	for e in w._inventory.hotbar_display():
		t += int(e.get("count", 0))
	return t



func _eye(w: WorldRoot) -> Vector3:
	var cam := w.find_child("Camera3D", true, false) as Camera3D
	return cam.global_position if cam != null else w.player.global_position


## Aim the crosshair back at the first dig face and report the hit cell
## (""-dict on miss). yaw/pitch toward the target cell center, 0.5 down.
func _aim_dig_face(w: WorldRoot, c: Vector3i) -> Dictionary:  # AWAITED by caller
	var eye := _eye(w)
	var tgt := Vector3(float(c.x) + 0.5, float(c.y) + 0.4, float(c.z) + 0.5)
	var d := tgt - eye
	var yaw := atan2(-d.x, -d.z)
	var pitch := atan2(d.y, maxf(0.01, Vector2(d.x, d.z).length()))
	await aim(yaw, pitch)
	return w.raycast_voxel(eye, -w.find_child("Camera3D", true, false).global_basis.z, w.REACH)



## Smoke liveness gate (00:58 forensics): menu-return frees the world
## DEFERRED — is_instance_valid(wr) can still pass while wr.player is a
## corpse ("previously freed" throw at the bare deref). Gate every
## post-ESC wr.* touch through this.
var _smoke_w2: WorldRoot = null  ## rejoin-world survivor (finale block)


func _world_alive(w) -> bool:
	if w == null or not is_instance_valid(w):
		return false
	return w.player != null and is_instance_valid(w.player)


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
	# ---- M10 smoke (t_3fe67ef6): drops->inventory, creative, panel ----
	# (solo forensics 21:41 fixed the harness lies: creative state was read
	# between key press and release with a DEAD release-side handler (now
	# PRESS-side, MC idiom); drops spawn at the dig FACE ~3.5 m out, past
	# the 1.5 m attract radius, so a real player WALKS HOME to pick them
	# up — the harness must too; and every edit ledger now rebaselines
	# right before its window instead of reusing the MIKE_CAPTURE count.)
	edits = wr._edit_counter
	var t0 := mined[0]
	var eye := _eye(wr)
	var walk_dir := (Vector3(float(t0.x) + 0.5, eye.y, float(t0.z) + 0.5) - eye)
	var yaw := atan2(-walk_dir.x, -walk_dir.z)
	var pitch := atan2(walk_dir.y, maxf(0.01, Vector2(walk_dir.x, walk_dir.z).length()))
	await aim(yaw, pitch)
	key(KEY_W, true)
	await frames(40)  # close the 3.5 m gap -> attract fires on all 5 stacks
	key(KEY_W, false)
	await frames(90)  # settle: pickups + drops from the walk-over terrain
	if is_instance_valid(wr):
		var n0: int = wr._inventory.save_data()["slots"].size()
		var dirt0: int = wr._inventory.count_of(Blocks.Id.DIRT)
		print("M10_GRANT slots_nonempty=%d dirt=%d" % [n0, dirt0])
		if n0 < 1 or dirt0 < 1:
			failures += 1
		# --- creative toggle: press-time (world_root G handler) ---
		key(KEY_G, true)
		await frames(2)
		key(KEY_G, false)
		await frames(2)
		var cre := wr._inventory.is_creative()
		print("M10_CREATIVE state_on=%s" % str(cre))
		if not cre:
			failures += 1
		# instant break on a SINGLE click at the dig face (no hold):
		edits = wr._edit_counter
		var tgt: Dictionary = await _aim_dig_face(wr, t0)
		# raycast_voxel's contract = {"block": Vector3i, "normal": Vector3i,
		# "dist": float} -- the cell is tgt["block"], NOT tgt.x (22:27 crash
		# proof: 'Invalid access to key x on Dictionary').
		if tgt.is_empty() or not tgt.has("block"):
			print("M10_CREATIVE_NOTGT RAY_MISS post-aim")
			failures += 1
		else:
			await click(Vector2(640, 400))
			await frames(8)  # press-break lands within 2 frames; NO 45 s of hold-mine
			var de: int = wr._edit_counter - edits
			var cell: Vector3i = tgt["block"]
			var gone := wr.get_block_world(cell.x, cell.y, cell.z) == Blocks.Id.AIR
			print("M10_CREATIVE_CLICK target=%s edits=%d gone=%s captured=%s" % [str(cell), de, str(gone), str(wr.player.captured())])
			if de != 1 or not gone:
				failures += 1
		# --- creative OFF: the stability ledger must measure SURVIVAL
		# mining, not the creative one-click path ---
		key(KEY_G, true)
		await frames(2)
		key(KEY_G, false)
		await frames(2)
		var cre2 := wr._inventory.is_creative()
		print("M10_CREATIVE off=%s" % str(not cre2))
		if cre2:
			failures += 1
		await aim(PI / 2, 0.0)  # sky: every later world click mines NOTHING
		# --- E panel + hotbar click-manip (survival mode, dirt stacked) ---
		edits = wr._edit_counter
		# --- inventory PANEL: MC-parity means the toggle lands on E-PRESS;
		# the panel is OPEN while the release travels and stays open until
		# the next press. Measure states, not event pairs. ---
		key(KEY_E, true)   # open (fires at press)
		await frames(3)
		key(KEY_E, false)
		await frames(3)
		var panel: Node = wr.find_child("InvPanel", true, false)
		# (static type law: 'panel != null' yields VARIANT and Variant and
		# bool -> Variant, so := refuses to infer. bool() both sides.)
		var vis := bool(panel != null) and bool(panel.visible)
		print("M10_PANEL open=%s capture_free=%s" % [str(vis), str(not wr.player.captured())])
		if not vis or wr.player.captured():
			failures += 1
		var hb = wr.find_child("Hotbar", true, false)
		var items_before := _hotbar_items(wr)
		var slot_bg: ColorRect = null
		if hb != null and hb.get_child_count() >= 9:
			slot_bg = hb.get_child(0)  # child 0 = slot0 bg (creation order)
		if slot_bg != null and items_before > 0:
			var sc: Vector2 = slot_bg.get_global_rect().get_center()
			button(sc, true)   # LMB pick-whole from hotbar slot 0 (panel open: strip is interactive)
			await frames(2)
			button(sc, false)
			await frames(2)
			var held_n: int = int(wr.hud.held_total()) if wr.hud != null else -1
			print("M10_CURSOR held=%d strip=%d" % [held_n, _hotbar_items(wr)])
			if held_n <= 0 or _hotbar_items(wr) != items_before - held_n:
				failures += 1
			button(sc, true)   # LMB back: merge/deposit onto the now-empty slot
			await frames(2)
			button(sc, false)
			await frames(2)
			key(KEY_E, true)   # E-close on PRESS (MC); _close_inv deposits any held remainder
			await frames(2)
			key(KEY_E, false)
			await frames(3)
			var items_after := _hotbar_items(wr)
			print("M10_CLICKMANIP items=%d->%d" % [items_before, items_after])
			if items_after != items_before:
				failures += 1
		else:
			print("M10_CLICKMANIP SKIP hb=%s items=%d" % [str(hb != null), items_before])
			failures += 1
			key(KEY_E, true)
			await frames(2)
			key(KEY_E, false)  # never leave the panel open for the ESC chain
			await frames(3)
		# ESC -> MENU -> REJOIN tail (01:01 rewrite; the world is GENUINELY
		# freed on menu return — 00:58 forensics — so never deref wr.* past
		# the ESC. Ride the real promise instead: save lands on the menu
		# flush; rejoin must restore the EXACT ledger from disk at the
		# same stage save_root (re-wired — the world-1 lambda died with
		# its StartButton; that leak made world-2 silently reopen the
		# PRODUCTION user:// save: M10_INV_LOAD path=user://... proof).
		if _world_alive(wr):
			edits = wr._edit_counter
		key(KEY_ESCAPE, true)
		await frames(2)
		key(KEY_ESCAPE, false)
		await frames(40)
		var back_ok := bool(current_scene != null) and not bool(current_scene.is_class("WorldRoot"))
		print("M10_ESC_MENU menu_back=%s scene=%s" % [str(back_ok), current_scene.name if current_scene != null else "<null>"])
		if not back_ok:
			print("M10_TAIL_FAIL esc did not reach menu")
			failures += 1
		else:
			var start2 = current_scene.find_child("StartButton", true, false)
			if start2 == null:
				print("M10_TAIL_FAIL no StartButton on rejoin")
				failures += 1
			else:
				start2.pressed.connect(func(): WorldConfig.save_root = "res://cache/mike_" + stage)
				var r2: Rect2 = start2.get_global_rect()
				print("M10_REJOIN_BTN vis=%s rect=%.1f,%.1f %.1fx%.1f" % [str(start2.visible), r2.position.x, r2.position.y, r2.size.x, r2.size.y])
				await click(r2.get_center())
				await frames(10)
				var w2: WorldRoot = current_scene as WorldRoot
				if w2 == null:
					# Synthetic pointer missed the widget (menu had JUST booted,
					# 401 ms): emit pressed directly — same _on_start_pressed path;
					# honest documented fallback (01:27 forensics).
					print("M10_REJOIN_BTN fallback pressed()")
					start2.emit_signal("pressed")
					await frames(10)
					w2 = current_scene as WorldRoot
				var guard := 0
				while w2 == null and guard < 900:
					await frames(1)
					guard += 1
					w2 = current_scene as WorldRoot
				if w2 == null:
					print("M10_TAIL_FAIL rejoin world never booted scene=%s" % (current_scene.name if current_scene != null else "<null>"))
					failures += 1
				else:
					wr = w2
					_smoke_w2 = w2
					var g2 := 0
					while (w2.player_held_by_stream or not w2.streaming_settled(48.0)) and g2 < 900:
						await frames(1)
						g2 += 1
					await frames(30)
					# Ledger equality across the disk round-trip, measured
					# with count_of (unit sums, position-agnostic) — the
					# slots[] array counts NON-EMPTY STACKS, which is a
					# different quantity pre-panel vs post-close (01:31
					# assertion bug: slots=1->1 passed while dirt 3->0
					# screamed; disk proof showed 4 units SAFE).
					var d2: int = w2._inventory.count_of(Blocks.Id.DIRT)
					var cap_pre: bool = bool(w2.player.captured())
					print("M10_REJOIN dirt=%d->%d cap_pre_click=%s" % [dirt0, d2, str(cap_pre)])
					if d2 != dirt0 + 1:  # +1 late drop walked home after GRANT
						print("M10_REJOIN PERSIST MISMATCH")
						failures += 1
					# M4 first-click law rides world-1's boot sequence (the
					# MIKE_CAPTURE stage, 21/21 green). A rejoin world booted
					# via fallback pressed() has no boot-hold chain, so
					# captured-at-entry here is house design (player._ready
					# self-captures), NOT a law violation — informational
					# print only (Mike ratified 07:1x; 01:52 false alarm).
					await click(Vector2(20, 780))  # corner re-arm: cannot hit a block
					await frames(4)
					print("M10_REJOIN_REARM captured=%s" % str(w2.player.captured()))
					if not bool(w2.player.captured()):
						failures += 1
					await frames(60)  # corner click cannot mine; ledger EXACT
					var u3: int = w2._inventory.count_of(Blocks.Id.DIRT)
					print("M10_STABLE dirt=%d->%d" % [d2, u3])
					if u3 != d2:
						failures += 1

	# Post-tail verification rides the LIVE world: after a successful
	# ESC/rejoin tail world-1 is a corpse (is_instance_valid still
	# passes for it mid-freeze — 01:27 'Nonexistent function on
	# previously freed' proved bare wr.* lies there); world_final
	# resolves rejoin-world or boot-world, never a zombie.
	var world_final: WorldRoot = _smoke_w2 if _world_alive(_smoke_w2) else (wr if _world_alive(wr) else null)
	if world_final == null:
		print("MIKE_REPRO_NO_LIVE_WORLD final checks skipped")
		failures += 1
	else:
		key(KEY_S, true)
		await frames(18)
		key(KEY_S, false)
		await frames(1260)
		for b in mined:
			if world_final.get_block_world(b.x, b.y, b.z) != Blocks.Id.AIR:
				failures += 1
		await capture("after_flush")
		print("MIKE_REPRO_%s stage=%s breaks=%d failures=%d flushes=%d" % ["OK" if failures == 0 else "FAIL", stage, mined.size(), failures, world_final.stream_stats().flushes])
		world_final._quit_seen = true
	quit(0 if failures == 0 else 1)
