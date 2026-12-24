class_name GameHUD
extends CanvasLayer

## M4 playable HUD (task t_9d2d568c): crosshair + F3 debug readout + a
## translucent highlight box on the block the 5-block reach ray currently
## aims at (LMB break / RMB place target). Built entirely in code — no
## .tscn, no uid churn, and WorldRoot only spawns it when show_hud = true
## (every pinned gate driver leaves that false => zero pixel drift on the
## M2/M3 capture + movie pins).
##
## Headless contract (tests/play_test.gd asserts these): hud_state() ->
## Dictionary with fps>0 once _process has ticked, crosshair/mouse flags,
## player pos, region coords, loaded-region count and the streamer's
## worst-frame stat. F3 (real key event pushed through the input pipeline)
## toggles the debug panel.

const CROSS_HALF := 12        # crosshair arm half-length, px
const CROSS_THICK := 1
const DEBUG_UPDATE_EVERY := 6 # frames between debug text refreshes

var world: WorldRoot = null
var player = null             # CharacterBody3D with view_yaw/pitch (player.gd)
var _label: Label = null
@onready var _compass := preload("res://scripts/compass_strip.gd").new()
# Read once per frame. MiniMap processes after its parent and uses this same snapshot.
var waypoints: Array[Dictionary] = []
var tracked := ""
var _mode_label: Label = null  # M13j: game-mode indicator (top-right; "CREATIVE" when on)
var _mode_toast_t := 0.0       # seconds left on the toggle toast (0 = settled)
var _creative_shown := false   # last creative state pushed from WorldRoot
var _debug_on := false
var _fps := 0.0
var _frames := 0
var _highlight: MeshInstance3D = null
var _target := Vector3i(-9999, -9999, -9999)
var _target_n := Vector3i.ZERO  # M13k: normal of the aimed face (placement side)
var _hl_mat: StandardMaterial3D = null  # M13k: reach-highlight material (alpha dimmed while mining)
# M5a two-phase boot overlay (built in code; capture frames never see
# it: every capture battery runs its world fully drained, and the panel
# hides the tick boot_fill_done latches — see _update_loading).
var _load_panel: ColorRect = null
var _load_label: Label = null
var _loading := false
var _load_pct := 0
# ---- M10 (t_3fe67ef6): hotbar + inventory panel (built in code, house
# style; panel hidden at boot => pinned captures structurally untouched).
var _inv: PlayerInventory = null
var _craft: CraftPanel = null   # issue #31 hand-crafting browser (modal, exclusive with inventory)
var _hot_root: Control = null
var _hot_slots: Array[Dictionary] = []     # {bg:ColorRect, sw:ColorRect, lbl:Label, sel:ColorRect}
var _panel: ColorRect = null
var _panel_slots: Array[Dictionary] = []   # same shape, indices 0..35 (0..8 hotbar mirror)
var _furnace: CanvasLayer
var _station: CanvasLayer
var _inv_open := false
var _bag_pointer := Vector2.ZERO
var _drag_slot := -1
var _drag_stack: Dictionary = {}
var _drop_hint: Label
var _held_stack: Dictionary = {}  # the "cursor stack" while panel is open


## Call BEFORE add_child (WorldRoot._ready pattern, like player.external_drive).
func setup(w: WorldRoot, p) -> void:
	world = w
	player = p


func _ready() -> void:
	layer = 10
	var root := Control.new()
	root.name = "Root2D"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	# crosshair: two 1-px bars dead center (screen center == camera ray,
	# which is exactly what the highlight/edit raycast uses).
	for spec in [[CROSS_HALF, CROSS_THICK], [CROSS_THICK, CROSS_HALF]]:
		var bar := ColorRect.new()
		bar.color = Color(1, 1, 1, 0.85)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.anchor_left = 0.5
		bar.anchor_right = 0.5
		bar.anchor_top = 0.5
		bar.anchor_bottom = 0.5
		var hw := float(spec[0])
		var hh := float(spec[1])
		bar.offset_left = -hw
		bar.offset_top = -hh
		bar.offset_right = hw
		bar.offset_bottom = hh
		bar.name = "CrosshairBar"  # 11-21 (Mike): hide while the translucent
		root.add_child(bar)      # inventory panel is up — crosshair bled through
	_label = Label.new()
	_label.name = "DebugLabel"
	_label.position = Vector2(14, HUDScale.status_top(get_viewport().get_visible_rect().size) + 56)
	_label.add_theme_color_override("font_color", Color(1.0, 1.0, 0.85, 0.95))
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.visible = false
	root.add_child(_label)
	_compass.name = "TopCompass"
	root.add_child(_compass)
	_compass.layout(get_viewport().get_visible_rect().size, 0)
	# M13j (Mike 11-24: "I did not see any toggle or any notification that it
	# was enabled or disabled"): G flips creative mode, which makes every block
	# break on one click — but with no on-screen tell it looked like a bug. A
	# top-right indicator shows the live mode; set_creative_state() also fires a
	# 2 s "Creative mode ON/OFF" toast on every toggle so the change is obvious.
	_mode_label = Label.new()
	_mode_label.name = "ModeLabel"
	_mode_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mode_label.anchor_left = 1.0
	_mode_label.anchor_right = 1.0
	_mode_label.anchor_top = 0.0
	_mode_label.anchor_bottom = 0.0
	_mode_label.offset_left = -260.0
	_mode_label.offset_right = -14.0
	_mode_label.offset_top = 12.0
	_mode_label.offset_bottom = 40.0
	_mode_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_mode_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mode_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.25, 0.98))
	_mode_label.add_theme_font_size_override("font_size", 17)
	_mode_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_mode_label.add_theme_constant_override("shadow_offset_x", 1)
	_mode_label.add_theme_constant_override("shadow_offset_y", 1)
	_mode_label.visible = false
	root.add_child(_mode_label)
	# M5a: dim veil + centred progress label while the boot ring streams.
	_load_panel = ColorRect.new()
	_load_panel.name = "BootVeil"
	_load_panel.color = Color(0.06, 0.07, 0.10, 0.62)
	_load_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_load_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_load_panel.visible = false
	root.add_child(_load_panel)
	_load_label = Label.new()
	_load_label.name = "BootProgress"
	_load_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_load_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_load_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_load_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_load_label.add_theme_color_override("font_color", Color(0.92, 0.94, 1.0, 0.95))
	_load_label.add_theme_font_size_override("font_size", 26)
	_load_label.text = "Generating world... 0%"
	_load_panel.add_child(_load_label)
	# M13k (Mike 11-24): highlight ONLY the aimed face, not the whole block — a
	# full-block box made it ambiguous which side a placed block lands on. A 1x1
	# quad sits on the face the reach ray enters; placement already targets
	# b+normal (world_root _apply_ray_edit), so the quad shows exactly where the
	# new block attaches. Depth-test on, unshaded alpha, cull_disabled.
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(1.0, 1.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.7, 0.85, 1.0, 0.2)  # M13k: filled face quad, translucent so the crack reads through
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.material = mat
	_hl_mat = mat
	_highlight = MeshInstance3D.new()
	_highlight.name = "ReachHighlight"
	_highlight.mesh = mesh
	_highlight.visible = false
	if world != null:
		world.add_child(_highlight)
	else:
		add_child(_highlight)


