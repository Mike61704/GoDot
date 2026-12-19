class_name CraftPanel
extends Control
## Phase 1 hand-crafting browser (issue #31, Way B per Mike 12-19).
##
## Layout is master/detail built to SCALE (Mike 12-18: "hundreds of
## items" — the first card-grid draft proved text overflow at 11
## recipes, so no grid survives here):
##   left  — filter box + craftable-only toggle + scrollable recipe
##           list (rows never reflow; hundreds of recipes cost one
##           label and one scroll thumb)
##   right — detail pane: LARGE output preview, real item/block
##           properties sourced from Items/Blocks data (Codex QA
##           12-19: the empty area must inform), one material line
##           per input with have/need and red shortage, Craft button.
##   top   — station tabs (Hand/Table/Furnace...) generated FROM the
##           recipe data, so task 2's stations appear with zero UI code.
## Ingredient lines are NON-DESTRUCTIVE: they reference pack quantities
## only; nothing moves into an intermediate grid, so exiting with a
## full inventory can never strand or lose items (Codex fix 5). One
## explicit selection + one Craft button kills output ambiguity
## (Codex fix 1).
##
## Codex QA 12-19 (visual pass): "functional but lacks the promised
## medieval fantasy workbench aesthetic" — the panel is now walnut
## (procedural deterministic grain texture, seeded RNG so captures
## stay byte-stable) with brass framing, rivets and a lit header
## band. Inventory keeps its navy house style; the workbench earns
## its own character. Every label is still width-bounded with
## clip/ellipsis, and the capture harness (tests/craft_review.gd)
## MEASURES text width vs box per control at 577/1280/1604/1920 px
## widths — clipped-at-ellipsis is a defect class, not a fix.
##
## Input contract (Codex QA 12-19 bugs 1+2): the filter LineEdit and
## the ScrollContainer must receive real events; hud._input() no
## longer swallows keys while we are open (see is_typing). Rows and
## the Craft button release the filter's focus so toggle keys work
## again after mouse use.

const PANEL_SIZE := Vector2(852, 594)
const GOLD := Color("ffc15a")        # hud.GOLD
const BRASS := Color("c9a15a")       # workbench accent
const BRASS_BRIGHT := Color("ecd08e")
const BRASS_DIM := Color("8a6c3a")
const WALNUT := Color("3a2412")      # header band / light row base
const WALNUT_DEEP := Color("2b1a0b") # panel base under the grain tex
const WALNUT_ROW := Color("4a2f18")  # craftable row
const WALNUT_ROW_DIM := Color("351f0d")
const SLOT_BG := Color("1c1006")
const VEIL_COLOR := Color("040e1e99")
const TEXT_DIM := Color("e6d3ae")    # parchment ink on walnut
const RED := Color("e08585")
const GREEN := Color("7fd18a")      # sufficient stock (QA: availability
                       # must be visible); the palette had no green at
                       # all before this — "Ready" rows were parchment.
const PANEL_BG := WALNUT_DEEP        # kept name: harness/tests reference it

const LIST_X := 30
const LIST_W := 340
const ROW_H := 52
const DET_X := 396
const DET_W := 426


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
var _tabs: HBoxContainer
var _station := "hand"
var _cards: Array = []        # [{r, row, bg, sw, name, cnt, state, sel}] — index == row
var _sel := 0
var _detail_slot: Panel
var _sel_name: Label
var _detail_props: VBoxContainer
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
	_apply_filter("")
	_select(_first_visible())
	_set_open(false)


func is_open() -> bool:
	return _open


func open() -> void:
	# GDScript has no try/finally: if a runtime error ever unwound
	# _apply_filter mid-latch (Qwen-critic 12-19), reopening must not
	# inherit a dead latch.
	_filtering = false
	_apply_filter(_filter.text)
	if not _is_visible_sel():
		_select(_first_visible())
	_set_open(true)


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
		label.custom_minimum_size = Vector2(width, font_size + 8)
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(label)
	return label


## Deterministic walnut grain: seeded LCG, horizontal streaks + sparse
## pore noise. Seeded on purpose — captures must be byte-stable across
## runs (house capture law), so no global RNG touches the texture.
static var _walnut_tex := {}


