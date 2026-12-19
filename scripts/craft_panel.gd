class_name CraftPanel
extends Control
## Phase 1 hand-crafting browser (issue #31, Way B per Mike 12-19).
##
## Layout is master/detail built to SCALE (Mike 12-18: "hundreds of
## items" — the first card-grid draft proved text overflow at 11
## recipes, so no grid survives here):
##   left  — filter box + scrollable recipe list (rows never reflow;
##           hundreds of recipes cost one label and one scroll thumb)
##   right — detail pane for the selected recipe: big output, one
##           material line per input with have/need and red shortage,
##           Craft button.
##   top   — station tabs (Hand/Table/Furnace...) generated FROM the
##           recipe data, so task 2's stations appear with zero UI code.
## Ingredient lines are NON-DESTRUCTIVE: they reference pack quantities
## only; nothing moves into an intermediate grid, so exiting with a
## full inventory can never strand or lose items (Codex fix 5). One
## explicit selection + one Craft button kills output ambiguity
## (Codex fix 1).
## Visuals reuse the inventory panel's house style (veil, #102232,
## GOLD, slot widgets, gold selection border, fit math) — same system,
## not a new skin. Every label is width-bounded with clip/ellipsis:
## text crossing a box boundary was the 12-18 review complaint and is
## treated as a defect class, not a per-string fix.

const PANEL_SIZE := Vector2(852, 594)
const GOLD := Color("ffc15a")        # hud.GOLD
const PANEL_BG := Color("102232")    # InvPanel
const ROW_BG := Color("20384c")      # slot bg
const ROW_DIM := Color("17293c")
const VEIL_COLOR := Color("040e1e99")
const TEXT_DIM := Color("c2d5e6")    # hud hint color
const RED := Color("d06a6a")
const SLOT_BG := Color("2a455a")

const LIST_X := 30
const LIST_W := 340
const ROW_H := 52
const DET_X := 396
const DET_W := 426

var _hud = null               # GameHUD for icon_for; loose type avoids a preload cycle
var _inv: PlayerInventory = null
var _veil: ColorRect
var _panel: ColorRect
var _hint: Label
var _filter: LineEdit
var _list: VBoxContainer
var _scroll: ScrollContainer
var _tabs: HBoxContainer
var _station := "hand"
var _cards: Array = []        # [{r, row, bg, sw, name, state, sel}] — index == row
var _sel := 0
var _sel_name: Label
var _detail_mats: VBoxContainer
var _detail_rows: Array = []  # [{host, label, count, need, have}]
var _detail_sw_rect: TextureRect
var _detail_note_lbl: Label
var _craft_btn: Button
var _open := false


func attach(h, inv: PlayerInventory) -> void:
	if _panel != null:
		return               # single build; hud re-attach keeps state
	_hud = h
	_inv = inv
	Recipes.ensure_loaded()
	_build()
	_select(0)
	_set_open(false)


func is_open() -> bool:
	return _open


func open() -> void:
	_select(clampi(_sel, 0, maxi(_cards.size() - 1, 0)))
	_set_open(true)


func close() -> void:
	_set_open(false)


func fit() -> void:
	var viewport := get_viewport().get_visible_rect().size
	var factor := minf(viewport.x / 970.0, viewport.y / 700.0)
	_veil.size = viewport
	_panel.scale = Vector2.ONE * factor
	_panel.position = (viewport - PANEL_SIZE * factor) * 0.5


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
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(label)
	return label