## M10: WorldRoot calls this right after setup()/add_child() when (and
## only when) an inventory exists — gates never attach one, so all M10
# widgets are structurally absent from every pinned path.
func attach_inventory(inv: PlayerInventory) -> void:
	_inv = inv
	_inv.drops_loaded.connect(_restore_drops)
	_restore_drops()
	_build_hotbar()
	_build_panel()
	_refresh_hotbar()
	# RDP/window resize (12-18, Mike): the hotbar centers itself once at build
	# time; when the window later settles to a different size (remote desktop
	# rescales the session AFTER launch), the bar sits off-center. Rebuild on
	# viewport size change so centering math always sees the live rect.
	var vp := get_viewport()
	get_window().focus_exited.connect(_cancel_drag)
	if vp != null and not vp.is_connected("size_changed", _on_vp_resized):
		vp.connect("size_changed", _on_vp_resized)
	# Issue #31: crafting browser lives on the same inventory handle.
	if _craft == null:
		_craft = CraftPanel.new()
		add_child(_craft)
	_craft.attach(self, inv)


func _on_vp_resized() -> void:
	refresh_scale()
	_fit_panel()
	if _craft != null:
		_craft.fit()


func refresh_scale() -> void:
	if world and player:
		_update_top_hud()
	else:
		_compass.layout(get_viewport().get_visible_rect().size, 0)
	if world and world._living:
		world._living.hud.layout()
	var chart = get_node_or_null("MiniMap")
	if chart: chart.layout()
	if not _hot_root: return
	_hot_root.hide()
	remove_child(_hot_root)
	_hot_root.queue_free()
	_hot_slots.clear()
	_build_hotbar()
	_hot_root.visible = _station == null and not _inv_open and not (_craft and _craft.is_open())
	_refresh_hotbar()


func _slot_widget(parent: Control, pos: Vector2, size: float) -> Dictionary:
	var bg := ColorRect.new()
	bg.position = pos
	bg.size = Vector2(size, size)
	bg.color = Color(0.08, 0.08, 0.10, 0.72)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(bg)
	var sw := TextureRect.new()  # M11-pull-forward 11-21 (Mike: "just colored
	# blocks"): slot art is the atlas tile itself via AtlasTexture region —
	# same pixels the world mesher renders, zero second art path.
	sw.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sw.stretch_mode = TextureRect.STRETCH_SCALE
	sw.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sw.position = pos + Vector2(size * 0.14, size * 0.14)
	sw.size = Vector2(size * 0.72, size * 0.72)
	sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(sw)
	var lbl := Label.new()  # stack count (hide at 1, MC style). Right/bottom
	# insets 4px: at SLOT=48 the old x=0..S-2 box let two-digit counts
	# ("20") bleed past the slot border (Mike's screenshot ruling 11-21).
	lbl.position = pos + Vector2(0, size * 0.50)
	lbl.size = Vector2(size - 4.0, size * 0.5 - 4.0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", Color(1, 1, 1, 0.95))
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	lbl.add_theme_constant_override("outline_size", 3)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(lbl)
	# M11-pull-forward 11-21 (Mike's screenshot): the old two 2px bars sat
	# top-left/bottom-right at different insets -> the "underline too long /
	# too short" look. One Panel with a 2px StyleBoxFlat border frames the
	# whole slot symmetrically.
	var sel := Panel.new()
	sel.position = pos - Vector2(2, 2)
	sel.size = Vector2(size + 4, size + 4)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.set_border_width_all(2)
	sb.border_color = Color(1, 1, 1, 0.95)
	sel.add_theme_stylebox_override("panel", sb)
	sel.visible = false
	sel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(sel)
	return {"bg": bg, "sw": sw, "lbl": lbl, "sel": sel}


const HUDScale = preload("res://scripts/hud_scale.gd")

func _build_hotbar() -> void:
	_hot_root = Control.new()
	_hot_root.name = "Hotbar"
	_hot_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hot_root)
	var vp := get_viewport().get_visible_rect().size
	var width := HUDScale.hotbar_width(vp)
	var s := width / HUDScale.BAR_WIDTH
	_hot_root.position = Vector2((vp.x - width) * .5, vp.y - 60 * s)
	_hot_root.size = Vector2(HUDScale.BAR_WIDTH, 48)
	_hot_root.scale = Vector2.ONE * s
	for i in 9:
		_hot_slots.append(_slot_widget(_hot_root, Vector2(i * 52, 0), 48))


var touch_ui := OS.has_feature("android") or "--touch" in OS.get_cmdline_user_args()
var _quick: Button
var _equip: Button
var _discard: Button
var _all_items: Button
var _reset_pick: Button
var _veil: ColorRect
var _heading: Label
var _hint: Label
var _hover: Label
var _cursor: Dictionary
var _groups := {}
var _tabs := {}
var _category := "Terrain"
var _search:LineEdit
var _page:=0
var _browsing:=false
var _results:=[]
var _next_page:Button
var _prev_page:Button
var _page_info:Label
var _collection:OptionButton
const COLLECTIONS=['All items','Architecture','Interiors','Nature','Adventure','Masonry']

func _visible_ids() -> Array:
	if not _browsing: return _groups[_category]
	return _results.slice(_page*27,_page*27+27)

func _browse(query:String) -> void:
	_browsing=true
	_results.clear()
	var term:=query.strip_edges().to_lower()
	for id in Items.common_ids():
		if _collection.selected>0 and floori(id/100.0)!=7+_collection.selected: continue
		var aliases: String = preload("res://scripts/craft_groups.gd").TRAVEL.get(id, "")
		if term=='' or term in PlayerInventory.item_name(id).replace('_',' ').to_lower() or term in aliases:
			_results.append(id)
	for tab in _tabs.values(): PanelTheme.skin(tab,false)
	_set_page(0)

func _set_page(index:int) -> void:
	var pages:=maxi(1,ceili(_results.size()/27.0))
	_page=clampi(index,0,pages-1)
	_prev_page.disabled=_page==0
	_next_page.disabled=_page+1>=pages
	_page_info.text='%d items    %d / %d'%[_results.size(),_page+1,pages]
	_refresh_panel()

var _was_captured := false
const PanelTheme = preload("res://scripts/panel_style.gd")
const GOLD := PanelTheme.GOLD

func _caption(text: String, x: int, y: int, font_size: int, tint := Color.WHITE) -> Label:
	var label := Label.new()
	label.text = text
	label.position = Vector2(x,y)
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",tint)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(label)
	return label

func _fit_panel() -> void:
	var viewport := get_viewport().get_visible_rect().size
	var factor := minf(viewport.x/970, viewport.y/700)
	if touch_ui: factor = minf(viewport.x/868,viewport.y/450)
	_panel.scale = Vector2.ONE * factor
	_panel.position = (viewport - _panel.size * factor) * .5
	_veil.size = viewport