func _walnut_texture(w: int, h: int, base: Color) -> ImageTexture:
	# Keyed by (size, base): panel/header/rows each ask for a different
	# tint, a single-slot cache would hand the panel grain to the
	# header (Qwen-critic caught my first fix doing exactly that).
	var tkey := "%dx%d:%s" % [w, h, base.to_html()]
	if _walnut_tex.has(tkey):
		return _walnut_tex[tkey]   # paid once per distinct texture
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var state := 0x5EEDBEAF
	for y in h:
		var streak := sin(float(y) * 0.37 + sin(float(y) * 0.081) * 2.4) * 0.10
		for x in w:
			state = (state * 1103515245 + 12345) & 0x7FFFFFFF
			var pore := float((state >> 8) & 0xFF) / 255.0 - 0.5
			var wob := sin(float(x) * 0.09 + float(y) * 0.11) * 0.03
			var f := 1.0 + streak + wob + pore * 0.10
			img.set_pixel(x, y, Color(
				clampf(base.r * f, 0.0, 1.0),
				clampf(base.g * f, 0.0, 1.0),
				clampf(base.b * f, 0.0, 1.0)))
	var tex := ImageTexture.create_from_image(img)
	_walnut_tex[tkey] = tex
	return tex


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
	_panel.size = PANEL_SIZE
	_panel.z_index = 5
	_panel.hide()
	var body := StyleBoxTexture.new()
	body.texture = _walnut_texture(256, 256, WALNUT_DEEP)
	body.set_content_margin_all(12.0)
	_panel.add_theme_stylebox_override("panel", body)
	add_child(_panel)
	fit()

	# Brass frame + corner rivets — the workbench bezel. Sized INSIDE
	# the panel on purpose: the layout guard (craft_review._escapes)
	# flags any child overhanging its parent, and it is right — a
	# decorative overhang is still a rect that can clip at fit-scale.
	var frame := Panel.new()
	frame.name = "BrassFrame"
	frame.position = Vector2(0, 0)
	frame.size = PANEL_SIZE
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fsb := StyleBoxFlat.new()
	fsb.draw_center = false
	fsb.set_border_width_all(3)
	fsb.border_color = BRASS
	fsb.corner_radius_top_left = 8
	fsb.corner_radius_top_right = 8
	frame.add_theme_stylebox_override("panel", fsb)
	_panel.add_child(frame)
	var rivet_spots := {
		"Rivet_TL": Vector2(5, 5), "Rivet_TR": Vector2(PANEL_SIZE.x - 13, 5),
		"Rivet_BL": Vector2(5, PANEL_SIZE.y - 13),
		"Rivet_BR": Vector2(PANEL_SIZE.x - 13, PANEL_SIZE.y - 13),
	}
	for rname in rivet_spots:
		var rivet := ColorRect.new()
		rivet.name = rname   # unique names; four "Rivet"s made the
		              # engine rename three of them (@ColorRect@NNN)
		rivet.position = rivet_spots[rname]
		rivet.size = Vector2(8, 8)
		rivet.color = BRASS_BRIGHT
		rivet.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_panel.add_child(rivet)

	# Header band, lit like a forge mouth.
	var band := ColorRect.new()
	band.name = "HeaderBand"
	band.position = Vector2(0, 0)
	band.size = Vector2(PANEL_SIZE.x, 56)
	band.color = WALNUT
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(band)
	var band_line := ColorRect.new()
	band_line.name = "HeaderBrass"
	band_line.position = Vector2(0, 56)
	band_line.size = Vector2(PANEL_SIZE.x, 2)
	band_line.color = BRASS
	band_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(band_line)

	_caption("Crafting", 32, 14, 34, BRASS_BRIGHT)
	_hint = _caption("", 32, 556, 17, TEXT_DIM, 788)

	# Station tabs: derived from recipe data — task 2 adds table.json
	# files and the tabs appear without touching this file.
	_tabs = HBoxContainer.new()
	_tabs.position = Vector2(LIST_X, 66)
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
		tb.add_theme_color_override("font_color", TEXT_DIM)
		tb.pressed.connect(_switch_station.bind(stn))
		_tabs.add_child(tb)

	# Filter row: text needle + craftable-only gate (Codex QA ask).
	_filter = LineEdit.new()
	_filter.name = "CraftFilter"
	_filter.placeholder_text = "Filter recipes..."
	_filter.position = Vector2(LIST_X, 116)
	_filter.size = Vector2(226, 34)
	_filter.focus_mode = Control.FOCUS_ALL
	_filter.add_theme_font_size_override("font_size", 16)
	_filter.text_changed.connect(func(t: String) -> void: _apply_filter(t))
	_panel.add_child(_filter)
	_only_toggle = CheckBox.new()
	_only_toggle.name = "CraftOnlyToggle"
	_only_toggle.text = "Craftable"
	_only_toggle.position = Vector2(264, 116)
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
	_scroll.position = Vector2(LIST_X, 158)
	_scroll.size = Vector2(LIST_W, 380)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.name = "CraftList"
	_list.add_theme_constant_override("separation", 6)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)

	# Detail pane: big preview in a brass-lined cradle.
	_detail_slot = Panel.new()
	_detail_slot.name = "DetailSlot"
	_detail_slot.position = Vector2(DET_X, 96)
	_detail_slot.size = Vector2(176, 176)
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
	_sel_name = _caption("", DET_X + 196, 100, 24, BRASS_BRIGHT, 230)
	_detail_note()

	# Real item/block properties from the shipped data files
	# (Codex QA: "use the empty detail area for meaningful item
	# properties sourced from actual game data").
	var ph := _caption("Properties", DET_X, 288, 15, BRASS, 200)
	_detail_props = VBoxContainer.new()
	_detail_props.name = "DetailProps"
	_detail_props.position = Vector2(DET_X, 308)
	_detail_props.add_theme_constant_override("separation", 2)
	_detail_props.size = Vector2(DET_W, 92)
	_panel.add_child(_detail_props)

	var ml := _caption("Requires:", DET_X, 402, 17, TEXT_DIM, 200)
	ml.add_theme_color_override("font_color", BRASS)
	_detail_mats = VBoxContainer.new()
	_detail_mats.name = "DetailMats"
	_detail_mats.position = Vector2(DET_X, 424)
	_detail_mats.add_theme_constant_override("separation", 4)
	_detail_mats.size = Vector2(DET_W, 76)
	_panel.add_child(_detail_mats)

	_craft_btn = Button.new()
	_craft_btn.name = "CraftButton"
	_craft_btn.text = "Craft"
	_craft_btn.position = Vector2(DET_X + DET_W - 170, 502)
	_craft_btn.size = Vector2(170, 52)
	_craft_btn.focus_mode = Control.FOCUS_NONE
	_craft_btn.pivot_offset = _craft_btn.size * 0.5   # pulse scales from center
	_craft_btn.add_theme_font_size_override("font_size", 22)
	_craft_btn.pressed.connect(_do_craft)
	_panel.add_child(_craft_btn)

	for r in Recipes.hand_recipes():
		_add_row(r)


