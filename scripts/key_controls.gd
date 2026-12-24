extends VBoxContainer
## Fixed pages of at most five pairs keep every action above the fold.
signal category_changed

const GROUPS := {
	"Actions": ["inventory", "character", "craft", "map", "interact", "torch",
		"guard", "eat", "rotate", "creative"],
	"Magic": ["summon", "grimoire", "heal", "ward", "blade", "bow", "armor", "trap", "fire", "frost"],
	"Movement": ["move_forward", "move_back", "move_left", "move_right", "jump", "sprint",
		"dive", "pointer", "debug"],
	"Use & ride": ["call_horse"],
}
const GOLD := Color("ffcf76")
const LIGHT := Color("c3daea")
var buttons := {}
var hint := Label.new()
var _tabs := {}
var _pages := {}
var _summary := Label.new()
var _ride: Label
var _section := "Actions"
var _touch := false

func build(menu) -> void:
	_touch = menu._touch
	category_changed.connect(menu._listen.bind(""))
	size_flags_vertical = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 6)
	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 8)
	add_child(nav)
	var group := ButtonGroup.new()
	for section in GROUPS:
		var tab: Button = menu._mk_button(nav, section.get_slice(" ", 0) + "Tab", section)
		tab.custom_minimum_size.y = 50
		tab.toggle_mode = true
		tab.button_group = group
		tab.add_theme_stylebox_override("pressed", menu._sb_btn_accent)
		tab.add_theme_stylebox_override("hover_pressed", menu._sb_btn_accent)
		tab.pressed.connect(select.bind(section))
		_tabs[section] = tab
		var grid := GridContainer.new()
		grid.columns = 2
		grid.size_flags_vertical = SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", 14)
		grid.add_theme_constant_override("v_separation", 5)
		add_child(grid)
		_pages[section] = grid
		for id in GROUPS[section]:
			var button: Button = menu._mk_button(grid, "Bind_" + id, "")
			button.custom_minimum_size = Vector2(0, 50)
			button.size_flags_vertical = SIZE_EXPAND_FILL
			button.alignment = HORIZONTAL_ALIGNMENT_RIGHT
			button.clip_text = true
			button.add_theme_color_override("font_color", GOLD)
			button.add_theme_color_override("font_focus_color", GOLD)
			button.pressed.connect(menu._listen.bind(id))
			var caption := Label.new()
			caption.name = "Action_" + id
			caption.text = Bindings.ACTIONS[id][0]
			caption.add_theme_font_size_override("font_size", 22)
			caption.mouse_filter = MOUSE_FILTER_IGNORE
			button.add_child(caption)
			caption.set_anchors_and_offsets_preset(PRESET_CENTER_LEFT, PRESET_MODE_MINSIZE, 13)
			buttons[id] = button
	_build_guide(_pages["Use & ride"])
	_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary.add_theme_color_override("font_color", LIGHT)
	_summary.custom_minimum_size.y = 58
	_summary.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_summary)
	var footer := HBoxContainer.new()
	add_child(footer)
	hint.size_flags_horizontal = SIZE_EXPAND_FILL
	hint.add_theme_color_override("font_color", GOLD)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_child(hint)
	var reset: Button = menu._mk_button(footer, "ResetKeys", "Reset all keys")
	reset.size_flags_horizontal = SIZE_FILL
	reset.custom_minimum_size = Vector2(192, 50)
	reset.pressed.connect(menu._reset_keys)
	select("Actions")

func _build_guide(grid: GridContainer) -> void:
	grid.columns = 1
	for line in ["RMB  /  LT  /  Use     Aim at your target with the item selected.",
			"Lasso, saddle or feed a horse. Aim at a post to tie or untie.",
			"Tame a wolf with a bone. Aim at your wolf to fit wolf armor.",
			"", "Left click   Mine / attack / move stack     Right click   Place / split stack",
			"1–9 or wheel   Hotbar      Arrows   Move      Home / End / PgUp / PgDn   Look"]:
		var label := Label.new()
		label.text = line
		label.size_flags_vertical = SIZE_EXPAND_FILL
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if line.is_empty(): _ride = label
		if line.is_empty() or line.begins_with("RMB"):
			label.add_theme_color_override("font_color", GOLD)
		grid.add_child(label)

func select(section: String) -> void:
	_section = section
	_tabs[section].button_pressed = true
	for group in _pages: _pages[group].visible = group == section
	# Clear pending input through the menu, including on category changes.
	category_changed.emit()

func refresh(pending: String) -> void:
	for id in buttons:
		var b: Button = buttons[id]
		b.text = "Press key" if id == pending else OS.get_keycode_string(Bindings.key(id))
		b.add_theme_font_size_override("font_size", 23 if b.text.length() < 10 else 16)
		b.tooltip_text = Bindings.ACTIONS[id][0] + ": " + b.text
	_ride.text = "%s  /  X  /  Interact     Ride, talk, trade, open chests or wolf pack." % buttons.interact.text
	match _section:
		"Actions":
			_summary.text = "Magic     %s   Conjure spirit       %s   Grimoire\nUse & ride     %s   Call Horse       Tack, feeding and wolf armor" % [buttons.summon.text, buttons.grimoire.text, buttons.call_horse.text]
		"Magic":
			_summary.text = "D-pad Down     Tap to conjure a spirit. Hold to open the Grimoire.\nTouch     Tap Magic to open the Grimoire."
		"Movement":
			_summary.text = "Arrows   Move      Home / End   Turn      PgUp / PgDn   Look up / down\nEsc   Close panel / pause / resume      X   Dig probe"
		"Use & ride":
			_summary.text = "RMB = right mouse button     LT = left trigger     X = gamepad button\n%s → Companions     Follow, Stay or Guard. No bone needed." % buttons.character.text
	if _section == "Use & ride" and pending.is_empty():
		hint.text = "Whistle: View+Y or touch Whistle. Ride key: Actions → Interact / ride."
	elif not pending.is_empty():
		hint.text = "Press a key or tap the row again to cancel." if _touch else "Press a key for %s. Esc cancels." % Bindings.ACTIONS[pending][0]
	else:
		hint.text = "Tap a row, then press a key on your external keyboard." if _touch else "Choose a row, then press a key. Keys save automatically."