func _build() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil = ColorRect.new()
	_veil.name = "CraftVeil"
	_veil.color = VEIL_COLOR
	_veil.z_index = 4
	_veil.mouse_filter = Control.MOUSE_FILTER_STOP   # swallows outside clicks
	_veil.hide()
	add_child(_veil)
	_panel = ColorRect.new()
	_panel.name = "CraftPanelBg"
	_panel.color = PANEL_BG
	_panel.size = PANEL_SIZE
	_panel.z_index = 5
	_panel.hide()
	add_child(_panel)
	fit()
	_caption("Crafting", 32, 17, 34, GOLD)
	_hint = _caption("", 32, 556, 17, TEXT_DIM, 788)

	# Station tabs: derived from recipe data — task 2 adds table.json
	# files and the tabs appear without touching this file.
	_tabs = HBoxContainer.new()
	_tabs.position = Vector2(LIST_X, 64)
	_tabs.add_theme_constant_override("separation", 12)
	_panel.add_child(_tabs)
	var stations: Array[String] = []
	for r in Recipes.all_recipes():
		var st := String(r.get("station", "hand"))
		if st not in stations:
			stations.append(st)
	stations.sort()
	for stn in stations:
		var tb := Button.new()
		tb.name = "Tab_" + stn
		tb.text = stn.capitalize()
		tb.custom_minimum_size = Vector2(106, 42)   # inventory group-tab size
		tb.focus_mode = Control.FOCUS_NONE
		tb.add_theme_font_size_override("font_size", 17)
		tb.pressed.connect(_switch_station.bind(stn))
		_tabs.add_child(tb)

	# Filter box: the scaling answer alongside the scrollbar.
	_filter = LineEdit.new()
	_filter.name = "CraftFilter"
	_filter.placeholder_text = "Filter recipes..."
	_filter.position = Vector2(LIST_X, 114)
	_filter.size = Vector2(LIST_W, 34)
	_filter.focus_mode = Control.FOCUS_ALL
	_filter.add_theme_font_size_override("font_size", 16)
	_filter.text_changed.connect(func(t: String) -> void: _apply_filter(t))
	_panel.add_child(_filter)

	# Scrollable recipe list.
	_scroll = ScrollContainer.new()
	_scroll.name = "CraftScroll"
	_scroll.position = Vector2(LIST_X, 156)
	_scroll.size = Vector2(LIST_W, 382)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.name = "CraftList"
	_list.add_theme_constant_override("separation", 6)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)

	# Detail pane.
	var dslot_bg := ColorRect.new()
	dslot_bg.position = Vector2(DET_X, 100)
	dslot_bg.size = Vector2(96, 96)
	dslot_bg.color = SLOT_BG
	dslot_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(dslot_bg)
	_detail_sw()
	_sel_name = _caption("", DET_X + 110, 104, 24, GOLD, DET_W - 110)
	_detail_note()
	var ml := _caption("Requires:", DET_X, 214, 17, TEXT_DIM, 200)
	ml.add_theme_color_override("font_color", Color("8fa9bd"))
	_detail_mats = VBoxContainer.new()
	_detail_mats.name = "DetailMats"
	_detail_mats.position = Vector2(DET_X, 240)
	_detail_mats.add_theme_constant_override("separation", 6)
	_detail_mats.size = Vector2(DET_W, 236)
	_panel.add_child(_detail_mats)

	_craft_btn = Button.new()
	_craft_btn.name = "CraftButton"
	_craft_btn.text = "Craft"
	_craft_btn.position = Vector2(DET_X + DET_W - 170, 488)
	_craft_btn.size = Vector2(170, 46)
	_craft_btn.focus_mode = Control.FOCUS_NONE
	_craft_btn.add_theme_font_size_override("font_size", 20)
	_craft_btn.pressed.connect(_do_craft)
	_panel.add_child(_craft_btn)

	for r in Recipes.hand_recipes():
		_add_row(r)


func _detail_sw() -> void:
	_detail_sw_rect = TextureRect.new()
	_detail_sw_rect.position = Vector2(DET_X + 8, 108)
	_detail_sw_rect.size = Vector2(80, 80)
	_detail_sw_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_detail_sw_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_sw_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_detail_sw_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_detail_sw_rect)


func _detail_note() -> void:
	_detail_note_lbl = _caption("", DET_X + 110, 136, 16, TEXT_DIM, DET_W - 110)


func _row_label(parent: Control, text: String, x: int, y: int, font_size: int,
		tint: Color, width: int, right := false) -> Label:
	var label := Label.new()
	label.text = text
	label.position = Vector2(x, y)
	label.size = Vector2(width, font_size + 8)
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
	row.custom_minimum_size = Vector2(LIST_W, ROW_H)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.size = Vector2(LIST_W, ROW_H)
	bg.color = ROW_BG
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(bg)
	var sw := TextureRect.new()
	sw.position = Vector2(8, 6)
	sw.size = Vector2(40, 40)
	sw.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sw.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sw.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sw.texture = _hud.icon_for(int(o["id"]))
	row.add_child(sw)
	# 12-18 review: 92px labels clipped "Wooden Pickaxe" — names now get
	# real width AND ellipsis clipping, so no string can cross a box.
	var name_lbl := _row_label(row, String(o["label"]), 58, 8, 16, Color.WHITE, 190)
	var cnt := _row_label(row, "x%d" % int(o["count"]) if int(o["count"]) > 1 else "",
		58, 28, 14, GOLD, 190)
	var state := _row_label(row, "", 252, 18, 14, TEXT_DIM, 80, true)
	var sel := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = GOLD
	sb.set_border_width_all(2)
	sel.size = Vector2(LIST_W, ROW_H)
	sel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sel.add_theme_stylebox_override("panel", sb)
	sel.visible = false
	row.add_child(sel)
	var idx := _cards.size()
	row.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_select(idx))
	_list.add_child(row)
	_cards.append({"r": r, "row": row, "bg": bg, "sw": sw, "name": name_lbl,
		"cnt": cnt, "state": state, "sel": sel})


func _apply_filter(t: String) -> void:
	var needle := t.strip_edges().to_lower()
	for c in _cards:
		var hit := needle == "" or needle in String(c["r"]["output"]["label"]).to_lower() \
			or needle in String(c["r"]["recipe"]).to_lower()
		(c["row"] as Control).visible = hit


