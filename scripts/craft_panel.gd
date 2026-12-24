class_name CraftPanel
extends Control
## Hand crafting shares its visual language and navigation with the pack.
const PanelScale = preload("res://scripts/panel_scale.gd")
const PanelTheme = preload("res://scripts/panel_style.gd")
const Groups = preload("res://scripts/craft_groups.gd")
const CoreNotes = preload("res://scripts/craft_notes_core.gd")
const BuildNotes = preload("res://scripts/craft_notes_build.gd")
const WeaponStats = preload("res://scripts/weapon_stats.gd")
const PANEL_SIZE := Vector2(1020, 594)
const GOLD := PanelTheme.GOLD
const BRASS := PanelTheme.GOLD
const BRASS_BRIGHT := PanelTheme.IVORY
const BRASS_DIM := PanelTheme.LINE
const ROW := Color('1b3039')
const ROW_DIM := Color('152731')
const SLOT_BG := Color('203842')
const VEIL_COLOR := PanelTheme.VEIL
const TEXT_DIM := PanelTheme.SOFT
const RED := Color("e08585")
const GREEN := Color("7fd18a")      # sufficient stock (QA: availability
                       # must be visible); the palette had no green at
                       # all before this — "Ready" rows were parchment.
const PANEL_BG := PanelTheme.BASE        # kept name: harness/tests reference it

const LIST_X := 30
const LIST_W := 420
const ROW_H := 44
const DET_X := 476
const DET_W := 514


var _hud = null               # GameHUD for icon_for; loose type avoids a preload cycle
var _inv: PlayerInventory = null
var _veil: ColorRect
var _panel: Panel
var _hint: Label
var _filter: LineEdit
var _only_toggle: CheckBox
var _only_craftable := false
var _filtering := false       # re-entrancy latch: _apply_filter <-> _refresh
var _list: VBoxContainer
var _scroll: ScrollContainer
var _tabs: Control
var _station := "all"
var _target := 0
var _probe_time := 0.0
var _cards: Array = []        # [{r, row, bg, sw, name, cnt, state, sel}] — index == row
var _sel := 0
var _detail_slot: Panel
var _sel_name: Label
var _detail_props: VBoxContainer
var _detail_mats: VBoxContainer
var _detail_rows: Array = []  # [{host, label, count, need, have}]
var _detail_sw_rect: TextureRect
var _detail_note_lbl: Label
var _guide: Label
var _benefit: Label
var _description: Label
var _batch_buttons: Array[Button] = []
var _batch_index := -1
var _batches := 1
var _craft_btn: Button
var _open := false
var journal_button: Button
var _touch := OS.has_feature("android") or "--touch" in OS.get_cmdline_user_args()
const TOUCH_ROW := 62


func attach(h, inv: PlayerInventory) -> void:
	if _panel != null:
		return               # single build; hud re-attach keeps state
	_hud = h
	_inv = inv
	Recipes.ensure_loaded()
	_build()
	_apply_filter("")
	_select(_first_visible())
	_set_open(false)


func is_open() -> bool:
	return _open


func open() -> void:
	_batches = 1
	# GDScript has no try/finally: if a runtime error ever unwound
	# _apply_filter mid-latch (Qwen-critic 12-19), reopening must not
	# inherit a dead latch.
	_filtering = false
	_apply_filter(_filter.text)
	if not _is_visible_sel():
		_select(_first_visible())
	_set_open(true)


func _process(delta: float) -> void:
	if not _open: return
	_probe_time -= delta
	if _probe_time > 0: return
	_probe_time = 0.2
	if Crafting.Workshop.target(_hud.world, _inv) != _target:
		_apply_filter(_filter.text)


func show_station(id: int) -> void:
	_only_toggle.button_pressed = false
	_switch_station("all")
	_filter.text = Items.item_name(id)
	_apply_filter(_filter.text)
	for i in _cards.size():
		if _cards[i].row.visible and _cards[i].r.get("requires") == id:
			_select(i)
			break


func close() -> void:
	# Returning to the world must never leave the filter holding
	# focus (Codex bug 1 family: keys typed into a box that the world
	# could not see it had).
	_filter.release_focus()
	_set_open(false)


## Codex QA 12-19 bug 1: the hud used to swallow every keystroke while
## this panel was open, so the filter could never receive text. The
## hud now asks us who owns the keys.
func is_typing() -> bool:
	return _filter != null and _filter.has_focus()


func release_typing() -> void:
	_filter.release_focus()


func fit() -> void:
	_veil.size = get_viewport().get_visible_rect().size
	PanelScale.fit(_panel, _veil.size)


func _set_open(v: bool) -> void:
	_open = v
	_veil.visible = v
	_panel.visible = v