func _build_panel() -> void:
	_veil = ColorRect.new()
	_veil.color = PanelTheme.VEIL
	_veil.z_index = 4
	_veil.hide()
	add_child(_veil)
	_panel = ColorRect.new()
	_panel.name = "InvPanel"
	_panel.color = PanelTheme.BASE
	_panel.size = Vector2(852,444 if touch_ui else 594)
	_panel.hide()
	_panel.z_index = 5
	add_child(_panel)
	_fit_panel()
	PanelTheme.frame(_panel)
	_heading = _caption("Inventory",28,13,31,PanelTheme.IVORY)
	var craft := PanelTheme.nav(_panel,"",_toggle_craft,410,146,"CraftButton")
	var key_label := _caption(PanelTheme.shortcut("craft","Crafting"),410,23,16,PanelTheme.IVORY)
	key_label.name = "CraftHint"
	key_label.size.x = craft.size.x
	key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	PanelTheme.nav(_panel,PanelTheme.shortcut("character","Character"),_to_character,565,145,"CharacterButton")
	PanelTheme.nav(_panel,"Esc   Close",_close_inv,719,106,"CloseButton")
	_hover = _caption("",162,400,17,PanelTheme.IVORY)
	_hover.size.x = 550
	_hover.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint = _caption("",34,564,16,PanelTheme.SOFT)
	_drop_hint = _caption("",34,537,19,GOLD)
	if not touch_ui:
		_caption("HOTBAR",32,400,17,GOLD)
		_caption("1 - 9",768,400,17,Color("a4bcd1"))
	for r in 4:
		for c in 9:
			var idx := r*9+c+9 if r < 3 else c
			var pos := Vector2(34+c*88,133+r*88 if r < 3 else 435)
			if touch_ui: pos = Vector2(26+c*68,124+r*63 if r < 3 else 323)
			var w := _slot_widget(_panel,pos,58 if touch_ui else 80)
			w.bg.color = Color("1b3039") if r < 3 else Color("28474d")
			w.lbl.add_theme_font_size_override("font_size",19)
			w.sel.get_theme_stylebox("panel").border_color = GOLD
			w.map = idx
			_panel_slots.append(w)
	# These four legacy slots can contain overflow from pickups.
	for a in 4:
		var pos := Vector2(608+a*53,74)
		if touch_ui: pos = Vector2(670+(a%2)*74,124+floori(a/2.0)*66)
		var w := _slot_widget(_panel,pos,58 if touch_ui else 46)
		w.map = 36+a
		_panel_slots.append(w)
	_caption("",235,21,19,GOLD).name = "Wallet"
	_caption("BACKPACK",34,86,16,GOLD).name = "Bag"
	var sort_bag := PanelTheme.nav(_panel,"Sort by Type",_sort_bag,145,146,"SortBag")
	sort_bag.position.y = 67 if touch_ui else 78
	sort_bag.size.y = 50 if touch_ui else 38
	if not touch_ui: sort_bag.tooltip_text = "Combine stacks and sort backpack and reserve. Keep hotbar slots."
	_caption("RESERVE",520,86,16,PanelTheme.SOFT).name = "Reserve"
	_groups = {"Terrain": [],"Building": [],"Shapes": [],"Fittings": [],"Trades": [],"Gear": [],"Castle": [],"Village": [],"Plants": [],"Tools": [],"Armor": [],"Supplies": [],"Food": []}
	for id in range(1, Blocks.COUNT):
		var group := "Terrain"
		if (id >= Blocks.Id.PLANKS and id < Blocks.Id.COAL_ORE) or id >= Blocks.Id.LOG_WALL: group = "Building"
		elif id >= Blocks.Id.LOG and id < Blocks.Id.PLANKS: group = "Plants"
		_groups[group].append(id)
	for id in Items.common_ids():
		if Items.is_block(id): continue
		if id>=800 and id<1280:
			var bucket:String=COLLECTIONS[floori(id/100.0)-7]+str(floori((id%100)/27.0))
			if not _groups.has(bucket): _groups[bucket]=[]
			_groups[bucket].append(id)
			continue
		if id == 735: # Hanging Lantern: keep the 27-slot Shapes tab for building pieces.
			_groups.Fittings.append(id)
			continue
		if id in range(700,735):
			_groups.Shapes.append(id)
			continue
		if id in [637,639]: # Metal workshop goods.
			_groups.Trades.append(id)
			continue
		match Items.category(id):
			"tool","weapon","placeable": _groups.Tools.append(id)
			"armor": _groups.Armor.append(id)
			"building": _groups.Building.append(id)
			"fitting": _groups.Fittings.append(id)
			"trade": _groups.Trades.append(id)
			"gear": _groups.Gear.append(id)
			"castle": _groups.Castle.append(id)
			"village": _groups.Village.append(id)
			"food": _groups.Food.append(id)
			_: _groups.Supplies.append(id)
	_search=LineEdit.new()
	_search.placeholder_text='Search all items'
	_search.position=Vector2(187,17)
	_search.size=Vector2(208,36)
	_search.clear_button_enabled=true
	_search.text_changed.connect(func(text:String): _collection.select(0); _browse(text))
	_search.focus_entered.connect(func(): _collection.select(0); _browse(_search.text))
	_panel.add_child(_search)
	_collection=OptionButton.new()
	_collection.allow_reselect=true
	for title in COLLECTIONS: _collection.add_item(title)
	_collection.position=Vector2(32,544)
	_collection.size=Vector2(184,34)
	_collection.item_selected.connect(func(_i:int): _search.text=''; _browse(''))
	_collection.focus_mode=Control.FOCUS_NONE
	_panel.add_child(_collection)
	_prev_page=Button.new()
	_next_page=Button.new()
	for btn in [_prev_page,_next_page]:
		btn.position=Vector2(545 if btn==_prev_page else 746,544)
		btn.size=Vector2(76,34)
		btn.text='Prev' if btn==_prev_page else 'Next'
		btn.focus_mode=Control.FOCUS_NONE
		_panel.add_child(btn)
		PanelTheme.skin(btn,false)
	_prev_page.pressed.connect(func(): _set_page(_page-1))
	_next_page.pressed.connect(func(): _set_page(_page+1))
	_page_info=_caption('',622,551,14,PanelTheme.IVORY)
	_page_info.size.x=122
	_page_info.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	for group in _groups:
		if _tabs.size()>=13: break
		var b := Button.new()
		b.position = Vector2(28 + _tabs.size()*62,76)
		b.size = Vector2(61,42)
		b.text = group
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size",12)
		b.pressed.connect(_choose_group.bind(group))
		_panel.add_child(b)
		_tabs[group] = b
	_cursor = _slot_widget(_panel,Vector2.ZERO,62)
	_cursor.bg.hide()
	_cursor.lbl.add_theme_font_size_override("font_size",18)
	_cursor.sw.z_index = 2
	_cursor.lbl.z_index = 3

	if touch_ui: _touch_layout()