func _detail_sw() -> void:
	_detail_sw_rect = TextureRect.new()
	_detail_sw_rect.position = Vector2(DET_X + 4, 100)
	_detail_sw_rect.size = Vector2(168, 168)
	_detail_sw_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_detail_sw_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_sw_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_detail_sw_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_detail_sw_rect)


func _detail_note() -> void:
	_detail_note_lbl = _caption("", DET_X + 196, 134, 16, TEXT_DIM, 230)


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
	row.custom_minimum_size = Vector2(LIST_W, ROW_H)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := Panel.new()
	bg.name = "RowBg"
	bg.size = Vector2(LIST_W, ROW_H)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = WALNUT_ROW
	sb.set_border_width_all(1)
	sb.border_color = Color(0, 0, 0, 0)
	sb.corner_radius_top_left = 4
	sb.corner_radius_top_right = 4
	bg.add_theme_stylebox_override("panel", sb)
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
	# custom_minimum_size is the real floor (clip_text alone makes a
	# Label minimum-size-less and columns collapse to 1px — the 12-19
	# Mike-window incident, caught by the _fits guard at all sizes).
	var name_lbl := _row_label(row, String(o["label"]), 58, 8, 16, Color.WHITE, 190)
	var cnt := _row_label(row, "x%d" % int(o["count"]) if int(o["count"]) > 1 else "",
		58, 28, 14, GOLD, 190)
	var state := _row_label(row, "", 252, 18, 14, TEXT_DIM, 80, true)
	var sel := Panel.new()
	var sel_sb := StyleBoxFlat.new()
	sel_sb.draw_center = false
	sel_sb.border_color = BRASS_BRIGHT
	sel_sb.set_border_width_all(2)
	sel_sb.corner_radius_top_left = 4
	sel_sb.corner_radius_top_right = 4
	sel.size = Vector2(LIST_W, ROW_H)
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
	_cards.append({"r": r, "row": row, "bg": bg, "sw": sw, "name": name_lbl,
		"cnt": cnt, "state": state, "sel": sel})