func _caption(text: String, x: int, y: int, font_size: int, tint := Color.WHITE,
		width := 0) -> Label:
	var label := Label.new()
	label.text = text
	label.position = Vector2(x, y)
	if width > 0:
		label.size = Vector2(width, font_size + 8)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		label.clip_text = true
		label.custom_minimum_size = Vector2(width, font_size + 8)
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(label)
	return label


func _inventory() -> void:
	_hud._close_craft()
	_hud._toggle_inv()

func _build() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil = ColorRect.new()
	_veil.name = "CraftVeil"
	_veil.color = VEIL_COLOR
	_veil.z_index = 4
	_veil.mouse_filter = Control.MOUSE_FILTER_STOP   # swallows outside clicks
	_veil.hide()
	add_child(_veil)
	_panel = Panel.new()
	_panel.name = "CraftPanelBg"
	_panel.size = Vector2(1020,564) if _touch else PANEL_SIZE
	_panel.z_index = 5
	_panel.hide()
	_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	add_child(_panel)
	fit()
	PanelTheme.frame(_panel)
	PanelTheme.strip(_panel,463,196 if _touch else 150,1,310 if _touch else 374,PanelTheme.LINE)
	_caption("Crafting",28,13,31,PanelTheme.IVORY)
	if not _touch: _caption("%d RECIPES" % Recipes.menu_recipes().size(),225,23,16,GOLD)
	journal_button = PanelTheme.nav(_panel,"Journal",_hud._to_character.bind(true),450,119,"JournalButton")
	journal_button.focus_mode = Control.FOCUS_ALL
	PanelTheme.nav(_panel,PanelTheme.shortcut("inventory","Inventory"),_inventory,578,146,"InventoryButton")
	PanelTheme.nav(_panel,PanelTheme.shortcut("character","Character"),_hud._to_character,733,145,"CharacterButton")
	PanelTheme.nav(_panel,"Esc   Close",_hud._close_craft,887,106,"CloseButton")
	_hint = _caption("", 32, 539, 16, TEXT_DIM, 958)
	_caption("Mine plain Stone directly. Right-click to place it.     Furnace only: Sand → Glass   •   Clay → Brick",
		32, 561, 17, GOLD, 958).name = "MaterialGuide"

	_tabs = Control.new()
	_tabs.position = Vector2(LIST_X, 68)
	_tabs.size = Vector2(960, 72)
	_panel.add_child(_tabs)
	# Give longer category names their measured width, sharing spare room
	# between buttons. Keep direct children for shortcut navigation.
	var keys := Groups.TABS.keys()
	for start in [0, 7]:
		var buttons: Array[Button] = []
		var spare := _tabs.size.x
		for key in keys.slice(start, 7 if start == 0 else keys.size()):
			var tab := Button.new()
			tab.name = "Tab_" + key
			tab.text = Groups.TABS[key]
			if _touch: tab.custom_minimum_size.x = 66
			tab.focus_mode = Control.FOCUS_NONE
			tab.add_theme_font_size_override("font_size", 16 if start else 17)
			PanelTheme.skin(tab, key == _station)
			tab.pressed.connect(_switch_station.bind(key))
			_tabs.add_child(tab)
			buttons.append(tab)
			spare -= tab.get_combined_minimum_size().x
		var x := 0.0
		for tab in buttons:
			tab.position = Vector2(roundf(x), 0 if start == 0 else 38)
			x += tab.get_combined_minimum_size().x + (spare + 5) / buttons.size()
			tab.size = Vector2(roundf(x) - 5 - tab.position.x, 34)

	# Filter row: text needle + craftable-only gate (Codex QA ask).
	_filter = LineEdit.new()
	_filter.name = "CraftFilter"
	_filter.add_theme_stylebox_override("normal",PanelTheme.tile(ROW,PanelTheme.LINE))
	_filter.add_theme_color_override("font_color",PanelTheme.IVORY)
	_filter.placeholder_text = "Find oak block, light..."
	_filter.clear_button_enabled = true
	_filter.position = Vector2(LIST_X, 150)
	_filter.size = Vector2(306, 34)
	_filter.focus_mode = Control.FOCUS_ALL
	_filter.add_theme_font_size_override("font_size", 16)
	_filter.text_changed.connect(func(t: String) -> void: _apply_filter(t))
	_panel.add_child(_filter)
	_only_toggle = CheckBox.new()
	_only_toggle.name = "CraftOnlyToggle"
	_only_toggle.text = "Craftable"
	_only_toggle.position = Vector2(344, 150)
	_only_toggle.size = Vector2(106, 34)
	# FOCUS_NONE on purpose: a focused CheckBox would eat the craft
	# toggle key exactly like the LineEdit does, and its label would
	# need the same typing exemption. Click only.
	_only_toggle.focus_mode = Control.FOCUS_NONE
	_only_toggle.add_theme_font_size_override("font_size", 15)
	_only_toggle.add_theme_color_override("font_color", TEXT_DIM)
	_only_toggle.toggled.connect(func(on: bool) -> void:
		_only_craftable = on
		_apply_filter(_filter.text))
	_panel.add_child(_only_toggle)

	# Scrollable recipe list.
	_scroll = ScrollContainer.new()
	_scroll.name = "CraftScroll"
	_scroll.position = Vector2(LIST_X, 192)
	_scroll.size = Vector2(LIST_W, 336)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.name = "CraftList"
	_list.add_theme_constant_override("separation", 4)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)

	# Detail pane: big preview in a brass-lined cradle.
	_detail_slot = Panel.new()
	_detail_slot.name = "DetailSlot"
	_detail_slot.position = Vector2(DET_X, 150)
	_detail_slot.size = Vector2(104, 104)
	_detail_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dsb := StyleBoxFlat.new()
	dsb.bg_color = SLOT_BG
	dsb.set_border_width_all(2)
	dsb.border_color = BRASS
	dsb.corner_radius_top_left = 6
	dsb.corner_radius_top_right = 6
	_detail_slot.add_theme_stylebox_override("panel", dsb)
	_panel.add_child(_detail_slot)
	_detail_sw()
	_sel_name = _caption("", DET_X + 144, 148, 22, BRASS_BRIGHT, 370)
	_detail_note()
	_guide = _caption("", DET_X + 144, 211, 16, GOLD, 370)
	_guide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_guide.size.y = 72

	_description = _caption("DESCRIPTION", DET_X, 260, 15, BRASS, 140)
	_description.name = "DescriptionCaption"
	_benefit = _caption("", DET_X, 284, 17, PanelTheme.IVORY, DET_W)
	_benefit.name = "RecipeBenefit"
	_benefit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_benefit.add_theme_constant_override("line_spacing", 0)
	_benefit.size.y = 50

	_detail_props = VBoxContainer.new()
	_detail_props.name = "DetailProps"
	_detail_props.position = Vector2(DET_X, 336)
	_detail_props.add_theme_constant_override("separation", 2)
	_detail_props.size = Vector2(DET_W, 48)
	_panel.add_child(_detail_props)

	var ml := _caption("REQUIRES", DET_X, 402, 15, TEXT_DIM, 200)
	ml.name='MaterialsCaption'
	ml.add_theme_color_override("font_color", BRASS)
	_detail_mats = VBoxContainer.new()
	_detail_mats.name = "DetailMats"
	_detail_mats.position = Vector2(DET_X, 424)
	_detail_mats.add_theme_constant_override("separation", 0)
	_detail_mats.size = Vector2(DET_W, 0)
	_panel.add_child(_detail_mats)

	_craft_btn = Button.new()
	_craft_btn.name = "CraftButton"
	_craft_btn.text = "Craft"
	_craft_btn.position = Vector2(DET_X + DET_W - 170, 497)
	_craft_btn.size = Vector2(170, 35)
	_craft_btn.focus_mode = Control.FOCUS_NONE
	_craft_btn.pivot_offset = _craft_btn.size * 0.5   # pulse scales from center
	_craft_btn.add_theme_font_size_override("font_size", 22)
	_craft_btn.pressed.connect(_do_craft)
	_panel.add_child(_craft_btn)

	if _touch: _touch_layout()
	_build_batches()
	for r in Groups.ordered():
		_add_row(r)