func _touch_layout() -> void:
	# Keep the upper-right corner clear for the gameplay overlay's Back button.
	var x := 410
	for tag in ["CraftButton","CharacterButton","CloseButton"]:
		var button := _panel.get_node(tag) as Button
		button.position = Vector2(x,10)
		button.size = Vector2(112,49)
		button.text = "Crafting" if tag == "CraftButton" else tag.trim_suffix("Button")
		x += 118
	_panel.get_node("CraftHint").hide()
	_panel.get_node("Reserve").position.x = 670
	_hover.position = Vector2(160,84)
	_hover.size.x = 456
	_hint.position = Vector2(26,402)
	_search.position.y = 10
	_search.size.y = 49
	for tab in _tabs.values():
		tab.position.y = 68
		tab.size.y = 48
	for button in [_collection,_prev_page,_next_page]:
		button.position.y = 389
		button.size.y = 48
	_page_info.position.y = 404
	_all_items = PanelTheme.nav(_panel,"Browse all",_browse_all,656,162,"BrowseAll")
	_reset_pick = PanelTheme.nav(_panel,"Reset slot",_inv.reset_pick,656,162,"ResetPick")
	_all_items.position.y = 124
	_reset_pick.position.y = 323
	_all_items.size.y = 58
	_reset_pick.size.y = 58
	_quick = PanelTheme.nav(_panel,"Quick move",_quick_move,656,162,"QuickMove")
	_equip = PanelTheme.nav(_panel,"Equip",_equip_stack,656,162,"Equip")
	_discard = PanelTheme.nav(_panel,"Drop one",_drop_one,656,162,"DropOne")
	for button in [_quick,_equip,_discard]: button.size.y = 50
	_quick.position.y = 270
	_equip.position.y = 329
	_discard.position.y = 388

func _browse_all() -> void:
	_search.release_focus()
	_search.text = ""
	_collection.select(0)
	_browse("")

func _selected_stack() -> bool:
	return _inv_open and not _inv.is_creative() and _drag_slot >= 0 and _inv._slots[_drag_slot] == _drag_stack

func _sort_bag() -> void:
	if not _inv_open or _inv.is_creative(): return
	if not _held_stack.is_empty() or (_drag_slot >= 0 and not touch_ui):
		_hint.text = "Place the held stack before sorting."
		return
	_cancel_drag()
	var ok := preload("res://scripts/inventory_sort.gd").bag(_inv,true)
	_refresh_panel()
	_hint.text = "Sorted by type. Hotbar unchanged." if ok else "Cannot sort this backpack."
	preload("res://scripts/play_audio.gd").emit(self,"ui.confirm" if ok else "ui.error")

func _quick_move() -> void:
	if not _selected_stack(): return
	var targets := range(9,36) if _drag_slot < 9 else range(9)
	var dest := -1
	for index in targets:
		var stack := _inv._slots[index]
		if stack.is_empty():
			if dest == -1: dest = index
		elif PlayerInventory.can_merge(stack, _drag_stack) and stack.count + _drag_stack.count <= PlayerInventory.MAX_STACK:
			dest = index
			break
	if dest == -1:
		_hint.text = "Not enough room. Tap a slot to swap instead."
		return
	_move_stack(_drag_slot,dest)
	_hint.text = "Moved to hotbar." if dest < 9 else "Moved to backpack."
	_cancel_drag()
	_refresh_panel()

func _equip_stack() -> void:
	if not _selected_stack(): return
	var id := int(_drag_stack.id)
	if _inv.wear(_inv.gear_slot(id),id,_drag_slot):
		_hint.text = "Equipped: " + PlayerInventory.item_name(id).capitalize()
		_cancel_drag()
		_refresh_panel()
	else:
		_hint.text = "Cannot equip this item. Check gear and pack space."

func _drop_one() -> void:
	if not _selected_stack(): return
	var index := _drag_slot
	_cancel_drag()
	_toss(index,false)
	_refresh_panel()

func _choose_group(group: String) -> void:
	_category = group
	_search.release_focus()
	_search.text=''
	_collection.select(0)
	_browsing=false
	_page_info.text=group
	_prev_page.disabled=true
	_next_page.disabled=true
	for key in _tabs:
		PanelTheme.skin(_tabs[key],key == group)
	_refresh_panel()

func _hover_item() -> void:
	var pos := _panel.get_global_transform().affine_inverse() * _bag_pointer
	_cursor.sw.position = pos + Vector2(9,9)
	_cursor.lbl.position = pos + Vector2(0,31)
	var idx := _panel_slot_at(_bag_pointer)
	if touch_ui and not _inv.is_creative(): idx = _drag_slot
	var id := 0
	if idx >= 0:
		if idx < 9: id = _inv.hotbar_display()[idx].id
		elif _inv.is_creative():
			if idx-9 < _visible_ids().size(): id = _visible_ids()[idx-9]
		elif idx < 36: id = _inv.grid_display()[idx-9].id
		else: id = _inv.armor_display()[idx-36].id
	_hover.text = PlayerInventory.item_name(id).capitalize() if id > 0 else ""
	if id > 0 and _inv.gear_slot(id) != "":
		var rank := PlayerInventory.tier(id)
		_hover.text += "  /  "+PlayerInventory.TIERS[rank]
		_hover.add_theme_color_override("font_color",Color(PlayerInventory.TINT[rank]))
	else:
		_hover.remove_theme_color_override("font_color")



func _inv_paint_slot(w: Dictionary, entry: Dictionary, selected: bool) -> void:
	var id := int(entry.get("id", 0))
	var n := int(entry.get("count", 0))
	if id > 0 and n > 0:
		(w["sw"] as TextureRect).texture = _tile_tex(id)
		(w["lbl"] as Label).text = str(n) if n > 1 else ""
	else:
		(w["sw"] as TextureRect).texture = null
		(w["lbl"] as Label).text = ""
	(w["sel"] as Panel).visible = selected


# Atlas-tile art for slot widgets: one AtlasTexture region per block id over
# the SHARED atlas ImageTexture (mesher's own texture() — no second art path).
var _tile_tex_cache: Dictionary = {}

func _tile_tex(id: int) -> Texture2D:
	if not _tile_tex_cache.has(id):
		var tex: Texture2D = null
		if id >= Blocks.COUNT and Items.exists(id):
			tex = Items.icon(id)  # M13l: non-block item icon (null if none authored)
		elif id == Blocks.Id.WATER:
			var water := Image.create(16,16,false,Image.FORMAT_RGBA8)
			water.fill(Color("2584be"))
			for y in [2,6,10,14]:
				water.fill_rect(Rect2i((y*3)%11,y,5,1),Color("7fdef7"))
				water.fill_rect(Rect2i(y%9,y-1,7,1),Color("36abdc"))
			tex = ImageTexture.create_from_image(water)
		elif Blocks.is_plant(id):
			var plant := AtlasTexture.new()
			plant.atlas = TexturesPlants.texture()
			var size := TexturesPlants.TILE
			plant.region = Rect2(TexturesPlants.col_of(id)*size,0,size,size)
			if id == Blocks.Id.SAPLING: plant.region = Rect2(6,0,size-12,size)
			plant.filter_clip = true
			tex = plant
		elif id == Blocks.Id.LEAF:
			tex = TexturesPBR.foliage_tex()
		elif id == Blocks.Id.GLASS:
			tex = TexturesPBR.glass_tex()
		elif TexturesPBR.FACES_PBR.has(id):
			var block_icon := AtlasTexture.new()
			block_icon.atlas = TexturesPBR.albedo_tex()
			block_icon.region = TexturesPBR.face_rect(id,0 if id == Blocks.Id.HEWN_OAK else 2,true)
			block_icon.filter_clip = true
			tex = block_icon
		else:
			var at := AtlasTexture.new()
			at.atlas = TexturesAtlas.texture()
			at.region = Rect2(float(id * TexturesAtlas.TILE), 0.0,
				float(TexturesAtlas.TILE), float(TexturesAtlas.TILE))
			at.filter_clip = CanvasItem.TEXTURE_FILTER_NEAREST
			tex = at
		_tile_tex_cache[id] = tex
	return _tile_tex_cache[id]


