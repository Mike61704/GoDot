extends SceneTree
## Empty disposable APPDATA only; add -- --touch to exercise Android's menu.
const MAGIC := {"summon":"Conjure spirit", "grimoire":"Grimoire", "heal":"Healing Light",
	"ward":"Sanctuary", "blade":"Bound Blade", "bow":"Bound Bow", "armor":"Bound Armor",
	"trap":"Rune Trap", "fire":"Flame Fan", "frost":"Frost Nova"}
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		failed = true
		push_error(why)

func unique_keys() -> void:
	for id in Bindings.ACTIONS:
		check(Bindings.conflict(id, Bindings.key(id)).is_empty(), "Reserved or duplicate: " + id)

func legacy_remaps() -> void:
	# A 5.13 profile can own all new shortcuts, even after using Reset Keys.
	# Preserve the overrides, not a stale copy of a displaced default.
	var old := {"inventory": KEY_P, "summon": KEY_H, "move_forward": KEY_J,
		"torch": KEY_L, "craft": KEY_O, "character": KEY_U, "map": KEY_N,
		"guard": KEY_Z, "interact": KEY_Y, "eat": KEY_V}
	var file := ConfigFile.new()
	for id in Bindings.ACTIONS:
		if id not in MAGIC or id == "summon":
			file.set_value("keys", id, old.get(id, Bindings.key(id)))
	file.set_value("keys", "jump", KEY_B) # stale rotate = B must yield
	file.set_value("audio", "mute", true)
	check(file.save(SettingsStore.DEFAULT_PATH) == OK, "legacy fixture")
	SettingsStore._loaded = false
	for id in old:
		check(Bindings.key(id) == old[id], "lost legacy override: " + id)
	check(Bindings.key("jump") == KEY_B, "explicit override beats saved default")
	unique_keys()
	var migrated := Bindings.key("grimoire")
	check(Bindings.save({"heal":KEY_F6}), "save migrated layout")
	SettingsStore._loaded = false
	check(Bindings.key("grimoire") == migrated and Bindings.key("heal") == KEY_F6, "stable reload")
	check(SettingsStore.current()["audio/mute"], "preserve unrelated settings")
	unique_keys()
	check(not Bindings.save({"summon":KEY_P}), "refuse occupied binding")
	check(not Bindings.save({"heal":KEY_2}), "refuse reserved binding")
	check(SettingsStore.save_cfg({"keys/summon":KEY_P, "keys/ward":"bad", "keys/rotate":KEY_1}) == OK, "sparse save")
	check(Bindings.key("summon") == KEY_P and Bindings.key("grimoire") != KEY_P, "partial settings cache collision")
	unique_keys()
	for id in ["grimoire", "heal", "call_horse"]:
		var sprint: int = Bindings.ACTIONS[id][1]
		var cfg := {"keys/sprint": sprint}
		# Also repair a layout saved after the old migration assigned Shift.
		for stale in [false, true]:
			if stale: cfg["keys/" + id] = KEY_SHIFT
			check(SettingsStore.save_cfg(cfg) == OK, "save Sprint remap")
			SettingsStore._loaded = false
			check(Bindings.key("sprint") == sprint, "lost Sprint remap")
			check(Bindings.key(id) != KEY_SHIFT, "pickup modifier assigned to " + id)
			unique_keys()
	for id in MAGIC:
		check(not Bindings.conflict(id, KEY_SHIFT).is_empty(), "Shift offered for " + id)
		check(not Bindings.save({id: KEY_SHIFT}), "Shift saved for " + id)
	check(SettingsStore.save_cfg({"keys/sprint":KEY_P, "keys/inventory":KEY_I}) == OK, "occupied fallback")
	check(Bindings.key("inventory") == KEY_I and Bindings.key("grimoire") == KEY_E, "prefer vacated default")
	unique_keys()

var menu: GameMenu

func settle(frames := 4) -> void:
	for i in frames: await process_frame

func tap(control: Control) -> void:
	check(control.is_visible_in_tree() and root.get_visible_rect().encloses(control.get_global_rect()),
		"Unreachable: " + control.name)
	var pt := root.get_final_transform() * control.get_global_rect().get_center()
	for down in [true, false]:
		var event: InputEvent
		if SettingsStore.touch_enabled():
			event = InputEventScreenTouch.new()
		else:
			event = InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
		event.position = pt
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await process_frame
	await settle(2)

func key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)

func capture(tag: String) -> void:
	var prefix := OS.get_environment("ARCANA_VIEW")
	if DisplayServer.get_name() == "headless" or prefix.is_empty(): return
	await RenderingServer.frame_post_draw
	var path := prefix + tag + "_%dx%d.png" % [root.size.x, root.size.y]
	check(root.get_texture().get_image().save_png(path) == OK, "Capture " + path)

func visible_text() -> String:
	var text := ""
	for label in menu.key_page.find_children("*", "Label", true, false):
		if label.is_visible_in_tree():
			text += label.text + "\n"
			check(menu.card.get_global_rect().grow(1).encloses(label.get_global_rect()), "Off card: " + label.text)
	return text