func _build_batches() -> void:
	var x := DET_X
	for spec in [["−", "BatchMinus", -1, 58], ["×1", "BatchReset", 0, 72],
			["+", "BatchPlus", 1, 58], ["+10", "BatchTen", 10, 60], ["Max", "BatchMax", Crafting.CAPACITY, 68]]:
		var button := PanelTheme.nav(_panel, spec[0], _change_batch.bind(spec[2]), x, spec[3], spec[1])
		button.position.y = _craft_btn.position.y
		button.size.y = _craft_btn.size.y
		_batch_buttons.append(button)
		x += int(spec[3]) + 5
	_batch_buttons[1].tooltip_text = "Recipe batches • reset to one"


func _change_batch(step: int) -> void:
	if not _is_visible_sel() or _craft_btn.disabled: return
	var limit := Crafting.max_batches(_inv, _cards[_sel].r, _target)
	_batches = 1 if step == 0 else clampi(_batches + step, 1, maxi(1, limit))
	preload("res://scripts/play_audio.gd").emit(self, "ui.select")
	_refresh("")


func _show_batches() -> void:
	var active := _is_visible_sel() and not _craft_btn.disabled
	if not active or _batch_index != _sel: _batches = 1
	_batch_index = _sel
	for button in _batch_buttons: button.visible = active
	if not active: return
	var r: Dictionary = _cards[_sel].r
	var limit := Crafting.max_batches(_inv, r, _target)
	_batch_buttons[1].text = "×%d" % _batches
	_batch_buttons[0].disabled = _batches <= 1
	_batch_buttons[1].disabled = _batches <= 1
	for i in range(2, _batch_buttons.size()):
		_batch_buttons[i].disabled = _batches >= limit
	_craft_btn.text = "Craft %d" % (_batches * int(r.output.count))