## Public icon accessor for the craft panel (same atlas/item-icon path
## as the inventory — one art pipeline, no parallel render).
func icon_for(id: int) -> Texture2D:
	return _tile_tex(id)


func _refresh_hotbar() -> void:
	if _inv == null or _hot_slots.is_empty():
		return
	var disp := _inv.hotbar_display()
	var sel := _inv.selected_index()
	# The active hand is a visual shortcut, not a second draggable stack.
	if not _inv_open and disp[sel].id==0 and _inv.active_item()>0:
		disp[sel]={id=_inv.active_item(),count=1}
	for i in 9:
		_inv_paint_slot(_hot_slots[i], disp[i], i == sel)


func _refresh_panel() -> void:
	if _inv == null or _panel_slots.is_empty(): return
	_panel.get_node("Wallet").text = "%d gold" % _inv.gold
	_panel.get_node("Wallet").visible = not _inv.is_creative()
	var creative := _inv.is_creative()
	var grid := _inv.grid_display()
	var hot := _inv.hotbar_display()
	var armor := _inv.armor_display()
	var ids: Array = _visible_ids()
	for w in _panel_slots:
		var idx: int = w.map
		if idx < 9:
			_inv_paint_slot(w,hot[idx],idx == _inv.selected_index())
		elif idx < 36:
			var entry: Dictionary = grid[idx-9]
			if creative:
				entry = {"id":ids[idx-9],"count":1} if idx-9 < ids.size() else {}
			_inv_paint_slot(w,entry,false)
		else:
			for part in ["bg","sw","lbl"]: w[part].visible = not creative
			_inv_paint_slot(w,armor[idx-36],false)
		if touch_ui:
			w.sel.visible = idx == _drag_slot if not creative else idx == _inv.selected_index()
	if touch_ui:
		var active := _selected_stack()
		_quick.disabled = not active
		_discard.disabled = not active
		_equip.disabled = not active or _inv.gear_slot(_drag_stack.id).is_empty()
		return
	_inv_paint_slot(_cursor, _drag_stack if _drag_slot >= 0 else _held_stack, false)

func is_inventory_open() -> bool:
	return _inv_open

func _unhandled_input(ev: InputEvent) -> void:
	if not ev is InputEventKey or not ev.pressed or ev.echo: return
	if ev.keycode == Bindings.key("debug"):
		toggle_debug()
	elif _inv != null and ev.keycode == Bindings.key("inventory"):
		_toggle_inv()
	elif _inv != null and ev.keycode == Bindings.key("craft"):
		_toggle_craft()
	else:
		return
	get_viewport().set_input_as_handled()

func _input(ev: InputEvent) -> void:
	if _station != null:
		if ev is InputEventKey:
			if ev.pressed and not ev.echo and ev.keycode == KEY_ESCAPE:
				_close_station()
			get_viewport().set_input_as_handled()
		return
	if _craft != null and _craft.is_open():
		# Codex QA 12-19 bugs 1+2: _input runs BEFORE the GUI pass, and
		# this branch used to claim every keystroke and wheel notch in
		# the session — the filter LineEdit never saw "pick" (typing a
		# 'c' closed the panel instead), and the recipe ScrollContainer
		# could never scroll (scroll_vertical pinned at 0). Ownership is
		# now explicit:
		#   typing in the filter  -> LineEdit owns the keys; we take only
		#       Esc/Enter to drop focus (a second Esc then closes panel)
		#   not typing            -> we take only the toggle keys
		#   wheel                 -> not claimed here at all: the
		#       ScrollContainer consumes it in the GUI pass when the
		#       cursor is over the list, and the modal veil eats it
		#       everywhere else, so it can never leak into the hotbar
		if ev is InputEventKey:
			if _craft.is_typing():
				if ev.pressed and not ev.echo \
						and ev.keycode in [KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER]:
					_craft.release_typing()
					get_viewport().set_input_as_handled()
				return
			if ev.pressed and not ev.echo:
				if ev.keycode in [KEY_ESCAPE,Bindings.key("craft")]:
					_close_craft()
				elif ev.keycode == Bindings.key("character"):
					_to_character()
				elif ev.keycode == Bindings.key("inventory"):
					_close_craft()
					_toggle_inv()
				elif ev.is_action_pressed("ui_focus_next"):
					_craft.journal_button.grab_focus()
			if ev.is_action("ui_accept") and _craft.journal_button.has_focus():
				return
			get_viewport().set_input_as_handled()
			return
		# Clicks flow through to the panel's own controls (cards + button).
		return
	if not _inv_open: return
	if ev is InputEventMouse: _bag_pointer = ev.position
	if ev is InputEventKey and _search.has_focus():
		if ev.pressed and ev.keycode in [KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER]:
			_search.release_focus()
			get_viewport().set_input_as_handled()
		return
	if ev is InputEventKey:
		if ev.pressed and not ev.echo:
			if ev.keycode in [KEY_ESCAPE,Bindings.key("inventory")]:
				_close_inv()
			elif ev.keycode == Bindings.key("craft"):
				_toggle_craft()
			elif ev.keycode == Bindings.key("character"):
				_to_character()
			elif ev.keycode == Bindings.key("guard"):
				# The shield key doubles as Drop only inside the Survival bag.
				_toss(_panel_slot_at(_bag_pointer), ev.shift_pressed)
			elif ev.keycode >= KEY_1 and ev.keycode <= KEY_9:
				_inv.select_slot(ev.keycode-KEY_1)
				_refresh_panel()
			else:
				# WASD etc. fall through untouched; gameplay movement is
				# gated by the inventory_open flag, not by swallowing
				# every key here (that only starves the GUI).
				return
		get_viewport().set_input_as_handled()
		return
	if not ev is InputEventMouseButton: return
	if touch_ui and not _inv.is_creative():
		if not ev.pressed or ev.button_index != MOUSE_BUTTON_LEFT: return
		var target := _panel_slot_at(ev.position)
		if target < 0: return
		if _drag_slot >= 0:
			if _selected_stack() and target != _drag_slot: _move_stack(_drag_slot,target)
			_cancel_drag()
		elif not _inv._slots[target].is_empty():
			_drag_slot = target
			_drag_stack = _inv._slots[target].duplicate()
		if target < 9: _inv.select_slot(target)
		_hint.text = "Tap a destination or tap the stack again to cancel." if _drag_slot >= 0 else "Tap a stack to move it. The bottom row is your hotbar."
		_refresh_panel()
		get_viewport().set_input_as_handled()
		return
	if _drag_slot >= 0:
		if ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed:
			_finish_drag(ev.position)
		get_viewport().set_input_as_handled()
		return
	if not ev.pressed: return
	if ev.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		_inv.cycle_slot(-1 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
		_refresh_panel()
		get_viewport().set_input_as_handled()
		return
	if ev.button_index not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]: return
	var idx := _panel_slot_at(ev.position)
	if idx < 0: return # The veil eats outside clicks. Allow category buttons through.
	var right: bool = ev.button_index == MOUSE_BUTTON_RIGHT
	if _inv.is_creative():
		if idx < 9:
			_inv.select_slot(idx)
			if right: _inv.reset_pick()
		elif idx-9 < _visible_ids().size():
					_inv.pick(_visible_ids()[idx-9])
	elif not right and _held_stack.is_empty() and not _inv._slots[idx].is_empty():
		_drag_slot = idx
		_drag_stack = _inv._slots[idx].duplicate()
	else:
		_held_stack = _inv.op_slot(idx,_held_stack,int(right))
	_refresh_panel()
	_refresh_hotbar()
	get_viewport().set_input_as_handled()

