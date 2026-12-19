class_name CraftPanel
extends Control
## Phase 1 hand-crafting browser (issue #31, Way B per Mike 12-19):
## recipe cards + NON-DESTRUCTIVE ingredient lines that only reference
## pack quantities — nothing is ever moved into an intermediate grid, so
## exiting can never strand or lose items (Codex fix 5). One Craft
## button per recipe card kills tool ambiguity by construction: every
## output is chosen explicitly, never by silent alphabetical pick.
## Visuals deliberately reuse the inventory panel's house style (veil
## color, #102232 panel, GOLD headings, 80px slot widgets, fit math,
## gold selection border) so it reads as one system, not a new skin.

const PANEL_SIZE := Vector2(852, 594)
const GOLD := Color("ffc15a")        # hud.GOLD
const PANEL_BG := Color("102232")    # InvPanel
const CARD_BG := Color("20384c")     # slot bg
const CARD_DIM := Color("17293c")
const VEIL_COLOR := Color("040e1e99")
const TEXT_DIM := Color("c2d5e6")    # hud hint color
const RED := Color("d06a6a")
const SLOT_BG := Color("2a455a")

var _hud = null               # GameHUD for icon_for; loose type avoids a preload cycle
var _inv: PlayerInventory = null
var _veil: ColorRect
var _panel: ColorRect
var _hint: Label
var _sel_name: Label
var _mats: Label
var _craft_btn: Button
var _cards: Array = []        # [{r, sw, cnt, name, state, sel, bg}]
var _sel := 0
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
	_hint = _caption("Click a recipe  Craft takes materials from your pack  C or Esc closes",
		32, 556, 17, TEXT_DIM, 700)
	var recipes := Recipes.hand_recipes()
	for i in recipes.size():
		var r: Dictionary = recipes[i]
		var o: Dictionary = r["output"]
		var card := Control.new()
		card.name = "Card_%s" % String(r["recipe"])
		card.position = Vector2(30 + (i % 4) * 206, 92 + (i / 4) * 124)
		card.size = Vector2(192, 112)
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		var bg := ColorRect.new()
		bg.size = card.size
		bg.color = CARD_BG
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(bg)
		var slot_bg := ColorRect.new()
		slot_bg.position = Vector2(10, 10)
		slot_bg.size = Vector2(72, 72)
		slot_bg.color = SLOT_BG
		slot_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(slot_bg)
		var sw := TextureRect.new()
		sw.position = Vector2(14, 14)
		sw.size = Vector2(64, 64)
		sw.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sw.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sw.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sw.texture = _hud.icon_for(int(o["id"]))
		card.add_child(sw)
		# Long names ("Wooden Pickaxe" is ~120px at 17) proved 92px too
		# narrow at capture review 12-18: name wraps under a full-width
		# line, state follows. Cards stay 192x112 — house grid pitch.
		var name_lbl := _card_label(card, String(o["label"]), 92, 12, 15, Color.WHITE, 92)
		name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_lbl.max_lines_visible = 2
		var state_lbl := _card_label(card, "", 92, 64, 13, TEXT_DIM, 92)
		state_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var cnt := _card_label(card, "x%d" % int(o["count"]) if int(o["count"]) > 1 else "",
			54, 62, 15, GOLD, 32)
		cnt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var sel := Panel.new()
		var sb := StyleBoxFlat.new()
		sb.draw_center = false
		sb.border_color = GOLD
		sb.set_border_width_all(2)
		sel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sel.add_theme_stylebox_override("panel", sb)
		sel.size = card.size          # zero-size Panel was invisible (capture review 12-18)
		sel.visible = false
		card.add_child(sel)
		var idx := i
		card.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				_select(idx))
		_panel.add_child(card)
		_cards.append({"r": r, "bg": bg, "sw": sw, "cnt": cnt, "name": name_lbl,
			"state": state_lbl, "sel": sel})
	# Detail strip — same bottom band the inventory uses for its hint.
	_sel_name = _caption("", 32, 490, 21, GOLD, 600)
	_mats = _caption("", 32, 520, 16, TEXT_DIM, 600)
	_craft_btn = Button.new()
	_craft_btn.name = "CraftButton"
	_craft_btn.text = "Craft"
	_craft_btn.position = Vector2(652, 488)
	_craft_btn.size = Vector2(170, 46)
	_craft_btn.focus_mode = Control.FOCUS_NONE
	_craft_btn.add_theme_font_size_override("font_size", 20)
	_craft_btn.pressed.connect(_do_craft)
	_panel.add_child(_craft_btn)


