extends SceneTree
## Run with an isolated APPDATA. Add -- --touch for phone controls.

const TITLE := "Frost / Håll"
const LEGACY := -47
var menu: GameMenu

func _initialize() -> void:
	_run.call_deferred()

func _click(control: Control) -> void:
	var point := control.get_global_transform_with_canvas() * (control.size * 0.5)
	for down in [true, false]:
		if SettingsStore.touch_enabled():
			var touch := InputEventScreenTouch.new()
			touch.position = root.get_final_transform() * point
			touch.pressed = down
			Input.parse_input_event(touch)
			Input.flush_buffered_events()
		else:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.position = point
			event.pressed = down
			root.push_input(event, true)
		await process_frame

func _key(code: Key, unicode := 0) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.unicode = unicode
		event.pressed = down
		root.push_input(event, true)

func _open() -> void:
	menu = current_scene as GameMenu
	await process_frame
	await _click(menu.find_child("SinglePlayerButton", true, false))
	await process_frame
	assert(menu.single_panel.is_visible_in_tree())

func _capture(view: String) -> void:
	if DisplayServer.get_name() != "headless" and "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		var path := OS.get_user_data_dir().path_join(view + ".png")
		assert(root.get_texture().get_image().save_png(path) == OK)
		print("SAVE_NAMES_VIEW ", path)

func _run() -> void:
	WorldConfig.save_root = "user://names_test_%d" % Time.get_ticks_usec()
	print("SAVE_NAMES_ROOT ", ProjectSettings.globalize_path(WorldConfig.save_root))
	DirAccess.make_dir_recursive_absolute(WorldConfig.save_root.path_join("seed_%d" % LEGACY))
	change_scene_to_file("res://scenes/menu.tscn")
	await scene_changed
	await process_frame
	await _capture("title")
	await _open()
	await _capture("create")
	var field := menu.find_child("WorldNameInput", true, false) as LineEdit
	if field == null:
		print("SAVE_NAMES_FAIL no optional name field on Single Player")
		quit(1)
		return
	await _click(field)
	_key(KEY_F, 70)
	assert(field.text == "F")
	field.insert_text_at_caret(TITLE.substr(1))
	_key(KEY_TAB)
	assert(menu.seed_input.has_focus())
	var base := WorldConfig.save_root
	await _click(menu.find_child("StartButton", true, false))
	if not current_scene is WorldRoot:
		await scene_changed
	var world := current_scene as WorldRoot
	assert(world != null and world._cfg_seed == WorldConfig.DEFAULT_SEED and world._save_base == base)
	await physics_frame
	await physics_frame
	world.return_to_menu()
	await scene_changed
	await _open()
	assert(menu._save_seeds == [LEGACY, WorldConfig.DEFAULT_SEED])
	var row := menu.saves_list.get_item_text(1)
	assert(row.contains(TITLE) and row.contains("1337"))
	var player_path := base.path_join("seed_1337/player_save.json")
	assert(FileAccess.file_exists(player_path))
	var original := FileAccess.get_file_as_bytes(player_path)
	var rename := menu.find_child("RenameWorld", true, false) as Button
	if rename == null:
		print("SAVE_NAMES_FAIL no Rename action for existing worlds")
		quit(1)
		return
	field = menu.find_child("WorldNameInput", true, false)
	var list := menu.saves_list
	list.grab_focus()
	_key(KEY_UP)
	_key(KEY_ENTER)
	assert(menu.seed_input.text == str(LEGACY) and not rename.disabled)
	await _click(rename)
	assert(field.has_focus() and field.editable and not menu.seed_input.editable)
	field.text = TITLE
	_key(KEY_ENTER)
	await process_frame
	assert(list.get_item_text(0).contains(TITLE) and list.get_item_text(0).contains("-47"))
	assert(list.get_item_text(1) == row)
	await _capture("duplicate")
	list.grab_focus()
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	await _click(rename)
	assert(field.text == TITLE)
	_key(KEY_C, 99)
	assert(field.text == "c")
	_key(KEY_ESCAPE)
	assert(menu.single_panel.is_visible_in_tree() and field.text == TITLE)
	await _click(rename)
	field.text = "  Emberfall  "
	await _capture("rename")
	await _click(menu.find_child("SaveWorldName", true, false))
	assert(list.get_item_text(1).contains("Emberfall"))
	assert(FileAccess.get_file_as_bytes(player_path) == original)
	change_scene_to_file("res://scenes/menu.tscn")
	await scene_changed
	await _open()
	assert(menu.saves_list.get_item_text(0).contains(TITLE))
	assert(menu.saves_list.get_item_text(1).contains("Emberfall"))
	await _capture("saved")
	field = menu.find_child("WorldNameInput", true, false)
	assert(not field.editable and field.text == "Emberfall")
	await _click(menu.find_child("NewSeed", true, false))
	assert(field.editable and field.text.is_empty() and menu.delete_button.disabled)
	field.text = "Another realm"
	menu.seed_input.text = "1337"
	menu.seed_input.text_changed.emit("1337")
	assert(not field.editable and field.text == "Emberfall")
	menu.seed_input.text = "13370"
	menu.seed_input.text_changed.emit("13370")
	assert(field.editable and field.text == "Another realm")
	menu.seed_input.text = "1337"
	menu.seed_input.text_changed.emit("1337")
	await _click(menu.find_child("StartButton", true, false))
	assert(current_scene is WorldRoot and current_scene._cfg_seed == 1337)
	assert(current_scene._inventory.save_path_override == player_path)
	current_scene.return_to_menu()
	await scene_changed
	print("SAVE_NAMES_OK created=1337 legacy=-47 duplicate=retained cancel=ok renamed=Emberfall reloaded=1337")
	quit()