func _cancel_drag() -> void:
	_drag_slot = -1
	_drag_stack = {}
	_inv_paint_slot(_cursor, _held_stack, false)

func _finish_drag(point: Vector2) -> void:
	var source := _drag_slot
	var unchanged := _drag_stack == _inv._slots[source]
	_cancel_drag()
	if not unchanged or _inv.is_creative() or not get_viewport().get_visible_rect().has_point(point): return
	if not _panel.get_global_rect().has_point(point):
		_toss(source, true)
		return
	var dest := _panel_slot_at(point)
	if dest < 0: return
	_move_stack(source,dest)
	_refresh_panel()
	_refresh_hotbar()

func _move_stack(source: int, dest: int) -> void:
	_held_stack = _inv.op_slot(source, {}, 0)
	if dest != source:
		var remainder := _inv.op_slot(dest, _held_stack, 0)
		_held_stack = _inv.op_slot(source, remainder, 0)

func _toss(index: int, whole: bool) -> void:
	if _drag_slot >= 0 or get_tree().paused or not _panel.is_visible_in_tree(): return
	if not _inv_open or _inv.is_creative() or not _held_stack.is_empty(): return
	if world == null or player == null or not world._inv_loaded or not player.inventory_open: return
	if index < 0 or index >= PlayerInventory.TOTAL_SLOTS: return
	var stack: Dictionary = _inv._slots[index]
	if stack.is_empty(): return
	var start: Vector3 = player.global_position + Vector3.UP * .35
	var forward: Vector3 = -player.global_basis.z.slide(Vector3.UP).normalized()
	var distance := minf(2.5, world.drop_surface(start, forward, 2.5)) - .25
	var target := start + forward * distance
	if distance < .3 or not is_finite(world.drop_surface(target, Vector3.DOWN, 4.0)):
		_hint.text = "No safe landing. Face open ground to drop items."
		return
	var row := _inv.release_stack(index, whole, target)
	if row.is_empty(): return
	var drop := ItemDrop.new()
	drop.setup_toss(row, start)
	world.add_child(drop)
	world._drops.append(drop)
	_refresh_panel()
	_refresh_hotbar()

func _restore_drops() -> void:
	if world == null: return
	for drop in world._drops.duplicate():
		if is_instance_valid(drop) and not drop.record.is_empty():
			world._drops.erase(drop)
			drop.queue_free()
	for row in _inv.ground_stacks:
		var drop := ItemDrop.new()
		drop.setup_toss(row, Vector3(row.x,row.y,row.z))
		world.add_child(drop)
		world._drops.append(drop)

func held_total() -> int:
	return int(_held_stack.get("count",0))

func _to_character(journal := false) -> void:
	if world == null or not is_instance_valid(world._living): return
	if _inv_open: _close_inv()
	if _inv_open: return
	if _craft.is_open():
		_was_captured = false # Transfer directly without recapturing between panels.
		_close_craft()
	var live = world._living
	live.open_character()
	if journal and live.has_node("CharacterSheet"):
		live.get_node("CharacterSheet").change_tab("Journal")

func _toggle_inv() -> void:
	if _station != null: return
	if _inv_open:
		_close_inv()
		return
	_inv_open = true
	_bag_pointer = get_viewport().get_mouse_position()
	preload("res://scripts/play_audio.gd").emit(self, "ui.inventory")
	_veil.show()
	_panel.show()
	_hot_root.hide()
	get_node("Root2D").hide()
	var creative := _inv.is_creative()
	_heading.text = "Creative" if creative else "Inventory"
	var key := OS.get_keycode_string(Bindings.key("guard"))
	_drop_hint.text = "Hover:  %s  Drop one     Shift + %s  Drop stack     Drag outside to drop stack" % [key,key]
	_drop_hint.add_theme_font_size_override("font_size", 16 if key.length() > 5 else 19)
	_drop_hint.visible = not creative
	_hint.text = "Left click   Move stack          Right click   Split / place one          Esc   Close"
	for b in _tabs.values(): b.visible = creative
	for control in [_collection,_prev_page,_next_page,_page_info,_search]: control.visible=creative
	_hint.visible=not creative
	if touch_ui:
		for button in [_quick,_equip,_discard]: button.visible = not creative
		_all_items.visible = creative
		_reset_pick.visible = creative
		_drop_hint.hide()
		_hint.text = "Tap a stack to move it. The bottom row is your hotbar."
		_hover.position.y = 84 if not creative else 401
		_hover.position.x = 300 if not creative else 222
		_hover.size.x = 348 if not creative else 310
		_hover.clip_text = true
	_panel.get_node("SortBag").visible = not creative
	_panel.get_node("Bag").visible = not creative
	_panel.get_node("Reserve").visible = not creative
	_choose_group(_category)
	if player != null:
		player.inventory_open = true
		_was_captured = player.captured()
		player.release_capture()
	if world != null:
		world._lmb_held = false
		world._rmb_held = false

func _close_inv() -> void:
	_cancel_drag()
	if not _held_stack.is_empty():
		_held_stack = _inv.return_cursor(_held_stack)
		if not _held_stack.is_empty():
			_hint.text = "No space left. Place the held items before closing."
			preload("res://scripts/play_audio.gd").emit(self, "ui.error")
			_refresh_panel()
			return
	_inv_open = false
	preload("res://scripts/play_audio.gd").emit(self, "ui.close")
	_panel.hide()
	_veil.hide()
	get_node("Root2D").show()
	_hot_root.show()
	_inv.mark_dirty()
	_refresh_hotbar()
	if player != null: player.inventory_open = false
	if _was_captured and player != null:
		player.resume_capture()