func _switch_station(stn: String) -> void:
	_station = stn
	# v1 shows hand recipes (the only station that exists). When task 2
	# ships table.json files this filters _cards the same way the filter
	# box does; until then tabs are structural only.
	_apply_filter(_filter.text)


func _select(i: int) -> void:
	_sel = clampi(i, 0, maxi(_cards.size() - 1, 0))
	_refresh("")


func _do_craft() -> void:
	if _cards.is_empty():
		return
	var r: Dictionary = _cards[_sel]["r"]
	var label := String(r["output"]["label"])
	match Crafting.craft(_inv, r):
		"CRAFTED":
			_refresh("Crafted %s" % label)
		"NO_SPACE":
			_refresh("Pack full - nothing was used", true)
		_:
			_refresh("Not enough materials", true)


## msg goes in the hint line (gold on success, red on refusal) so the
## panel always explains itself instead of silently ignoring clicks.
func _refresh(msg: String, bad := false) -> void:
	if _cards.is_empty():
		return
	var creative := _inv.is_creative()
	for i in _cards.size():
		var c: Dictionary = _cards[i]
		var r: Dictionary = c["r"]
		var ok := Crafting.can_craft(_inv, r) or creative
		c["bg"].color = ROW_BG if ok else ROW_DIM
		c["sw"].modulate = Color.WHITE if ok else Color(0.62, 0.66, 0.72, 1.0)
		c["name"].modulate = Color.WHITE if ok else Color(0.75, 0.8, 0.87, 1.0)
		c["sel"].visible = i == _sel
		if creative:
			c["state"].text = "free"
			c["state"].add_theme_color_override("font_color", TEXT_DIM)
		elif ok:
			c["state"].text = "Ready"
			c["state"].add_theme_color_override("font_color", TEXT_DIM)
		else:
			c["state"].text = "Need"
			c["state"].add_theme_color_override("font_color", RED)
	_render_detail()
	var r2: Dictionary = _cards[_sel]["r"]
	if msg != "":
		_hint.text = msg
		_hint.add_theme_color_override("font_color", RED if bad else GOLD)
	elif not Crafting.can_craft(_inv, r2) and not creative:
		var short: Array[String] = []
		for row in Crafting.short_of(_inv, r2):
			if not bool(row["ok"]):
				short.append("%s x%d" % [row["label"], int(row["need"]) - int(row["have"])])
		_hint.text = "Need " + ", ".join(short)
		_hint.add_theme_color_override("font_color", RED)
	else:
		_hint.text = "Pick a recipe. Craft takes materials from your pack. C or Esc closes."
		_hint.add_theme_color_override("font_color", TEXT_DIM)


func _render_detail() -> void:
	var r: Dictionary = _cards[_sel]["r"]
	var o: Dictionary = r["output"]
	_detail_sw_rect.texture = _hud.icon_for(int(o["id"]))
	_sel_name.text = "%s  x%d" % [String(o["label"]), int(o["count"])]
	_detail_note_lbl.text = "Hand recipe"
	for dr in _detail_rows:
		dr["host"].free()
	_detail_rows.clear()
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
		var need := int(inp["count"])
		var ok := have >= need or _inv.is_creative()
		# any_of inputs carry labels on their OPTIONS, not the input
		# itself (schema since the 12-19 recipe generation) — join them
		# the way short_of does, else the line prints "null".
		var mat_label: String
		if inp.has("any_of"):
			var opts: Array[String] = []
			for op in (inp["any_of"] as Array):
				opts.append(String(op["label"]))
			mat_label = " / ".join(opts)
		else:
			mat_label = String(inp["label"])
		var host := Control.new()
		host.position = Vector2(0, y)
		host.size = Vector2(DET_W, 40)
		host.custom_minimum_size = Vector2(DET_W, 40)
		host.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var isw := TextureRect.new()
		isw.position = Vector2(2, 4)
		isw.size = Vector2(32, 32)
		isw.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		isw.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		isw.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		isw.mouse_filter = Control.MOUSE_FILTER_IGNORE
		isw.texture = _hud.icon_for(int(ids[0]))
		host.add_child(isw)
		var lbl := _row_label(host, mat_label, 44, 12, 16,
			TEXT_DIM if ok else RED, 216)
		var cnt := _row_label(host, "need %d   have %d" % [need, have], 266, 12, 16,
			TEXT_DIM if ok else RED, DET_W - 266, true)
		_detail_mats.add_child(host)
		_detail_rows.append({"host": host, "label": lbl, "count": cnt,
			"need": need, "have": have})
		y += 42
	var can := Crafting.can_craft(_inv, r) or _inv.is_creative()
	_craft_btn.modulate = Color.WHITE if can else Color(0.72, 0.75, 0.8, 1.0)
