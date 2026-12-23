extends SceneTree
# Run with -- --touch and an empty disposable APPDATA.
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if FileAccess.file_exists(SettingsStore.DEFAULT_PATH) or not SettingsStore.list_world_saves().is_empty():
		push_error("Requires empty disposable user data")
		quit(1)
		return
	var defaults := SettingsStore.current()
	var expected := {"touch/size": 100, "touch/opacity": 65, "touch/sensitivity": 100,
			"touch/left_handed": false, "touch/invert_y": false, "touch/auto_jump": false,
			"graphics/render_percent": 0, "player/view_distance_blocks": 128.0}
	for key in expected:
		if defaults.get(key) != expected[key]:
			push_error("Missing default: " + key)
			quit(1)
			return
	var menu: GameMenu = preload("res://scenes/menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	await _settle()
	await _capture("home")
	await _tap("SinglePlayerButton")
	await _capture("worlds")
	await _tap("SPBackButton")
	await _tap("SettingsButton")
	await _capture("settings")
	for id in ["DriverChoice", "StrengthChoice", "FullscreenToggle", "SensSlider", "ControlsTab",
			"LightingToggle", "ShaftsToggle", "RaysToggle", "PresetPrettyButton"]:
		if menu.find_child(id, true, false) != null:
			_fail("Desktop control: " + id)
			return
	for id in ["Size80", "Size100", "Size120", "Opacity40", "Opacity65", "Opacity90",
			"Sensitivity50", "Sensitivity100", "Sensitivity150", "Sensitivity200",
			"LeftHandedOn", "LeftHandedOff", "LeftHandedOn", "InvertYOn", "InvertYOff", "InvertYOn", "AutoJumpOn", "AutoJumpOff", "AutoJumpOn"]:
		await _tap(id)
	await _tap("GraphicsTab")
	for id in ["Resolution60", "Resolution70", "Resolution100", "ResolutionAuto", "Resolution85"]:
		await _tap(id)
	await _capture("graphics")
	await _tap("SettingsBackButton")
	var saved := SettingsStore.load_cfg()
	var edits := {"touch/size": 120, "touch/opacity": 90, "touch/sensitivity": 200,
		"touch/left_handed": true, "touch/invert_y": true, "touch/auto_jump": true, "graphics/render_percent": 85}
	for key in edits:
		if saved.get(key) != edits[key]:
			_fail("Not saved: " + key)
			return
	await _tap("SettingsButton")
	for id in ["Size120", "Opacity90", "Sensitivity200", "LeftHandedOn", "InvertYOn", "AutoJumpOn"]:
		if not menu.find_child(id, true, false).button_pressed:
			_fail("Missing highlight: " + id)
			return
	await _capture("reopened")
	await _tap("SettingsBackButton")
	await _tap("SinglePlayerButton")
	await _tap("StartButton")
	if current_scene == null or current_scene.scene_file_path != GameMenu.WORLD_SCENE \
			or not current_scene.has_node("TouchControls"):
		_fail("World did not open")
		return
	if not current_scene.player.get("touch_auto_jump"):
		_fail("Auto jump not applied")
		return
	print("TOUCH_SETTINGS_OK ", root.size)
	quit()

func _fail(reason: String) -> void:
	push_error(reason)
	quit(1)

func _settle() -> void:
	for frame in 5:
		await process_frame

func _tap(id: String) -> void:
	var button := current_scene.find_child(id, true, false) as Button
	if button == null or not button.is_visible_in_tree() or not root.get_visible_rect().encloses(button.get_global_rect()):
		_fail("Unreachable: " + id)
		await process_frame
		return
	var point := root.get_final_transform() * button.get_global_rect().get_center()
	for down in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = point
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame
	await _settle()

func _capture(label: String) -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://%s.png" % label)