func _touch_layout() -> void:
	# Leave the result and recipe controls fixed while paging the list.
	var x := 480
	for tag in ["JournalButton","InventoryButton","CharacterButton","CloseButton"]:
		var button := _panel.get_node(tag) as Button
		button.position = Vector2(x,6)
		button.size = Vector2(96,58)
		x += 102
		button.text = tag.trim_suffix("Button")
	_filter.position = Vector2(170,6)
	_filter.size = Vector2(188,58)
	_only_toggle.position = Vector2(360,6)
	_only_toggle.size = Vector2(115,58)
	_tabs.size.y = 120
	for tab in _tabs.get_children():
		tab.position.y = 0 if tab.position.y == 0 else 62
		tab.size.y = 58
	_scroll.position.y = 196
	_scroll.size.y = 4 * (TOUCH_ROW + 4) - 4
	for direction in [-1,1]:
		var title := "Prev" if direction < 0 else "Next"
		var button := PanelTheme.nav(_panel,title + " recipes",_page_recipes.bind(direction),
			LIST_X if direction < 0 else LIST_X + 214,206,title + "Recipes")
		button.position.y = 462
		button.size.y = 58
	_detail_slot.position.y = 196
	_detail_slot.size = Vector2(92,92)
	_detail_sw_rect.position.y = 200
	_detail_sw_rect.size = Vector2(84,84)
	_sel_name.position.y = 189
	_detail_note_lbl.position.y = 220
	_guide.position.y = 244
	_description.position.y = 292
	_benefit.position.y = 316
	_detail_props.position.y = 366
	_panel.get_node("MaterialGuide").hide()
	_hint.custom_minimum_size = Vector2(LIST_W,24)
	_hint.size = _hint.custom_minimum_size
	_hint.position.y = 528
	_craft_btn.position.y = 499
	_craft_btn.size.y = 58
	_craft_btn.pivot_offset = _craft_btn.size * 0.5

func _page_recipes(direction: int) -> void:
	_filter.release_focus()
	_scroll.scroll_vertical += direction * (int(_scroll.size.y) + 4)

func _detail_sw() -> void:
	_detail_sw_rect = TextureRect.new()
	_detail_sw_rect.position = Vector2(DET_X + 4, 154)
	_detail_sw_rect.size = Vector2(96, 96)
	_detail_sw_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_detail_sw_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_sw_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_detail_sw_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_detail_sw_rect)


func _detail_note() -> void:
	_detail_note_lbl = _caption("", DET_X + 144, 181, 16, TEXT_DIM, 370)


func _row_label(parent: Control, text: String, x: int, y: int, font_size: int,
		tint: Color, width: int, right := false) -> Label:
	var label := Label.new()
	label.text = text
	label.position = Vector2(x, y)
	label.size = Vector2(width, font_size + 8)
	label.custom_minimum_size = Vector2(width, font_size + 8)
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if right:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	parent.add_child(label)
	return label


func _add_row(r: Dictionary) -> void:
	var o: Dictionary = r["output"]
	var row := Control.new()
	row.name = "Row_%s" % String(r["recipe"])
	var height := TOUCH_ROW if _touch else ROW_H
	row.custom_minimum_size = Vector2(LIST_W - 16, height)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := Panel.new()
	bg.name = "RowBg"
	bg.size = Vector2(LIST_W - 16, height)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = ROW
	sb.set_border_width_all(1)
	sb.border_color = Color(0, 0, 0, 0)
	sb.corner_radius_top_left = 4
	sb.corner_radius_top_right = 4
	bg.add_theme_stylebox_override("panel", sb)
	row.add_child(bg)
	var sw := TextureRect.new()
	sw.position = Vector2(8, 2)
	sw.size = Vector2(40, 40)
	sw.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sw.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sw.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sw.texture = _hud.icon_for(int(o["id"]))
	row.add_child(sw)
	# 12-18 review: 92px labels clipped "Wooden Pickaxe" — names now get
	# real width AND ellipsis clipping, so no string can cross a box.
	# custom_minimum_size is the real floor (clip_text alone makes a
	# Label minimum-size-less and columns collapse to 1px — the 12-19
	# Mike-window incident, caught by the _fits guard at all sizes).
	var name_lbl := _row_label(row, Groups.label(o), 58, 0 if int(o.count) > 1 else 10, 16, Color.WHITE, 275)
	var cnt := _row_label(row, "x%d" % int(o["count"]) if int(o["count"]) > 1 else "",
		58, 21, 14, GOLD, 190)
	var state := _row_label(row, "", 335, 11, 14, TEXT_DIM, 60, true)
	var sel := Panel.new()
	var sel_sb := StyleBoxFlat.new()
	sel_sb.draw_center = false
	sel_sb.border_color = GOLD
	sel_sb.set_border_width_all(2)
	sel_sb.corner_radius_top_left = 4
	sel_sb.corner_radius_top_right = 4
	sel.size = Vector2(LIST_W - 16, height)
	if _touch:
		for node in [sw,name_lbl,cnt,state]: node.position.y += 9
	sel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sel.add_theme_stylebox_override("panel", sel_sb)
	sel.visible = false
	row.add_child(sel)
	var idx := _cards.size()
	row.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			# A mouse selection ends filter typing so C/Esc work again
			# immediately (Codex bug 1 usability half).
			_filter.release_focus()
			_select(idx))
	_list.add_child(row)
	_cards.append({"r": r, "keywords": Groups.keywords(r), "row": row, "bg": bg, "sw": sw, "name": name_lbl,
		"cnt": cnt, "state": state, "sel": sel})