# Issue #31: crafting modal. Same capture/visibility discipline as the
# inventory; modals are EXCLUSIVE, and opening craft when the inventory
# refuses to close (held stack, no space) is refused too — the player
# always lands on a defined state (Codex fix 5).
func _toggle_craft() -> void:
	if _craft == null or _station != null:
		return
	if _craft.is_open():
		_close_craft()
		return
	if _inv_open:
		_close_inv()
		if _inv_open:
			return
	_craft.open()
	_enter_workshop()


func open_furnace(live, key: String) -> void:
	if not _can_open_station(): return
	_furnace = preload("res://scripts/furnace_panel.gd").new()
	_open_station(_furnace,live,key)


func open_chest(live, key: String) -> void:
	if not _can_open_station(): return
	_open_station(preload("res://scripts/chest_panel.gd").new(),live,key)


func _can_open_station() -> bool:
	if _inv == null or _station != null or _inv_open or _craft.is_open(): return false
	return player == null or not player.inventory_open


func _open_station(panel, live, key: String) -> void:
	_station = panel
	add_child(panel)
	panel.closed.connect(_close_station)
	panel.open(live,key)
	_enter_workshop()


func _close_station() -> void:
	_station.hide()
	_station.queue_free()
	_station = null
	_furnace = null
	_leave_workshop()


func _enter_workshop() -> void:
	if world:
		world._lmb_held = false
		world._rmb_held = false
	preload("res://scripts/play_audio.gd").emit(self, "ui.open")
	_hot_root.hide()
	get_node("Root2D").hide()
	if player != null:
		player.inventory_open = true
		_was_captured = player.captured()
		player.release_capture()


func _close_craft() -> void:
	_craft.close()
	_leave_workshop()


func _leave_workshop() -> void:
	preload("res://scripts/play_audio.gd").emit(self, "ui.close")
	if player != null:
		player.inventory_open = false
		if _was_captured:
			player.resume_capture()
	if not _inv_open:
		_hot_root.show()
		get_node("Root2D").show()
	_inv.mark_dirty()
	_refresh_hotbar()



func _panel_slot_at(gp: Vector2) -> int:
	# Panel nodes are in the panel's DESIGN space; _panel.scale s (11-21 UI
	# auto-shrink) sits between screen px and layout px. Inverting the node
	# global transform (pivot 0,0 => origin == global_position) converts the
	# screen click exactly into that space — hand-comparing raw px would
	# hit the wrong slots at s<1.
	var local: Vector2 = _panel.get_global_transform().affine_inverse() * gp
	for i in (36 if _inv.is_creative() else 40):
		var w: Dictionary = _panel_slots[i]
		var bg: ColorRect = w["bg"]
		if Rect2(bg.position, bg.size).has_point(local):
			return int(w["map"])
	return -1


func toggle_debug() -> void:
	set_debug(not _debug_on)


func set_debug(on: bool) -> void:
	_debug_on = on
	if _label != null:
		_label.visible = on
		if on:
			_label.text = _debug_text()  # instant: F3 gate needs text NOW


# M5a: veil flag must track the hold at PHYSICS rate — during boot the
# render loop is starved to ~1 frame, so a _process-only sample can miss
# the entire hold window (perf_test veil audit bit exactly that way).
func _physics_process(_delta: float) -> void:
	_update_loading()


func _process(delta: float) -> void:
	_frames += 1
	if delta > 0.0:
		var inst := 1.0 / delta
		_fps = inst if _fps <= 0.0 else _fps * 0.9 + inst * 0.1
	_update_highlight()
	_update_loading()
	_update_top_hud()
	if _inv_open: _hover_item()
	if _mode_toast_t > 0.0:
		_mode_toast_t -= delta
		if _mode_toast_t <= 0.0:
			_settle_mode_label()
	# M10: hotbar refresh rides the debug cadence (6 frames) — cheap
	# dictionary diffing, worst case a dozen property writes.
	if _inv != null and _frames % DEBUG_UPDATE_EVERY == 0:
		_refresh_hotbar()
		if _inv_open:
			_refresh_panel()
	if _debug_on and _label != null and _frames % DEBUG_UPDATE_EVERY == 0:
		_label.text = _debug_text()


## M5a: the veil marks the M4 boot-hold window ONLY — the span in which the
## player is frozen waiting for real collision under the spawn point. It
## hides on hold release (= the first playable frame), and it can never
## appear in a pinned capture pixel: every capture battery drives scripted,
## and the hold is armed on the interactive branch only, so the veil simply
## never becomes visible there. The full-ring drain (boot_fill_done) keeps
## running underneath at streaming pace — it is stats, no longer a UX gate.
func _update_loading() -> void:
	if _load_panel == null or world == null:
		return
	_loading = bool(world.player_held_by_stream)
	if _loading:
		# honest percent against the hold horizon (mounts needed to stand
		# the player up ~ a few dozen cols; the veil's whole life is that
		# window). 100 is reserved for the release instant -> panel gone.
		var mounted := mini(int(world._cols.size()), 96)
		_load_pct = int(round(100.0 * float(mounted) / 96.0))
		if _load_pct > 95:
			_load_pct = 95
		_load_label.text = "Generating world... %d%%" % _load_pct
	else:
		_load_pct = 100
	_load_panel.visible = _loading


## Center-screen ray against the streamed voxel data (world_root's DDA,
## data-space: no physics-sync dependency). Only meaningful on the
## interactive streamed build; null world/player => stay hidden.
func _update_highlight() -> void:
	if _highlight == null or world == null or player == null:
		return
	if not world.streaming:
		_highlight.visible = false
		return
	var cam := player.get_node_or_null("Camera3D") as Camera3D
	if cam == null:
		_highlight.visible = false
		return
	var hit: Dictionary = WorldRoot.raycast_voxel(
		cam.global_position, -cam.global_transform.basis.z, WorldRoot.REACH,
		false, true)  # M13l-G: torch_stop — the highlight must sit on the
	# torch cell the LMB ray will actually break, not the wall behind it.
	if hit.is_empty():
		_target = Vector3i(-9999, -9999, -9999)
		_highlight.visible = false
		return
	_target = hit["block"]
	var n: Vector3i = hit["normal"]
	_target_n = n
	if n == Vector3i.ZERO:
		# ray started inside a solid block (head in terrain): no face to show.
		_highlight.visible = false
		return
	_highlight.visible = true
	var bc := Vector3(float(_target.x) + 0.5, float(_target.y) + 0.5, float(_target.z) + 0.5)
	var nn := Vector3(float(n.x), float(n.y), float(n.z))
	_highlight.transform = Transform3D(_face_basis(n), bc + nn * 0.505)  # M13k: 0.505 = just behind the crack box (0.51) so the crack draws on top


## M13k: orthonormal basis mapping the PlaneMesh local +Y (its normal) onto the
## aimed face normal n so the 1x1 quad lies flat on that face. col0 x col1 = col2
## (right-handed, det +1); the quad is symmetric so winding is moot (cull off).
func _face_basis(n: Vector3i) -> Basis:
	var nn := Vector3(float(n.x), float(n.y), float(n.z))
	var u: Vector3 = Vector3(1, 0, 0) if absf(nn.y) > 0.5 else Vector3(0, 1, 0)
	var v := u.cross(nn)
	return Basis(u, nn, v)


