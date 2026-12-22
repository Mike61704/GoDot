extends SceneTree
## Run with a display for user:// PNGs. Headless also checks all detail layouts.

var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures <= 12: printerr(message)

func _run() -> void:
	var inv := PlayerInventory.new()
	root.add_child(inv)
	inv.ensure_ready()
	SettingsStore.current()["keys/interact"] = KEY_J
	for touch in [false, true]:
		var hud := GameHUD.new()
		root.add_child(hud)
		var panel := CraftPanel.new()
		panel._touch = touch
		hud._craft = panel
		hud.add_child(panel)
		hud.attach_inventory(inv)
		hud._toggle_craft()
		await process_frame
		var note := panel._panel.get_node_or_null("RecipeBenefit") as Label
		if note == null or not note.is_visible_in_tree() or note.text.is_empty():
			printerr("No visible benefit on initial recipe")
			quit(1)
			return
		_check_catalog(panel, note)
		for size in [Vector2i(577,360), Vector2i(1280,720), Vector2i(1920,1080)]:
			root.size = size
			await process_frame
			await process_frame
			await _select_and_check(panel, note, 110 if touch else 105)
			if DisplayServer.get_name() != "headless":
				await RenderingServer.frame_post_draw
				var path := "user://benefit_%s_%d.png" % ["touch" if touch else "desktop", size.x]
				var shot := root.get_texture().get_image()
				_check(shot.get_size() == size and shot.save_png(path) == OK, "Capture failed: " + path)
				print(ProjectSettings.globalize_path(path))
			await _select_and_check(panel, note, 15)
			await _select_and_check(panel, note, 581)
		panel._filter.text = "zzzz_no_recipe"
		panel._apply_filter(panel._filter.text)
		_check(not note.is_visible_in_tree(), "Stale benefit on empty search")
		hud.free()
	if failures == 0: print("CRAFT_BENEFITS_OK")
	quit(1 if failures else 0)

func _select_and_check(panel: CraftPanel, note: Label, id: int) -> void:
	var idx := panel._cards.find_custom(func(c): return int(c.r.output.id) == id)
	panel._filter.text = panel._cards[idx].name.text
	panel._apply_filter(panel._filter.text)
	panel._scroll.scroll_vertical = 0
	await process_frame
	await process_frame
	var point: Vector2 = panel._cards[idx].row.get_global_rect().get_center()
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = point
		click.pressed = down
		root.push_input(click, true)
	await process_frame
	await process_frame
	_check(panel._sel == idx and note.is_visible_in_tree(), "Selection failed for %d" % id)
	var parts := [note, panel._guide, panel._detail_props, panel._panel.get_node("MaterialsCaption"),
		panel._craft_btn, panel._hint, panel._detail_note_lbl, panel._sel_name, panel._detail_slot]
	parts.append_array(panel._detail_mats.get_children())
	for i in parts.size():
		var a: Control = parts[i]
		if not a.is_visible_in_tree(): continue
		_check(root.get_visible_rect().encloses(a.get_global_rect()), "Off-screen: " + a.name)
		for j in i:
			var b: Control = parts[j]
			if b.is_visible_in_tree():
				_check(not a.get_global_rect().grow(-0.1).intersects(b.get_global_rect()),
					"Overlap %s %s for %d: %s / %s" % [a.name,b.name,id,a.get_rect(),b.get_rect()])

func _check_catalog(panel: CraftPanel, note: Label) -> void:
	const Stats = preload("res://scripts/weapon_stats.gd")
	for i in panel._cards.size():
		panel._sel = i
		panel._render_detail()
		var r: Dictionary = panel._cards[i].r
		var id := int(r.output.id)
		var text := note.text
		if id in [312,624,640,641,642,644]:
			var verb := "Use" if panel._touch else "Right-click"
			_check(text.begins_with(verb), "Wrong held control for %d: %s" % [id, text])
		if id in [516,625,626,627,640,643,940,1152]:
			var action := "Interact" if panel._touch else "J"
			_check(("press " + action.to_lower() + " ") in text.to_lower(), "Wrong control for %d: %s" % [id, text])
		_check(r.has("source") or (note.is_visible_in_tree() and not text.strip_edges().is_empty() and text != panel._sel_name.text),
			"Missing benefit for %d" % id)
		_check(text.is_empty() or note.get_line_count() == note.get_visible_line_count(), "Clipped: " + text)
		_check(panel._guide.get_line_count() == panel._guide.get_visible_line_count(), "Clipped: " + panel._guide.text)
		_check(not r.has("source") or (panel._guide.is_visible_in_tree() and panel._guide.text == r.source), "Lost source for %d" % id)
		_check(r.inputs.size() == panel._detail_rows.size(), "Lost materials for %d" % id)
		if id >= 101 and id <= 115:
			var block := Blocks.Id.STONE if id <= 105 else (Blocks.Id.LOG if id <= 110 else Blocks.Id.DIRT)
			var seconds := Items.mining_seconds(block, id)
			_check("%.2f s" % seconds in text and "%.1fx on %s" % [Items.mining_seconds(block, 0) / seconds, Blocks.NAMES[block]] in text,
				"Wrong mining benefit: " + text)
			var wooden := 101 if id <= 105 else (106 if id <= 110 else 111)
			if id != wooden:
				_check("%.2f s with wood" % Items.mining_seconds(block, wooden) in text, "Missing comparison: " + text)
		if (id >= 106 and id <= 110) or (id >= 200 and id <= 204):
			_check("%d base damage" % Stats.base_damage(id) in text, "Wrong melee benefit: " + text)