## Which rows pass ALL current gates: station + needle + craftable-only.
func _row_hit(c: Dictionary, words: PackedStringArray) -> bool:
	var r: Dictionary = c["r"]
	if not Groups.includes(_station, r):
		return false
	if _only_craftable and not Crafting.ready(_inv, r, _target):
		return false
	for word in words:
		if word not in c.keywords:
			return false
	return true


func _is_visible_sel() -> bool:
	return _sel >= 0 and _sel < _cards.size() \
		and (_cards[_sel]["row"] as Control).visible


func _first_visible() -> int:
	for i in _cards.size():
		if (_cards[i]["row"] as Control).visible:
			return i
	return 0


## Codex QA 12-19: "filtering must never leave an invisible recipe
## selected or allow crafting an unintended hidden recipe." The
## selection is clamped INTO the visible set on every filter change;
## when nothing matches, Craft is disabled, so a click can never
## reach a hidden recipe.
func _apply_filter(_t: String) -> void:
	if _filtering:
		return
	_filtering = true
	_target = Crafting.Workshop.target(_hud.world, _inv)
	var words := _filter.text.to_lower().split(" ", false)
	for c in _cards:
		(c["row"] as Control).visible = _row_hit(c, words)
	if not _is_visible_sel():
		_sel = _first_visible()
	# The latch STAYS up through _refresh: _refresh re-enters here when
	# the craftable-only toggle is on (its membership must follow
	# craftability), and a down-early latch made the two functions
	# call each other until the stack blew (caught by craft_input).
	_refresh("")
	_filtering = false


func _switch_station(stn: String) -> void:
	_station = stn
	for tab in _tabs.get_children(): PanelTheme.skin(tab,tab.name=='Tab_'+stn)
	_filter.release_focus()
	_filter.text = ""
	_sel = -1
	_apply_filter(_filter.text)
	# Qwen-critic 12-19: a shorter station list must not inherit the
	# previous station's scroll offset; always present the top.
	_scroll.scroll_vertical = 0


func _select(i: int) -> void:
	_sel = clampi(i, 0, maxi(_cards.size() - 1, 0))
	_refresh("")


func _cue_for(r: Dictionary) -> String:
	if String(r["recipe"]) == "planks":
		return "workshop.planks"
	return "ui.confirm"


func _do_craft() -> void:
	if _cards.is_empty() or not _is_visible_sel():
		return   # hidden recipes are uncraftable (QA 12-19)
	var r: Dictionary = _cards[_sel]["r"]
	var label := Groups.label(r.output)
	var batches := _batches
	_batches = 1
	match Crafting.craft(_inv, r, _hud.world, batches):
		"REFUSED_STATION":
			preload("res://scripts/play_audio.gd").emit(self, "ui.error")
			_apply_filter(_filter.text)
		"CRAFTED":
			preload("res://scripts/play_audio.gd").emit(self, _cue_for(r))
			_flash_success()
			_refresh("Crafted %d %s" % [batches * int(r.output.count), label])
		"NO_SPACE":
			preload("res://scripts/play_audio.gd").emit(self, "ui.error")
			_refresh("Pack full - nothing was used", true)
		_:
			preload("res://scripts/play_audio.gd").emit(self, "ui.error")
			_refresh("Not enough materials", true)


## Satisfying-enough-for-now success feedback: the preview catches a
## brass glint and the button breathes once.
func _flash_success() -> void:
	var tw := create_tween()
	tw.tween_property(_detail_sw_rect, "modulate", Color(1.5, 1.35, 1.0, 1.0), 0.10)
	tw.parallel().tween_property(_craft_btn, "scale", Vector2(1.06, 1.06), 0.10)
	tw.tween_property(_detail_sw_rect, "modulate", Color.WHITE, 0.18)
	tw.parallel().tween_property(_craft_btn, "scale", Vector2.ONE, 0.18)