## Which rows pass ALL current gates: station + needle + craftable-only.
func _row_hit(c: Dictionary) -> bool:
	var r: Dictionary = c["r"]
	if String(r.get("station", "hand")) != _station:
		return false
	if _only_craftable and not (Crafting.can_craft(_inv, r) or _inv.is_creative()):
		return false
	var needle := _filter.text.strip_edges().to_lower()
	if needle == "":
		return true
	return needle in String(r["output"]["label"]).to_lower() \
		or needle in String(r["recipe"]).to_lower()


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
	for c in _cards:
		(c["row"] as Control).visible = _row_hit(c)
	if not _is_visible_sel():
		_select(_first_visible())
	# The latch STAYS up through _refresh: _refresh re-enters here when
	# the craftable-only toggle is on (its membership must follow
	# craftability), and a down-early latch made the two functions
	# call each other until the stack blew (caught by craft_input).
	_refresh("")
	_filtering = false


func _switch_station(stn: String) -> void:
	_station = stn
	# v1 shows hand recipes (the only station that exists). When task 2
	# ships table.json files this filters _cards the same way the filter
	# box does; until then tabs are structural only.
	_apply_filter(_filter.text)
	# Qwen-critic 12-19: a shorter station list must not inherit the
	# previous station's scroll offset; always present the top.
	_scroll.scroll_vertical = 0


func _select(i: int) -> void:
	_sel = clampi(i, 0, maxi(_cards.size() - 1, 0))
	_refresh("")


## Material family for the success cue (docs/audio-cues.csv ids; the
# audio integration branch is pending, so we log the event the shipped
# code WOULD fire — visible, greppable, never silent).
func _cue_for(r: Dictionary) -> String:
	if String(r["recipe"]) == "planks":
		return "craft.planks"   # row already on docs/audio-cues.csv
	var label := String(r["output"]["label"]).to_lower()
	if "iron" in label or "gold" in label or "diamond" in label:
		return "craft.metal.success"
	if "stone" in label or "cobble" in label or "brick" in label:
		return "craft.stone.success"
	return "craft.wood.success"


func _do_craft() -> void:
	if _cards.is_empty() or not _is_visible_sel():
		return   # hidden recipes are uncraftable (QA 12-19)
	var r: Dictionary = _cards[_sel]["r"]
	var label := String(r["output"]["label"])
	match Crafting.craft(_inv, r):
		"CRAFTED":
			print("AUDIO_CUE cue=%s status=planned" % _cue_for(r))
			_flash_success()
			_refresh("Crafted %s" % label)
		"NO_SPACE":
			print("AUDIO_CUE cue=craft.refused status=planned")
			_refresh("Pack full - nothing was used", true)
		_:
			print("AUDIO_CUE cue=craft.refused status=planned")
			_refresh("Not enough materials", true)


