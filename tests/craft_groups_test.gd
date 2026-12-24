extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func click(control: Control) -> void:
	var pos := control.get_global_transform_with_canvas() * (control.size * 0.5)
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	root.push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = pos
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)

func visible_ids(panel: CraftPanel) -> Array:
	var ids := []
	for card in panel._cards:
		if card.row.visible:
			ids.append(int(card.r.output.id))
	return ids

func run() -> void:
	var inv := PlayerInventory.new()
	root.add_child(inv)
	inv.ensure_ready()
	inv.add(Blocks.Id.LOG, 3)
	var hud := GameHUD.new()
	root.add_child(hud)
	hud.attach_inventory(inv)
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_C
		event.pressed = down
		root.push_input(event, true)
	var panel: CraftPanel = hud._craft
	for i in 4:
		await process_frame
	assert(panel.is_open())
	var shelter := panel._tabs.get_node_or_null('Tab_shelter')
	if not shelter:
		push_error('Missing Shelter shortcut')
		quit(1)
		return
	click(shelter)
	await process_frame
	assert(visible_ids(panel).slice(0, 7) == [Blocks.Id.PLANKS, 100, 505, 116, 500, 504, 508])
	assert(panel._tabs.get_global_rect().end.y < panel._detail_slot.get_global_rect().position.y)
	assert(panel._panel.get_global_rect().encloses(panel._tabs.get_global_rect()))
	assert('Oak Planks' in panel._sel_name.text)
	if OS.has_environment('CRAFT_VIEW'):
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(OS.get_environment('CRAFT_VIEW')) == OK)
	click(panel._craft_btn)
	assert(inv.count_of(Blocks.Id.PLANKS) == 4 and inv.count_of(Blocks.Id.LOG) == 2)
	assert(505 in visible_ids(panel) and 301 not in visible_ids(panel))
	var queries := {" OAK block ": Blocks.Id.PLANKS, "logs": Blocks.Id.PLANKS, "structures": Blocks.Id.PLANKS, "light": 116, "workbench": 504}
	for term in queries:
		panel._filter.text = term
		panel._filter.text_changed.emit(term)
		assert(panel._is_visible_sel(), term)
		assert(int(panel._cards[panel._sel].r.output.id) == queries[term])
	panel._filter.text = "zzz"
	panel._filter.text_changed.emit("zzz")
	assert(panel._craft_btn.disabled and panel._sel_name.text == "No recipes found")
	assert(not panel._detail_mats.visible)
	panel._filter.grab_focus()
	var examples := {"blocks": Blocks.Id.PLANKS, "stairs": 510, "roofing": 598, "doors": 500, "lighting": 524, "walls": 586, "furniture": 516, "decorations": 526, "workshop": 504, "outdoors": 1020}
	var groups := preload("res://scripts/craft_groups.gd")
	for id in range(1200, 1280):
		var expected := "stairs" if id % 10 < 5 else ("walls" if id % 10 < 8 else "roofing")
		assert(groups.section(id) == expected, str(id))
	var seen := []
	for tab in examples:
		click(panel._tabs.get_node("Tab_" + tab))
		await process_frame
		assert(panel._filter.text.is_empty() and not panel.is_typing())
		var ids := visible_ids(panel)
		assert(examples[tab] in ids, tab)
		assert(panel._detail_mats.visible and panel._is_visible_sel())
		for id in ids:
			assert(id not in seen, str(id))
			seen.append(id)
	click(panel._tabs.get_node("Tab_structures"))
	await process_frame
	assert(508 in visible_ids(panel))
	for id in visible_ids(panel):
		assert(id in seen, str(id))
	click(panel._tabs.get_node("Tab_building"))
	await process_frame
	for id in visible_ids(panel):
		assert(id in seen, str(id))
	click(panel._tabs.get_node("Tab_hand"))
	await process_frame
	assert(visible_ids(panel).size() == Recipes.hand_recipes().size())
	panel._filter.text = "footlocker"
	panel._apply_filter(panel._filter.text)
	assert(945 in visible_ids(panel))
	panel._filter.text = "respawn"
	panel._apply_filter(panel._filter.text)
	for id in [516,940,945,1152]: assert(id in visible_ids(panel), str(id))
	click(shelter)
	await process_frame
	if 525 not in visible_ids(panel) or 518 not in visible_ids(panel):
		push_error("Shelter is missing Beeswax Candles or Trestle Table")
		quit(1)
		return
	inv.add(Blocks.Id.PLANKS, 3)
	inv.add(Blocks.Id.COAL_ORE, 1)
	for term in ["candle", "regular table"]:
		panel._filter.text = term
		panel._filter.text_changed.emit(term)
		await process_frame
		var id := 525 if term == "candle" else 518
		assert(panel._is_visible_sel() and panel._cards[panel._sel].r.output.id == id)
		if id == 525: assert(518 in visible_ids(panel))
		if OS.has_environment("SHELTER_VIEW"):
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png(OS.get_environment("SHELTER_VIEW")+str(id)+".png")==OK)
		click(panel._craft_btn)
		assert(inv.count_of(id) == 1)
	assert(inv.count_of(Blocks.Id.PLANKS) == 0 and inv.count_of(Blocks.Id.COAL_ORE) == 0)
	print('CRAFT_GROUPS_OK')
	quit()
