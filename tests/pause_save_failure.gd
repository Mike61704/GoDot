extends "res://tests/pause_settings.gd"
## Run with empty disposable APPDATA. Block only the player's temporary file.

func run() -> void:
	if FileAccess.file_exists(SettingsStore.DEFAULT_PATH) or FileAccess.file_exists(PlayerInventory.PLAYER_SAVE_PATH) \
			or not SettingsStore.list_world_saves().is_empty():
		push_error("Requires empty disposable user data")
		quit(1)
		return
	root.size = Vector2i(1280,720)
	w.streaming = true
	w.show_hud = true
	w.load_radius = 0
	w.mesh_radius_blocks = 48
	w.world_seed = 1337
	w.save_root = "user://pause_failure_%d" % Time.get_ticks_usec()
	root.add_child(w)
	current_scene = w
	# The first physics tick assigns the seed-specific inventory path.
	w.pause_game()
	await settle()
	await press("SaveTitleButton")
	if not paused or current_scene != w or FileAccess.file_exists(PlayerInventory.PLAYER_SAVE_PATH):
		check(false, "Save & Return wrote before inventory loaded")
		quit(1)
		return
	await press("ResumeButton")
	while w.player_held_by_stream or not w._inv_loaded: await physics_frame
	await settle(12)
	var bag := w._inventory
	var path := w._seed_save_dir().path_join("player_save.json")
	var blocker := path + ".tmp"
	var reload := PlayerInventory.new()
	root.add_child(reload)
	check(bag.add(Blocks.Id.DIRT, 2) == 2, "seed inventory")
	w._inventory_save_if_dirty()
	var prior := FileAccess.get_file_as_bytes(path)
	check(not prior.is_empty() and not bag._dirty, "baseline autosave")
	check(DirAccess.make_dir_absolute(blocker) == OK, "block autosave")
	check(bag.add(Blocks.Id.DIRT, 3) == 3, "change inventory")
	w._inventory_save_if_dirty()
	check(bag._dirty, "failed autosave lost the dirty flag")
	check(FileAccess.get_file_as_bytes(path) == prior, "failed autosave replaced prior checkpoint")
	check(DirAccess.remove_absolute(blocker) == OK, "unblock autosave")
	w._inventory_save_if_dirty()
	check(not bag._dirty and reload.load_from_disk(path) and reload.save_data().slots == bag.save_data().slots,
		"autosave did not retry without a new edit")

	key(KEY_ESCAPE)
	await settle()
	prior = FileAccess.get_file_as_bytes(path)
	check(DirAccess.make_dir_absolute(blocker) == OK, "block manual save")
	check(bag.add(Blocks.Id.STONE, 4) == 4, "change inventory before return")
	var expected: Array = bag.save_data().slots
	var clock: float = w._living.clock
	await press("SaveTitleButton")
	await settle(12)
	check(FileAccess.get_file_as_bytes(path) == prior, "failed return replaced prior checkpoint")
	check(DirAccess.remove_absolute(blocker) == OK, "unblock manual save")
	if not paused or not is_instance_valid(w) or current_scene != w:
		check(false, "Save & Return left the paused world on write failure")
		quit(1)
		return
	check(not w.menu_return_pending and not w.player.captured() and w._living.clock == clock, "failure resumed play")
	check(bag._dirty and bag.save_data().slots == expected, "failed return discarded unsaved inventory")
	var hint := w.get_node("PauseLayer/PauseMenu").main_box.get_node("Hint") as Label
	check(hint.is_visible_in_tree() and "save" in hint.text.to_lower() and "retry" in hint.text.to_lower(),
		"missing save failure and retry guidance")
	var retry := w.find_child("SaveTitleButton", true, false) as Button
	retry.pressed.connect(func(): check(not w.can_process(), "world resumed between save and scene switch"))
	await press("SaveTitleButton")
	await settle(12)
	check(not paused and current_scene is GameMenu, "retry did not reach title")
	check(reload.load_from_disk(path) and reload.save_data().slots == expected, "retry lost inventory on reload")
	await create_timer(.4).timeout
	if not failures: print("PAUSE_SAVE_FAILURE_OK touch=", touch)
	quit(int(failures > 0))