## Satisfying-enough-for-now success feedback: the preview catches a
## brass glint and the button breathes once. (Real audio lands with
## the audio integration branch; the cue names are already shipped.)
func _flash_success() -> void:
	var tw := create_tween()
	tw.tween_property(_detail_sw_rect, "modulate", Color(1.5, 1.35, 1.0, 1.0), 0.10)
	tw.parallel().tween_property(_craft_btn, "scale", Vector2(1.06, 1.06), 0.10)
	tw.tween_property(_detail_sw_rect, "modulate", Color.WHITE, 0.18)
	tw.parallel().tween_property(_craft_btn, "scale", Vector2.ONE, 0.18)


## msg goes in the hint line (gold on success, red on refusal) so the
## panel always explains itself instead of silently ignoring clicks.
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
		var ok := Crafting.can_craft(_inv, r) or creative
		var bg: Panel = c["bg"]
		var sb: StyleBoxFlat = bg.get_theme_stylebox("panel").duplicate()
		sb.bg_color = WALNUT_ROW if ok else WALNUT_ROW_DIM
		sb.border_color = BRASS_DIM if ok else Color(0, 0, 0, 0)
		bg.add_theme_stylebox_override("panel", sb)
		c["sw"].modulate = Color.WHITE if ok else Color(0.55, 0.5, 0.44, 1.0)
		c["name"].modulate = Color.WHITE if ok else Color(0.78, 0.7, 0.6, 1.0)
		c["sel"].visible = i == _sel
		if creative:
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
	_render_detail()
	var r2: Dictionary = _cards[_sel]["r"]
	var can := (Crafting.can_craft(_inv, r2) or creative) and any_visible and _is_visible_sel()
	# "Dead brass but still clickable" when materials are short: the
	# button must still EXPLAIN itself (red "Not enough materials")
	# — the pre-QA design proved a refused click that says why beats
	# a silently dead widget (craft_review asserts the hint). Only
	# truly inoperative states (no visible match / hidden selection)
	# get the real disabled flag, which swallows the click.
	_craft_btn.disabled = not (any_visible and _is_visible_sel())
	_style_craft_btn(can)
	if msg != "":
		_hint.text = msg
		_hint.add_theme_color_override("font_color", RED if bad else GOLD)
	elif not any_visible:
		_hint.text = "Nothing matches the filter."
		_hint.add_theme_color_override("font_color", RED)
	elif not Crafting.can_craft(_inv, r2) and not creative:
		var short: Array[String] = []
		for row in Crafting.short_of(_inv, r2):
			if not bool(row["ok"]):
				short.append("%s x%d" % [row["label"], int(row["need"]) - int(row["have"])])
		_hint.text = "Need " + ", ".join(short)
		_hint.add_theme_color_override("font_color", RED)
	else:
		var craft_key := OS.get_keycode_string(Bindings.key("craft"))
		_hint.text = "Pick a recipe. Craft takes materials from your pack. %s or Esc closes." % craft_key
		_hint.add_theme_color_override("font_color", TEXT_DIM)


## The Craft button is the workbench's hammer head: brass and lit when
## it will actually do something, dead wood when it will not
## (disabled state also blocks clicks on hidden/short recipes).
func _style_craft_btn(can: bool) -> void:
	for state in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = BRASS if can else WALNUT_ROW_DIM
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
	dsb.bg_color = WALNUT_ROW_DIM
	dsb.set_border_width_all(2)
	dsb.border_color = BRASS_DIM
	dsb.corner_radius_top_left = 6
	dsb.corner_radius_top_right = 6
	dsb.corner_radius_bottom_left = 6
	dsb.corner_radius_bottom_right = 6
	_craft_btn.add_theme_stylebox_override("disabled", dsb)
	_craft_btn.add_theme_color_override("font_color", Color("241408") if can else Color("9a8468"))
	_craft_btn.add_theme_color_override("font_disabled_color", Color("9a8468"))


