extends SceneTree
## Boundary cases use a separate disposable save root, without loading terrain.
const Names := preload("res://scripts/save_names.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var base := "user://name_guard_%d" % Time.get_ticks_usec()
	WorldConfig.save_root = base
	var settings := SettingsStore.current().duplicate(true)
	var title := "../Wisp\\Fox:1"
	assert(Names.write(-1, " \t" + title + "\n", true))
	assert(Names.read(-1) == title)
	assert(not Names.write(-1, "Collision", true) and Names.read(-1) == title)
	assert(Names.write(5, "   ", true) and not DirAccess.dir_exists_absolute(base.path_join("seed_5")))
	assert(not Names.write(5, "Removed", false))
	assert(Names.write(1337, "W".repeat(50), true))
	assert(Names.read(1337) == "W".repeat(Names.LIMIT))
	assert(Names.write(1337, "   ", false) and Names.read(1337).is_empty())
	assert(Names.write(-9223372036854775807, "W".repeat(Names.LIMIT), true))
	var menu := GameMenu.new()
	root.add_child(menu)
	menu.show_single()
	await process_frame
	var list := menu.saves_list
	var font := list.get_theme_font("font")
	var width := font.get_string_size(list.get_item_text(0), HORIZONTAL_ALIGNMENT_LEFT, -1, list.get_theme_font_size("font_size")).x
	assert(width <= list.size.x - 40, "The entire seed should fit even with a scrollbar")
	assert(menu.saves_list.get_item_text(2).begins_with("World"))
	assert(menu.saves_list.get_item_text(1).contains(title))
	for partial in ["-", "", "9999999999999999999"]:
		menu.seed_input.text = partial
		menu.seed_input.text_changed.emit(partial)
		assert(menu.delete_button.disabled and menu.rename_button.disabled and menu.start_button.disabled,
			"Partial seed must not select a different world")
	menu.seed_input.text = "-1"
	menu.seed_input.text_changed.emit("-1")
	menu.rename_button.pressed.emit()
	menu.name_input.text = "Do not save"
	var blocked := base.path_join("seed_-1").path_join(Names.FILE + ".tmp")
	DirAccess.make_dir_absolute(blocked)
	menu.find_child("SaveWorldName", true, false).pressed.emit()
	assert(menu.rename_actions.visible and menu.world_note.text.contains("Could not"))
	assert(Names.read(-1) == title)
	menu.find_child("CancelRename", true, false).pressed.emit()
	assert(menu.name_input.text == title and not menu.name_input.editable)
	assert(SettingsStore.current() == settings)
	print("SAVE_NAMES_GUARD_OK defaults, path text, collision, partial seed, failed rename, settings")
	quit()
