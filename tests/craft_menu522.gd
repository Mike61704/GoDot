extends "res://tests/craft_groups_test.gd"
## Render with CRAFT_MENU_DIR set to an existing scratch directory for PNG proof.

func key(code: Key, character := 0) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.unicode = character if down else 0
		event.pressed = down
		root.push_input(event, true)

func run() -> void:
	var inv := PlayerInventory.new()
	root.add_child(inv)
	inv.ensure_ready()
	inv.add(Blocks.Id.LOG, 5)
	var hud := GameHUD.new()
	root.add_child(hud)
	hud.attach_inventory(inv)
	var panel: CraftPanel = hud._craft
	for size in [Vector2i(577, 360), Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = size
		for i in 4:
			await process_frame
		key(KEY_C)
		await process_frame
		assert(panel.is_open())
		assert(panel._tabs.get_child(0).text == "Shelter")
		var bounds := panel._panel.get_global_rect()
		assert(root.get_visible_rect().grow(1).encloses(bounds))
		var prior: Array[Rect2] = []
		for tab in panel._tabs.get_children():
			var rect: Rect2 = tab.get_global_rect()
			assert(bounds.encloses(rect), tab.text)
			for other in prior:
				assert(not other.intersects(rect), tab.text)
			prior.append(rect)
			click(tab)
			await process_frame
			assert(panel._station == tab.name.trim_prefix("Tab_"), tab.text)
			assert(panel._is_visible_sel(), tab.text)
		click(panel._tabs.get_node("Tab_blocks"))
		var guide := panel._panel.get_node_or_null("MaterialGuide") as Label
		if not guide or not guide.is_visible_in_tree():
			push_error("Missing mining and furnace guidance")
			quit(1)
			return
		for word in ["stone", "mine", "right-click", "furnace", "glass", "sand", "brick", "clay"]:
			assert(word in guide.text.to_lower(), word)
		assert(bounds.encloses(guide.get_global_rect()))
		assert(guide.get_visible_line_count() == guide.get_line_count())
		assert(guide.get_theme_font("font").get_string_size(guide.text, HORIZONTAL_ALIGNMENT_LEFT, -1, guide.get_theme_font_size("font_size")).x <= guide.size.x)
		click(panel._tabs.get_node("Tab_shelter"))
		for i in 3:
			await process_frame
		if OS.has_environment("CRAFT_MENU_DIR"):
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			assert(image.get_size() == size)
			var path := OS.get_environment("CRAFT_MENU_DIR").path_join("craft_%dx%d.png" % [size.x, size.y])
			assert(image.save_png(path) == OK)
			print("CAPTURE_OK ", path)
		click(panel._tabs.get_node("Tab_hand"))
		for i in 3:
			await process_frame
		var pick: Control = panel._cards[6].row
		assert(panel._scroll.get_global_rect().encloses(pick.get_global_rect()), "First tool clipped")
		click(pick)
		assert(int(panel._cards[panel._sel].r.output.id) == 102)
		click(panel._filter)
		for letter in "pick":
			key(OS.find_keycode_from_string(letter), letter.unicode_at(0))
		await process_frame
		assert(panel._filter.text == "pick" and panel.is_open())
		assert(102 in visible_ids(panel))
		click(panel._tabs.get_node("Tab_shelter"))
		key(KEY_C)
		assert(not panel.is_open())
		key(KEY_C)
		assert(panel.is_open())
		key(KEY_ESCAPE)
		assert(not panel.is_open())
		print("CRAFT_MENU_SIZE_OK ", size)
	print("CRAFT_MENU522_OK")
	quit()