func _locked(r: Dictionary) -> bool:
	return not _inv.is_creative() and r.has("requires") and r.requires != _target


## The hint line shows gold on success and red on refusal.
func _refresh(msg: String, bad := false) -> void:
	if _cards.is_empty():
		return
	if _only_craftable and not _filtering:
		# Craftability changed with the pack; with the toggle on, list
		# membership must follow (latch keeps apply<->refresh finite).
		_apply_filter(_filter.text)
	var creative := _inv.is_creative()
	var any_visible := false
	for i in _cards.size():
		var c: Dictionary = _cards[i]
		var r: Dictionary = c["r"]
		var ok := Crafting.ready(_inv, r, _target)
		var bg: Panel = c["bg"]
		var sb: StyleBoxFlat = bg.get_theme_stylebox("panel").duplicate()
		sb.bg_color = Color("28474d") if i==_sel else (ROW if ok else ROW_DIM)
		sb.border_color = BRASS_DIM if ok else Color(0, 0, 0, 0)
		bg.add_theme_stylebox_override("panel", sb)
		c["sw"].modulate = Color.WHITE if ok else Color(.65,.7,.72)
		c["name"].modulate = Color.WHITE if ok else PanelTheme.SOFT
		c["sel"].visible = i == _sel
		if r.has("source") or _locked(r):
			c["state"].text = "Locked"
			if r.has("source"):
				match r.station:
					"bloomery": c["state"].text = "Smelt"
					"creative": c["state"].text = "Info"
					_: c["state"].text = String(r.station).capitalize()
			c["state"].add_theme_color_override("font_color", GOLD)
		elif creative:
			c["state"].text = "free"
			c["state"].add_theme_color_override("font_color", TEXT_DIM)
		elif ok:
			c["state"].text = "Ready"
			c["state"].add_theme_color_override("font_color", BRASS_BRIGHT)
		else:
			c["state"].text = "Need"
			c["state"].add_theme_color_override("font_color", RED)
		if c["row"].visible:
			any_visible = true
	var r2: Dictionary = _cards[_sel]["r"]
	var can := Crafting.ready(_inv, r2, _target) and any_visible and _is_visible_sel()
	# "Dead brass but still clickable" when materials are short: the
	# button must still EXPLAIN itself (red "Not enough materials")
	# — the pre-QA design proved a refused click that says why beats
	# a silently dead widget (craft_review asserts the hint). Only
	# truly inoperative states (no visible match / hidden selection)
	# get the real disabled flag, which swallows the click.
	_craft_btn.disabled = not (any_visible and _is_visible_sel()) or _locked(r2) or r2.has("source")
	_craft_btn.text = "Source only" if r2.has("source") else ("Locked" if _locked(r2) else "Craft")
	_show_batches()
	_render_detail()
	_style_craft_btn(can)
	if msg != "":
		_hint.text = msg
		_hint.add_theme_color_override("font_color", RED if bad else GOLD)
	elif not any_visible:
		_hint.text = "Nothing matches the filter."
		_hint.add_theme_color_override("font_color", RED)
	elif _locked(r2):
		_hint.text = "Locked: aim at %s within 4 blocks." % Items.item_name(r2.requires)
		_hint.add_theme_color_override("font_color", GOLD)
	elif r2.has("source"):
		_hint.text = "Source only • not a crafting recipe."
		_hint.add_theme_color_override("font_color", GOLD)
	elif not can:
		var short: Array[String] = []
		for row in Crafting.short_of(_inv, r2):
			if not bool(row["ok"]):
				short.append("%s x%d" % [String(row["label"]).replace("_", " "), int(row["need"]) - int(row["have"])])
		_hint.text = "Need " + ", ".join(short)
		_hint.add_theme_color_override("font_color", RED)
	else:
		var craft_key := OS.get_keycode_string(Bindings.key("craft"))
		_hint.text = "Set batches with − / + or Max. Click the quantity to reset. %s or Esc closes." % craft_key
		if _touch: _hint.text = "Set batches, then Craft. Tap × to reset."
		_hint.add_theme_color_override("font_color", TEXT_DIM)


## The Craft button is the workbench's hammer head: brass and lit when
## it will actually do something, dead wood when it will not
## (disabled state also blocks clicks on hidden/short recipes).
func _style_craft_btn(can: bool) -> void:
	for state in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("c9a15a") if can else Color("351f0d")
		if state == "hover" and can:
			sb.bg_color = BRASS_BRIGHT
		if state == "pressed" and can:
			sb.bg_color = BRASS_DIM
		sb.set_border_width_all(2)
		sb.border_color = BRASS_BRIGHT if can else BRASS_DIM
		sb.corner_radius_top_left = 6
		sb.corner_radius_top_right = 6
		sb.corner_radius_bottom_left = 6
		sb.corner_radius_bottom_right = 6
		_craft_btn.add_theme_stylebox_override(state, sb)
	var dsb := StyleBoxFlat.new()
	dsb.bg_color = ROW_DIM
	dsb.set_border_width_all(2)
	dsb.border_color = BRASS_DIM
	dsb.corner_radius_top_left = 6
	dsb.corner_radius_top_right = 6
	dsb.corner_radius_bottom_left = 6
	dsb.corner_radius_bottom_right = 6
	_craft_btn.add_theme_stylebox_override("disabled", dsb)
	var ink := PanelTheme.BASE if can else PanelTheme.SOFT
	_craft_btn.add_theme_color_override("font_color", ink)
	_craft_btn.add_theme_color_override("font_hover_color", ink)
	_craft_btn.add_theme_color_override("font_disabled_color", PanelTheme.SOFT)