func _card_label(card: Control, text: String, x: int, y: int, font_size: int,
		tint: Color, width: int) -> Label:
	var label := Label.new()
	label.text = text
	label.position = Vector2(x, y)
	label.size = Vector2(width, font_size + 8)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(label)
	return label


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
		var ok := Crafting.can_craft(_inv, r)
		c["bg"].color = CARD_BG if (ok or creative) else CARD_DIM
		# Unready cards must read unready at a glance (capture review
		# 12-18: CARD_DIM alone was too subtle next to the gold border):
		# darken the whole card surface, not just the icon.
		if ok or creative:
			c["sw"].modulate = Color.WHITE
			c["name"].modulate = Color.WHITE
			c["bg"].color = CARD_BG
		else:
			c["sw"].modulate = Color(0.62, 0.66, 0.72, 1.0)
			c["name"].modulate = Color(0.75, 0.8, 0.87, 1.0)
			c["bg"].color = CARD_DIM
		c["sel"].visible = i == _sel
		var rows := Crafting.short_of(_inv, r)
		if creative:
			c["state"].text = "Creative - free"
			c["state"].add_theme_color_override("font_color", TEXT_DIM)
		elif ok:
			c["state"].text = "Ready"
			c["state"].add_theme_color_override("font_color", TEXT_DIM)
		else:
			var short: Array[String] = []
			for row in rows:
				if not bool(row["ok"]):
					short.append("%s x%d" % [row["label"], int(row["need"]) - int(row["have"])])
			c["state"].text = "Need " + ", ".join(short)
			c["state"].add_theme_color_override("font_color", RED)
	var sel_card: Dictionary = _cards[_sel]
	var r2: Dictionary = sel_card["r"]
	_sel_name.text = "%s  (x%d)" % [r2["output"]["label"], int(r2["output"]["count"])]
	var parts: Array[String] = []
	var any_short := false
	for row in Crafting.short_of(_inv, r2):
		if not bool(row["ok"]):
			any_short = true
		parts.append("%s x%d  (have %d)" % [row["label"], int(row["need"]), int(row["have"])])
	_mats.text = "Needs:  " + "   ·   ".join(parts)
	_mats.add_theme_color_override("font_color", RED if any_short else TEXT_DIM)
	# Button stays LIVE when unready but visibly dimmed: a click still
	# returns a refusal WITH a reason in the hint line, which explains
	# more than a disabled button that silently swallows input.
	var can := Crafting.can_craft(_inv, r2)
	_craft_btn.modulate = Color.WHITE if (can or creative) else Color(0.72, 0.75, 0.8, 1.0)
	if msg != "":
		_hint.text = msg
		_hint.add_theme_color_override("font_color", RED if bad else GOLD)
	elif not Crafting.can_craft(_inv, r2) and not creative:
		# A disabled Craft button must still explain itself: stale
		# "Crafted" text beside a now-unready card reads as a bug
		# (capture review 12-18).
		var short: Array[String] = []
		for row in Crafting.short_of(_inv, r2):
			if not bool(row["ok"]):
				short.append("%s x%d" % [row["label"], int(row["need"]) - int(row["have"])])
		_hint.text = "Need " + ", ".join(short)
		_hint.add_theme_color_override("font_color", RED)
	else:
		_hint.text = "Click a recipe  Craft takes materials from your pack  C or Esc closes"
		_hint.add_theme_color_override("font_color", TEXT_DIM)