## Meaningful properties from the shipped data (items JSON props +
## Blocks affinity/break tables) — no invented flavor text.
func _property_lines(id: int) -> Array[String]:
	var lines: Array[String] = []
	if Items.is_item(id):
		# QA #40 round 3: show ENFORCED numbers, not declared ones.
		# player_inventory.gd gates every merge on its global MAX_STACK (64)
		# and never consults Items.stack_size — which is exactly how two
		# "stack: 1" stone pickaxes shared one slot behind our old label.
		# Per-item stacking is future work; until then the honest display
		# is the cap the game actually applies.
		lines.append("%s   Stacks to %d" % [Items.category(id).capitalize(),
			PlayerInventory.MAX_STACK])
		var tool: Dictionary = Items.prop(id, "tool", {})
		if not tool.is_empty():
			# Items.mining_seconds() compresses raw speed through
			# 1 + 0.42*(speed-1) with a 0.29s floor, so the raw rating is
			# NOT the delivered multiplier. Print rating + the effective
			# figure measured against the FIRST block whose affinity
			# matches — value computed live from the shipping function,
			# never a JSON passthrough.
			var target := String(tool.get("target", "hand"))
			var rating := float(tool.get("speed", 1.0))
			var label := "Tool type: %s   Speed rating %0.1fx" % [
				target.capitalize(), rating]
			for b in range(1, Blocks.COUNT):
				if String(Blocks.required_tool(b)) == target:
					var base := Blocks.break_time(b)
					var t := Items.mining_seconds(b, id)
					if base > 0.0 and t > 0.0:
						label = "Tool type: %s   Speed %0.1fx (%0.1fx on %s)" % [
							target.capitalize(), rating, base / t,
							String(Blocks.NAMES[b]).to_lower()]
					break
			lines.append(label)
			# "Durability: N swings" DROPPED (QA #40 round 3): nothing in
			# gameplay consumes durability yet, so the number changed no
			# player behavior. Re-add it the day tools actually wear out.
		var food: Dictionary = Items.prop(id, "food", {})
		if not food.is_empty():
			lines.append("Restores %d hunger" % int(food.get("hunger", 0)))
	elif id > 0 and id < Blocks.COUNT:
		lines.append("Placeable block   Stacks to %d" % PlayerInventory.MAX_STACK)
		var bt := Blocks.break_time(id)
		if bt >= 0.0:
			lines.append("Bare-hand mine time %0.1f s" % bt)
		var rt := Blocks.required_tool(id)
		if rt != "":
			lines.append("Best tool: %s" % rt.capitalize())
		elif bt < 0.0:
			lines.append("Hand block - no tool bonus")
	return lines.slice(0, 3)


func _render_detail() -> void:
	var r: Dictionary = _cards[_sel]["r"]
	var o: Dictionary = r["output"]
	_detail_sw_rect.texture = _hud.icon_for(int(o["id"]))
	# x-count only when it matters; "Wooden Pickaxe  x1" measured 234px
	# against this 230px box in review — the _fits guard would (rightly)
	# fail a capture for a word that adds no information.
	var ocnt := int(o["count"])
	_sel_name.text = String(o["label"]) + ("  x%d" % ocnt if ocnt > 1 else "")
	_detail_note_lbl.text = "%s recipe" % String(r.get("station", "hand")).capitalize()
	for pl in _detail_props.get_children():
		pl.free()
	for line in _property_lines(int(o["id"])):
		_row_label(_detail_props, line, 0, 0, 16, TEXT_DIM, DET_W)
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
		host.size = Vector2(DET_W, 34)
		host.custom_minimum_size = Vector2(DET_W, 34)
		host.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var isw := TextureRect.new()
		isw.position = Vector2(2, 3)
		isw.size = Vector2(28, 28)
		isw.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		isw.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		isw.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		isw.mouse_filter = Control.MOUSE_FILTER_IGNORE
		isw.texture = _hud.icon_for(int(ids[0]))
		host.add_child(isw)
		var lbl := _row_label(host, mat_label, 40, 9, 16,
			TEXT_DIM if ok else RED, 216)
		var cnt := _row_label(host, "need %d" % need, 262, 9, 16, TEXT_DIM, 66)
		# QA: availability must be VISIBLE, not just readable at
		# close range — sufficient stock is green, missing is red.
		var have_lbl := _row_label(host, "have %d" % have, 330, 9, 16,
				GREEN if ok else RED, DET_W - 330, true)
		_detail_mats.add_child(host)
		_detail_rows.append({"host": host, "label": lbl, "count": cnt,
			"need": need, "have": have})
		y += 36