func _recipe_benefit(id: int) -> String:
	if id >= 200 and id <= 204:
		var damage := WeaponStats.base_damage(id)
		var label := "Strike foes up close • %d base damage" % damage
		if id != 200: label += " (%+d vs wood)" % (damage - WeaponStats.base_damage(200))
		return label
	if id >= 101 and id <= 115:
		var wooden := 101
		var block := Blocks.Id.STONE
		var action := "Mine stone and ores"
		if id >= 111:
			wooden = 111
			block = Blocks.Id.DIRT
			action = "Dig soil, sand and gravel"
		elif id >= 106:
			wooden = 106
			block = Blocks.Id.LOG
			action = "Chop wood"
		# Compare like for like, including the minimum break time on soft blocks.
		var seconds := Items.mining_seconds(block, id)
		var speed := Items.mining_seconds(block, 0) / seconds
		var material := Blocks.NAMES[block]
		var benefit := "%s • %.1fx on %s vs hand" % [action, speed, "logs" if block == Blocks.Id.LOG else material]
		if block == Blocks.Id.LOG:
			benefit += " • %d base damage" % WeaponStats.base_damage(id)
		benefit += "\n%.2f s per %s" % [seconds, "log" if block == Blocks.Id.LOG else material + " block"]
		if id != wooden:
			benefit += " vs %.2f s with %s" % [Items.mining_seconds(block, wooden), Items.item_name(wooden).to_lower()]
		return benefit
	return BuildNotes.describe(id, _touch) if id >= 700 else CoreNotes.describe(id, _touch)


## Meaningful properties from the shipped data (items JSON props +
## Blocks affinity/break tables) — no invented flavor text.
func _property_lines(id: int) -> Array[String]:
	var lines: Array[String] = [_recipe_benefit(id)]
	if Items.is_item(id):
		# QA #40 round 3: show ENFORCED numbers, not declared ones.
		# player_inventory.gd gates every merge on its global MAX_STACK (64)
		# and never consults Items.stack_size — which is exactly how two
		# "stack: 1" stone pickaxes shared one slot behind our old label.
		# Per-item stacking is future work; until then the honest display
		# is the cap the game actually applies.
		lines.append("%s   Stacks to %d" % [Items.category(id).capitalize(),
			PlayerInventory.MAX_STACK])
		var food: Dictionary = Items.prop(id, "food", {})
		if not food.is_empty() and lines[0].is_empty():
			lines.append("Restores %d hunger" % int(food.get("hunger", 0)))
	elif id > 0 and id < Blocks.COUNT:
		lines.append("Placeable block   Stacks to %d" % PlayerInventory.MAX_STACK)
		var bt := Blocks.break_time(id)
		var rt := Blocks.required_tool(id)
		if bt >= 0.0:
			var timing := "Bare-hand mine time %0.1f s" % bt
			if rt != "": timing += "   Best tool: %s" % rt.capitalize()
			lines.append(timing)
		else:
			lines.append("Hand block - no tool bonus")
	return lines.slice(0, 3)