func _debug_text() -> String:
	var st := world.stream_stats()
	var p = player.global_position if player != null else Vector3.ZERO
	var anc: Vector2i = st.get("anchor", Vector2i.ZERO)
	# M13h (Mike: "save game state, like time and date"): show the in-world
	# clock + day so the saved state is visible (and verifiable) on the overlay.
	var _tm: float = world._time if world != null else 0.0
	var total_min := int(round(_tm * 1440.0)) % 1440
	var _hr: int = int(total_min / 60)
	var _mn: int = total_min % 60
	var _dy: int = world._day if world != null else 1
	var biome := "..."
	var px := floori(p.x)
	var pz := floori(p.z)
	if world != null:
		var data: Dictionary = world.regions.get(Vector2i(px>>8,pz>>8),{})
		var climate: PackedByteArray = data.get("biomes",PackedByteArray())
		if not climate.is_empty():
			biome = WorldGen.BIOME_NAMES[climate[(px&255)+(pz&255)*256]]
	return "GoDot  fps %.0f    %s\npos %.1f %.1f %.1f\nregion %d,%d   seed %d\nregions %d (gen %d disk %d) cols %d\ndirty %d  flushes %d\nworst frame %.1f ms\nDay %d  %02d:%02d\naim %s" % [
		_fps, biome, p.x, p.y, p.z, anc.x, anc.y, st["seed"], st["regions"],
		st["gen"], st["disk"], st["cols"], st["dirty"], st["flushes"],
		st["worst_frame_ms"], _dy, _hr, _mn,
		Blocks.NAMES[WorldGen.block_at(
			world.regions.get(Vector2i(_target.x >> 8, _target.z >> 8), {}),
			_target.x & 255, _target.y, _target.z & 255)]
		if _target.x > -9000 and world.regions.has(Vector2i(_target.x >> 8, _target.z >> 8))
		else "-",
	]


## Machine-readable HUD snapshot (M4 gate). Plain scalars/arrays only.
func hud_state() -> Dictionary:
	var st := world.stream_stats() if world != null else {}
	var p = player.global_position if player != null else Vector3.ZERO
	var anc: Vector2i = st.get("anchor", Vector2i.ZERO)
	return {
		"crosshair": _highlight != null,
		"debug": _debug_on,
		"loading": _loading,          # M5a: overlay-visible flag (assertable)
		"load_pct": _load_pct,        # M5a: last rendered progress percent
		"fps": _fps,
		"frames": _frames,
		"pos": [p.x, p.y, p.z],
		"seed": st.get("seed", 0),
		"region": [anc.x, anc.y],
		"regions_loaded": st.get("regions", 0),
		"cols": st.get("cols", 0),
		"dirty": st.get("dirty", 0),
		"worst_frame_ms": st.get("worst_frame_ms", 0.0),
		# M13h: clock phase + day counter (assertable resume-state proof).
		"time": world._time if world != null else 0.0,
		"day": world._day if world != null else 1,
		# M13i: the top-centre compass string (assertable heading proof).
		"compass": _compass_text() if (world != null and player != null) else "",
		"creative": _creative_shown,  # M13j: game-mode indicator state (assertable)
		"mouse_captured": player != null and bool(player.captured()),
		"block_target": [_target.x, _target.y, _target.z],
		"target_normal": [_target_n.x, _target_n.y, _target_n.z],  # M13k: placement face
		# M4: full rendered debug panel text (what the Label shows) so
		# headless gates can assert content, not just the on/off flag.
		"debug_text": _debug_text() if (_debug_on and world != null and player != null) else "",
	}


## Keep the original heading string in hud_state() for automated probes.
func _update_top_hud() -> void:
	if world == null or player == null:
		return
	# total-minutes method (round, not truncate) so float drift can't show 14:23
	# where 14:24 is meant. _time 0..1 -> 0..1440 minutes of the in-world day.
	var total_min := int(round(world._time * 1440.0)) % 1440
	var _hr: int = int(total_min / 60)
	var _mn: int = total_min % 60
	var controls = world.get_node_or_null("TouchControls") if touch_ui else null
	var menu_end: float = controls.zones.pause.end.x if controls else 0.0
	var width := get_viewport().get_visible_rect().size.x
	_compass.layout(get_viewport().get_visible_rect().size, menu_end)
	_label.position.y = _compass.get_global_rect().end.y + 64
	if _mode_label.visible:
		var room := clampf(width - _compass.get_global_rect().end.x - 6, 60, 260)
		_mode_label.offset_left = -room
		var px := 12 if room < 120 else (14 if room < 240 else 17)
		if _mode_label.get_theme_font_size("font_size") != px:
			_mode_label.add_theme_font_size_override("font_size", px)
	var p: Vector3 = player.global_position
	var live = world._living
	if live:
		waypoints = live.wayfinder.markers(live)
		tracked = live.wayfinder.tracked(live)
	_compass.refresh(player.view_yaw, "Day %d   %02d:%02d" % [world._day, _hr, _mn],
		Vector2(p.x, p.z), waypoints, tracked)


## M13j: push the live game-mode state from WorldRoot. toast=true flashes a
## 2 s "Creative mode ON/OFF" banner (on a G toggle); toast=false settles the
## indicator immediately (boot, from the loaded save). The indicator persists as
## "CREATIVE" while creative is on and hides in survival, so the mode is always
## readable — creative breaks every block on one click, which is otherwise
## indistinguishable from a bug.
func set_creative_state(on: bool, toast: bool) -> void:
	_creative_shown = on
	if _mode_label == null:
		return
	if toast:
		_mode_label.text = "Creative   /   %s opens catalog" % OS.get_keycode_string(Bindings.key("inventory")) if on else "Survival"
		_mode_label.visible = true
		_mode_toast_t = 2.0
	else:
		_settle_mode_label()


func _settle_mode_label() -> void:
	if _mode_label == null:
		return
	if _creative_shown:
		_mode_label.text = "CREATIVE"
		_mode_label.visible = true
	else:
		_mode_label.visible = false


## Heading: forward at yaw=0 is -Z (north), so heading = -yaw wrapped 0..360.
## Show the 8 cardinals/intercardinals within +-90 deg of the heading, ordered
## left-to-right, with the one nearest the centre bracketed as the current way.
func _compass_text() -> String:
	var heading: float = fmod(rad_to_deg(-player.view_yaw), 360.0)
	if heading < 0.0:
		heading += 360.0
	var dirs := [["N", 0.0], ["NE", 45.0], ["E", 90.0], ["SE", 135.0], ["S", 180.0], ["SW", 225.0], ["W", 270.0], ["NW", 315.0]]
	var items: Array = []
	for d in dirs:
		var off: float = fmod(float(d[1]) - heading + 540.0, 360.0) - 180.0
		if absf(off) <= 90.0:
			items.append([off, String(d[0])])
	items.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	var best := 0
	for i in range(items.size()):
		if absf(float(items[i][0])) < absf(float(items[best][0])):
			best = i
	var parts := PackedStringArray()
	for i in range(items.size()):
		var nm: String = String(items[i][1])
		parts.append(("[" + nm + "]") if i == best else nm)
	return "   ".join(parts)
