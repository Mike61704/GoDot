extends "res://tests/pad_menu.gd"
## Exercise the shared title and pause page with disposable APPDATA only.
const DIFFICULTY := "gameplay/difficulty"
const LEVELS := ["Peaceful", "Easy", "Medium", "Hard", "Legendary"]
var touch := SettingsStore.touch_enabled()

func run() -> void:
	if FileAccess.file_exists(SettingsStore.DEFAULT_PATH) or not SettingsStore.list_world_saves().is_empty():
		push_error("Requires empty disposable user data")
		quit(1)
		return
	check(SettingsStore.current().get(DIFFICULTY) == 2, "Default difficulty must be Medium")
	check(not SettingsStore.file_loaded(), "No settings file on first launch")
	for invalid in [-1, 5, 1.5, "0", false]:
		var path := "user://bad_difficulty.cfg"
		check(SettingsStore.save_cfg({DIFFICULTY: invalid, "audio/mute": true}, path) == OK, "Write malformed fixture")
		var saved := SettingsStore.load_cfg(path)
		check(saved.get(DIFFICULTY) is int and saved.get(DIFFICULTY) == 2 and saved.get("audio/mute") == true, "Invalid difficulty must reset alone: " + str(invalid))
	if not failures: print("DIFFICULTY_DEFAULT_OK")
	var menu: GameMenu = preload("res://scenes/menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	await settle(6)
	await press("SettingsButton")
	if not menu.find_child("GameplayTab", true, false):
		check(false, "Settings needs a Gameplay tab")
		quit(1)
		return
	await press("GameplayTab")
	for viewport_size in [Vector2i(577,360), Vector2i(1280,720), Vector2i(1920,1080)]:
		root.size = viewport_size
		await settle(5)
		for id in ["GameplayTab", "HudTab", "SettingsBackButton", "DifficultyHelp"]:
			visible_control(id)
		for level in LEVELS:
			var choice := visible_control("Difficulty" + level) as Button
			check(choice.button_pressed == (level == "Medium"), "Initial selection " + level)
		await capture("difficulty")
	for value in [1, 2, 3, 4, 0]:
		await press("Difficulty" + LEVELS[value])
		check(SettingsStore.load_cfg().get(DIFFICULTY) == value, "Persist " + LEVELS[value])
	await press("SettingsBackButton")
	menu.queue_free()
	await settle()
	var world := WorldRoot.new()
	world.streaming = true
	world.show_hud = true
	world.load_radius = 0
	world.mesh_radius_blocks = 48
	world.world_seed = 1337
	world.save_root = "user://difficulty_world"
	root.add_child(world)
	current_scene = world
	while world.player_held_by_stream or not world._inv_loaded: await physics_frame
	await settle(18)
	Input.joy_connection_changed.emit(DEVICE, true)
	tap(JOY_BUTTON_START)
	await settle()
	check(paused, "Controller pause")
	await press("SettingsButton")
	await press("GameplayTab")
	check((visible_control("DifficultyPeaceful") as Button).button_pressed, "Title choice in pause")
	await press("DifficultyHard")
	check(paused and SettingsStore.current().get(DIFFICULTY) == 3, "Change while paused")
	await aim(visible_control("DifficultyLegendary"))
	tap(JOY_BUTTON_A)
	await settle()
	check(SettingsStore.load_cfg().get(DIFFICULTY) == 4, "Controller choice saved")
	tap(JOY_BUTTON_B)
	await settle()
	await press("ResumeButton")
	check(not paused and current_scene == world and SettingsStore.current().get(DIFFICULTY) == 4, "Resume with choice")
	await settle(12)
	if not failures: print("DIFFICULTY_SETTINGS_OK touch=", touch)
	quit(int(failures > 0))

func visible_control(id: String) -> Control:
	var control := current_scene.find_child(id, true, false) as Control
	check(control != null and control.is_visible_in_tree() and root.get_visible_rect().grow(1).encloses(control.get_global_rect()), "Unreachable: " + id)
	return control

func press(id: String) -> void:
	var control := visible_control(id)
	var point := control.get_global_transform_with_canvas() * (control.size * .5)
	for down in [true, false]:
		if touch:
			var finger := InputEventScreenTouch.new()
			finger.position = root.get_final_transform() * point
			finger.pressed = down
			Input.parse_input_event(finger)
			Input.flush_buffered_events()
		else:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.position = point
			event.pressed = down
			root.push_input(event, true)
		await process_frame
	await settle()