func _render_detail() -> void:
	var selected := _is_visible_sel()
	for node in [_detail_slot, _detail_sw_rect, _detail_props, _detail_mats, _guide,
			_benefit, _description, _panel.get_node("MaterialsCaption")]:
		node.visible = selected
	if not selected:
		_sel_name.text = "No recipes found"
		_detail_note_lbl.text = "Try All or change the filter."
		return
	var r: Dictionary = _cards[_sel]["r"]
	var o: Dictionary = r["output"]
	_detail_sw_rect.texture = _hud.icon_for(int(o["id"]))
	# x-count only when it matters; "Wooden Pickaxe  x1" measured 234px
	# against this 230px box in review — the _fits guard would (rightly)
	# fail a capture for a word that adds no information.
	var ocnt := int(o["count"]) * _batches
	_sel_name.text = Groups.label(o) + ("  x%d" % ocnt if ocnt > 1 else "")
	_detail_note_lbl.text = "%s recipe" % String(r.get("station", "hand")).capitalize()
	if r.has("requires"):
		var state := "Locked" if _locked(r) else ("Creative" if _inv.is_creative() else "In reach")
		_detail_note_lbl.text = "%s   •   %s" % [state, Items.item_name(r.requires)]
	elif r.has("source"):
		_detail_note_lbl.text = "Source   •   " + String(r.station).capitalize()
	match int(o.id):
		Blocks.Id.PLANKS:
			_guide.text = "%d %s → %d oak planks" % [
				_batches, "log" if _batches == 1 else "logs", ocnt]
		116:
			_guide.text = "No coal? Make charcoal at a furnace with a log and a plank."
		505:
			_guide.text = "Place it. Use a log for charcoal or raw food to cook. Keep planks for fuel."
		504:
			_guide.text = "Place it and aim at it to make bows, leather gear and spellbooks."
		580: _guide.text = "Fire spellbook. Bind an Ember Staff into a book with gold and diamonds."
		581: _guide.text = "Ice spellbook. Bind a Frost Staff into a book with diamonds and emeralds."
		205: _guide.text = "Craft arrows at the table using sticks and gravel."
		637: _guide.text = "Char a log in a furnace using a plank. Place the Bloomery to smelt ore or refine iron into steel."
		304: _guide.text = "Mine Diamond Ore at Y 2–30. Aim at a Smithing Anvil to cut it."
		506:
			_guide.text = "Smelt iron in a Bloomery first. Place the anvil and aim at it to forge gear."
		_:
			_guide.text = ""
			if r.inputs.any(func(cost): return cost.get("id") == 309):
				_guide.text = "Mine iron veins for copper fittings. Smelt both ores in a Bloomery."
			if r.inputs.any(func(cost): return cost.get("id") == 310):
				_guide.text = "For steel, smelt an Iron Ingot again in the Bloomery with coal or charcoal."
	if r.has("source"): _guide.text = r.source
	_panel.get_node("MaterialsCaption").visible = not r.has("source")
	for pl in _detail_props.get_children():
		pl.free()
	var lines := _property_lines(int(o.id))
	_benefit.text = lines.pop_front()
	_benefit.visible = not _benefit.text.is_empty()
	_description.visible = _benefit.visible
	var compact: bool = r.inputs.size() > 2
	# Four ingredient rows still fit below a two-line benefit on touch.
	_detail_props.visible = not compact
	if not compact:
		for line in lines:
			_row_label(_detail_props, line, 0, 0, 15, TEXT_DIM, DET_W)
	for dr in _detail_rows:
		dr["host"].free()
	_detail_rows.clear()
	var heading_y := 366 if compact else 414
	if not _touch: heading_y -= 26
	_panel.get_node("MaterialsCaption").position.y = heading_y
	_detail_mats.position.y = heading_y + 23
	var row_h := 32
	if _touch: row_h = 27 if compact else 29
	var y := 0
	for inp in (r["inputs"] as Array):
		var ids: Array = []
		if inp.has("any_of"):
			for op in (inp["any_of"] as Array):
				ids.append(int(op["id"]))
		else:
			ids.append(int(inp["id"]))
		var have := 0
		for id in ids:
			have += _inv.count_of(id)
		var need := int(inp["count"]) * _batches
		var ok := have >= need or _inv.is_creative()
		# any_of inputs carry labels on their OPTIONS, not the input
		# itself (schema since the 12-19 recipe generation) — join them
		# the way short_of does, else the line prints "null".
		var mat_label: String
		if inp.has("any_of"):
			var opts: Array[String] = []
			for op in (inp["any_of"] as Array):
				opts.append(String(op["label"]).capitalize())
			mat_label = " / ".join(opts)
		else:
			mat_label = Groups.label(inp).capitalize()
		var host := Control.new()
		host.position = Vector2(0, y)
		host.size = Vector2(DET_W, row_h)
		host.custom_minimum_size = Vector2(DET_W, row_h)
		host.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var isw := TextureRect.new()
		isw.position = Vector2(2, 3)
		isw.size = Vector2.ONE * (row_h - 6)
		isw.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		isw.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		isw.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		isw.mouse_filter = Control.MOUSE_FILTER_IGNORE
		isw.texture = _hud.icon_for(int(ids[0]))
		host.add_child(isw)
		var lbl := _row_label(host, mat_label, 40, row_h - 25, 15,
			TEXT_DIM if ok else RED, 270)
		var cnt := _row_label(host, "need %d" % need, 314, row_h - 25, 16, TEXT_DIM, 96)
		# QA: availability must be VISIBLE, not just readable at
		# close range — sufficient stock is green, missing is red.
		var have_lbl := _row_label(host, "have %d" % have, 410, row_h - 25, 16,
				GREEN if ok else RED, DET_W - 410, true)
		_detail_mats.add_child(host)
		_detail_rows.append({"host": host, "label": lbl, "count": cnt,
			"need": need, "have": have})
		y += row_h