func gui() -> void:
	if DisplayServer.get_name() == "headless": root.size = Vector2i(577,360)
	menu = preload("res://scenes/menu.tscn").instantiate()
	menu.freeze_backdrop = true
	root.add_child(menu)
	current_scene = menu
	await settle()
	await tap(menu.find_child("SettingsButton", true, false))
	await capture("settings")
	check(root.gui_get_focus_owner() != null, "Settings needs keyboard focus")
	var keys := menu.find_child("KeyboardTab" if SettingsStore.touch_enabled() else "ControlsTab", true, false) as Button
	check(keys != null, "Missing key bindings on touch")
	if not keys: return
	await tap(keys)
	await capture("actions")
	check("Conjure spirit" in visible_text(), "No conjuring shortcut on landing page")
	check(menu.key_buttons.size() == Bindings.ACTIONS.size(), "Missing binding rows")
	await tap(menu.find_child("UseTab", true, false))
	await capture("ride")
	var guide := visible_text()
	for term in ["RMB", "Lasso", "tie", "feed", "wolf armor", "Companions", "Guard", "wolf pack", "F  /  X  /  Interact", "Ride"]:
		check(term in guide, "Missing guide: " + term)
	check("Call Horse" in guide and menu.key_buttons.call_horse.text == "I", "Missing Call Horse binding")
	await tap(menu.key_buttons.call_horse)
	key(KEY_SHIFT)
	check(menu.pending == "call_horse" and "Reserved" in menu.key_hint.text, "Pickup modifier conflict")
	key(KEY_F)
	check(menu.pending == "call_horse" and "Interact" in menu.key_hint.text, "Ride conflict")
	key(KEY_F6)
	SettingsStore._loaded = false
	check(Bindings.key("call_horse") == KEY_F6 and menu.key_buttons.call_horse.text == "F6", "Rebind Call Horse")
	await tap(menu.find_child("MovementTab", true, false))
	await capture("movement")
	await tap(menu.key_buttons.jump)
	var magic := menu.find_child("MagicTab", true, false) as Button
	check(magic and magic.is_visible_in_tree() and magic.text == "Magic", "No visible Magic category")
	if not magic: return
	await tap(magic)
	await capture("magic")
	check(menu.pending.is_empty(), "Changing pages must cancel a rebind")
	var help := visible_text()
	for term in ["D-pad Down", "Hold", "Tap Magic"]: check(term in help, "Missing: " + term)
	for id in MAGIC:
		var bind: Button = menu.key_buttons[id]
		check(bind.is_visible_in_tree() and menu.card.get_global_rect().encloses(bind.get_global_rect()), "Off card: " + id)
		check(bind.text == OS.get_keycode_string(Bindings.key(id)), "Wrong key: " + id)
		var label := menu.find_child("Action_" + id, true, false) as Label
		check(label and label.is_visible_in_tree() and label.text == MAGIC[id], "Missing caption: " + id)
	await tap(menu.key_buttons.summon)
	await tap(menu.key_buttons.summon)
	check(menu.pending == "", "Tap again to cancel without a keyboard")
	await tap(menu.key_buttons.summon)
	key(KEY_1)
	check(menu.pending == "summon" and "Reserved" in menu.key_hint.text, "hotbar conflict")
	key(KEY_E)
	check(menu.pending == "summon" and "Inventory" in menu.key_hint.text, "cross-page conflict")
	key(KEY_ESCAPE)
	check(menu.pending.is_empty() and Bindings.key("summon") == KEY_V, "cancel")
	var free := KEY_I
	for id in MAGIC:
		var previous := Bindings.key(id)
		await tap(menu.key_buttons[id])
		key(free)
		check(SettingsStore.load_cfg().get("keys/" + id) == free, "Not saved: " + id)
		free = previous
	for tab in ["MovementTab", "ActionsTab"]:
		await tap(menu.find_child(tab, true, false))
		for id in menu.key_buttons:
			if not menu.key_buttons[id].is_visible_in_tree(): continue
			var previous := Bindings.key(id)
			await tap(menu.key_buttons[id])
			key(free)
			check(SettingsStore.load_cfg().get("keys/" + id) == free, "Not saved: " + id)
			free = previous
	unique_keys()
	await tap(menu.key_buttons.interact)
	key(KEY_BACKSPACE)
	await tap(menu.find_child("UseTab", true, false))
	check("Backspace" in visible_text(), "Ride guide did not follow rebind")
	await tap(menu.find_child("SettingsBackButton", true, false))
	SettingsStore._loaded = false
	await tap(menu.find_child("SettingsButton", true, false))
	await tap(keys)
	await tap(magic)
	check(menu.key_buttons.summon.text == "I" and menu.key_buttons.grimoire.text == "V", "reopen")
	await tap(menu.find_child("ResetKeys", true, false))
	SettingsStore._loaded = false
	for id in Bindings.ACTIONS:
		check(Bindings.key(id) == Bindings.ACTIONS[id][1], "Not reset: " + id)
		check(SettingsStore.load_cfg().get("keys/" + id) == Bindings.ACTIONS[id][1], "Not persisted: " + id)
	await settle(12)
	menu.queue_free()
	await settle()

func run() -> void:
	if FileAccess.file_exists(SettingsStore.DEFAULT_PATH) or not SettingsStore.list_world_saves().is_empty():
		push_error("Use empty disposable APPDATA")
		quit(1)
		return
	for id in MAGIC:
		check(Bindings.ACTIONS.get(id, [""])[0] == MAGIC[id], "Magic missing or misnamed: " + id)
	check(Bindings.ACTIONS.get("call_horse", []) == ["Call Horse", KEY_I], "Missing Call Horse on I")
	if failed:
		quit(1)
		return
	check(Bindings.key("summon") == KEY_V and Bindings.key("grimoire") == KEY_P, "V and P defaults")
	unique_keys()
	await gui()
	if not failed: legacy_remaps()
	if not failed: print("ARCANA_BINDINGS_OK touch=", SettingsStore.touch_enabled(), " ", root.size)
	quit(int(failed))
