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
var _top_label: Label = null   # M13i: top-centre compass + day/time (always visible)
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
var _hot_root: Control = null
var _cross_bars: Array[ColorRect] = []  # named+tracked 11-21: hidden while
                                        # the inventory panel is open
var _hot_slots: Array[Dictionary] = []     # {bg:ColorRect, sw:ColorRect, lbl:Label, sel:ColorRect}
var _panel: ColorRect = null
var _panel_slots: Array[Dictionary] = []   # same shape, indices 0..35 (0..8 hotbar mirror)
var _inv_open := false
var _held_stack: Dictionary = {}  # the "cursor stack" while panel is open
var _drag_slot := -1  # slot under an active LMB drag (release handling)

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
		_cross_bars.append(bar)
	_label = Label.new()
	_label.name = "DebugLabel"
	_label.position = Vector2(14, 12)
	_label.add_theme_color_override("font_color", Color(1.0, 1.0, 0.85, 0.95))
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.visible = false
	root.add_child(_label)
	# M13i (Mike: "a simple compass and day/time at the very top middle of the
	# HUD"): a top-centre strip — a scrolling cardinal compass bar over a
	# "Day N  HH:MM" clock. Always visible (unlike the F3 debug _label).
	_top_label = Label.new()
	_top_label.name = "TopCompass"
	_top_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_label.anchor_left = 0.5
	_top_label.anchor_right = 0.5
	_top_label.anchor_top = 0.0
	_top_label.anchor_bottom = 0.0
	_top_label.offset_left = -240.0
	_top_label.offset_right = 240.0
	_top_label.offset_top = 10.0
	_top_label.offset_bottom = 70.0
	_top_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_top_label.add_theme_color_override("font_color", Color(0.95, 0.96, 1.0, 0.95))
	_top_label.add_theme_font_size_override("font_size", 18)
	_top_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	_top_label.add_theme_constant_override("shadow_offset_x", 1)
	_top_label.add_theme_constant_override("shadow_offset_y", 1)
	root.add_child(_top_label)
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


## M10: WorldRoot calls this right after setup()/add_child() when (and
## only when) an inventory exists — gates never attach one, so all M10
# widgets are structurally absent from every pinned path.
func attach_inventory(inv: PlayerInventory) -> void:
	_inv = inv
	_build_hotbar()
	_build_panel()
	_refresh_hotbar()
	# RDP/window resize (12-18, Mike): the hotbar centers itself once at build
	# time; when the window later settles to a different size (remote desktop
	# rescales the session AFTER launch), the bar sits off-center. Rebuild on
	# viewport size change so centering math always sees the live rect.
	var vp := get_viewport()
	if vp != null and not vp.is_connected("size_changed", _on_vp_resized):
		vp.connect("size_changed", _on_vp_resized)


func _on_vp_resized() -> void:
	if _inv == null or _hot_root == null:
		return
	_hot_root.queue_free()
	_hot_root = null
	_hot_slots.clear()
	_build_hotbar()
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


func _ui_scale() -> float:
	# One uniform scale for hotbar+inventory, MC-style GUI-size behavior
	# (Mike 11-21: 577x360 window — fixed-px layout cannot fit a ~488px
	# header and 472px hotbar; shrinking both together can). Recomputed per
	# open/build: the window is resizable mid-game.
	var vp: Vector2 = get_viewport().get_visible_rect().size
	return clampf(minf(minf(vp.x / 520.0, vp.y / 320.0), 1.0), 0.45, 1.0)


func _build_hotbar() -> void:
	_hot_root = Control.new()
	_hot_root.name = "Hotbar"
	_hot_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hot_root)
	const SLOT := 48.0
	const GAP := 4.0
	var s := _ui_scale()
	var total := SLOT * 9 + GAP * 8
	var x0 := (get_viewport().get_visible_rect().size.x - total * s) / 2.0
	var y0 := get_viewport().get_visible_rect().size.y - (SLOT + 12.0) * s
	for i in 9:
		_hot_slots.append(_slot_widget(_hot_root, Vector2(x0 + i * (SLOT + GAP) * s, y0), SLOT * s))


func _build_panel() -> void:
	const SLOT := 44.0
	const GAP := 4.0
	var s := _ui_scale()
	var title_text := "Inventory  (E close | click: move stack, RMB: split | G creative, 1-9/wheel: select)"
	# Mike's ruling 11-21 (screenshot): the 13px header measured ~488px wide
	# and spilled past the old 436px box ("1-9/wheel: select)" painted on the
	# grass). Design box sized BY THE FONT; then the whole panel shrinks with
	# the UI scale to fit small windows, text and all. HUD is a CanvasLayer
	# (no theme API on self) — measure through the tree's root Control.
	var tfont: Font = get_node("Root2D").get_theme_default_font()
	var pw := SLOT * 9 + GAP * 10
	var title_size := tfont.get_string_size(title_text, HORIZONTAL_ALIGNMENT_LEFT,
		-1.0, 13.0)  # viewport -1 = unbounded; .x is the painted width
	pw = maxf(pw, title_size.x + 24.0)
	var ph := SLOT * 4 + GAP * 5 + 34.0
	var vp: Vector2 = get_viewport().get_visible_rect().size
	_panel = ColorRect.new()
	_panel.name = "InvPanel"
	_panel.color = Color(0.05, 0.05, 0.07, 0.88)
	_panel.position = Vector2((vp.x - pw * s) / 2.0, maxf(4.0, (vp.y - (ph + 64.0) * s) / 2.0))
	# Layout size stays DESIGN px; the node's scale multiplies position/size/
	# children uniformly (get_global_rect and the atlas of the Control honor
	# the transform; hand-rolled hit-tests must divide by it — see
	# _panel_slot_at). Multiplying size here too would double-shrink.
	_panel.size = Vector2(pw, ph)
	_panel.scale = Vector2(s, s)
	_panel.visible = false
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP  # swallow clicks while open
	_panel.z_index = 5
	add_child(_panel)
	var title := Label.new()
	title.text = title_text
	title.position = Vector2(10, 6)
	title.size = Vector2(pw - 20, 22)
	title.add_theme_font_size_override("font_size", 13)
	title.add_theme_color_override("font_color", Color(0.9, 0.9, 0.95))
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(title)
	for r in 4:
		for c in 9:
			# Row map (panel rows top->bottom): 0-2 = main grid (inv slots
			# 9..35), 3 = hotbar mirror (inv slots 0..8).
			var idx := r * 9 + c + 9 if r < 3 else c
			var p := Vector2(GAP + c * (SLOT + GAP), 34.0 + GAP + r * (SLOT + GAP))
			var w := _slot_widget(_panel, p, SLOT)
			w["map"] = idx  # panel slot -> inventory slot index
			_panel_slots.append(w)
	# armor row (4 slots, static, non-interactive M10 layout-only per spec)
	var albl := Label.new()
	albl.text = "armor"
	albl.position = Vector2(10, ph - 26.0)
	albl.add_theme_font_size_override("font_size", 11)
	albl.add_theme_color_override("font_color", Color(0.6, 0.6, 0.65))
	albl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(albl)
	for a in 4:
		var w2 := _slot_widget(_panel, Vector2(60.0 + a * (SLOT + GAP), ph - 30.0 - SLOT * 0.1), SLOT)
		w2["map"] = -1  # sentinel: armor slots not clickable this milestone
		_panel_slots.append(w2)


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
		elif id == Blocks.Id.LEAF:
			tex = TexturesPBR.foliage_tex()
		elif TexturesPBR.FACES_PBR.has(id):
			var block_icon := AtlasTexture.new()
			block_icon.atlas = TexturesPBR.albedo_tex()
			var tile := TexturesPBR.tile_for(id,2)
			block_icon.region = Rect2(tile*TexturesPBR.PITCH+TexturesPBR.GUT,TexturesPBR.GUT,TexturesPBR.TILE,TexturesPBR.TILE)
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


func _refresh_hotbar() -> void:
	if _inv == null or _hot_slots.is_empty():
		return
	var disp := _inv.hotbar_display()
	var sel := _inv.selected_index()
	for i in 9:
		_inv_paint_slot(_hot_slots[i], disp[i], i == sel)


func _refresh_panel() -> void:
	if _inv == null or _panel_slots.is_empty():
		return
	var grid := _inv.grid_display()      # 27 entries, inv slots 9..35
	var hot := _inv.hotbar_display()     # 9 entries, inv slots 0..8
	var armor := _inv.armor_display()
	for r in 4:
		for c in 9:
			var w: Dictionary = _panel_slots[r * 9 + c]
			var entry: Dictionary = grid[r * 9 + c] if r < 3 else hot[c]
			_inv_paint_slot(w, entry, r == 3 and c == _inv.selected_index())
	for a in 4:
		var w2: Dictionary = _panel_slots[36 + a]
		_inv_paint_slot(w2, armor[a] if a < armor.size() else {}, false)


func is_inventory_open() -> bool:
	return _inv_open


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_F3:
		toggle_debug()
		get_viewport().set_input_as_handled()
		return
	# ---- M10: E toggles the inventory panel; ESC closes it (swallowed so
	# the player's ESC release-capture chain never sees it while open);
	# while the panel is open every LMB/RMB click (press AND release — the
	# engine sends both as separate events) is routed to slot ops and
	# marked handled, so world_root's mine/place handlers never fire and
	# _lmb_held can never stick true from a swallowed press.
	if _inv == null:
		print("HUDPATH inv-null")
		return
	if ev is InputEventKey and ev.pressed and not ev.echo:
		print("HUDPATH keypress kc=%d" % int(ev.keycode))
		if ev.keycode == KEY_E:
			print("HUDPATH E-branch -> toggle")
			_toggle_inv()
			get_viewport().set_input_as_handled()
			return
		if ev.keycode == KEY_ESCAPE and _inv_open:
			_close_inv()
			get_viewport().set_input_as_handled()
			return
	# NOTE: panel click-manip does NOT live here — see _input() below.


## Panel/hotbar click-manip lives in _input (FIRING ORDER + SWALLOW):
## _panel is MOUSE_FILTER_STOP, so clicks landing on it never reach
## _unhandled_input (world mine/place can't fire while the panel is up —
## the swallow is the FEATURE). Children are IGNORE, so we receive the
## events here via the panel's own gui_input; the bottom HOTBAR STRIP
## (MC lets you manipulate it while the panel is open) is hit-tested in
## _input directly and marked handled.
func _input(ev: InputEvent) -> void:
	## NO dedup guard here anymore (full-stack forensics 11-21 00:25-00:41):
	## parse_input_event delivers EXACTLY ONE copy per pass (_input once,
	# _unhandled_input once) — every "ghost duplicate" this guard was
	# built for was the guard colliding with the OTHER pass's stamp on
	# the same real event in the same frame. A _dedup shared across both
	# passes devours its own events; the engine never doubles.

	if _inv_open and ev is InputEventMouseButton and (ev.button_index == MOUSE_BUTTON_LEFT or ev.button_index == MOUSE_BUTTON_RIGHT):
		var btn := 0 if ev.button_index == MOUSE_BUTTON_LEFT else 1
		if ev.pressed:
			var slot := -1
			if _panel.get_global_rect().has_point(ev.position):
				slot = _panel_slot_at(ev.position)
			else:
				slot = _hotbar_slot_at(ev.position)
			if slot >= 0:
				_drag_slot = slot
				_held_stack = _inv.op_slot(slot, _held_stack, btn)
				_refresh_panel()
				_refresh_hotbar()
				get_viewport().set_input_as_handled()
		elif ev.button_index == MOUSE_BUTTON_LEFT and _drag_slot >= 0:
			_drag_slot = -1  # release after an LMB drag: cursor stays on pointer (MC behavior)
			get_viewport().set_input_as_handled()


## Bottom hotbar strip hit-test (panel-open only calls this): the strip's
## slots duplicate hotbar indices 0..8 (MC-legal to click while open).
func _hotbar_slot_at(gp: Vector2) -> int:
	if _hot_root == null:
		return -1
	var local := gp - _hot_root.global_position
	for i in _hot_slots.size():
		var bg: ColorRect = _hot_slots[i]["bg"]
		if Rect2(bg.position, bg.size).has_point(local):
			return i
	return -1


## Test-facing: units riding the cursor stack (0 when empty). Public on
## purpose — the M10 smoke asserts the pick actually LEFT the strip.
func held_total() -> int:
	return int(_held_stack.get("count", 0)) if not _held_stack.is_empty() else 0


func _toggle_inv() -> void:
	print("HUDPATH toggle start open_state=%s panel=%s" % [str(_inv_open), str(_panel != null)])
	if _inv_open:
		_close_inv()
	else:
		_inv_open = true
		_panel.visible = true
		for b in _cross_bars:
			b.visible = false  # panel is translucent; the + must not bleed through
		_held_stack = {}
		_refresh_panel()
		if player != null and player.has_method("release_capture"):
			player.release_capture()  # free the cursor; next world click re-arms (M4 law)
		print("M10_INV open")


func _close_inv() -> void:
	_inv_open = false
	_panel.visible = false
	for b in _cross_bars:
		b.visible = true
	if not _held_stack.is_empty():
		# Held cursor stack on close: merge into the FIRST partial same-item
		# stack if one exists, else swap into the first empty slot (single
		# op_slot call — held is a local copy, sweeping every slot would
		# duplicate it: caught in review). Inventory full => the stack
		# vanishes (documented M10 simplification, no ground refund yet).
		var disp: Array = _inv.hotbar_display() + _inv.grid_display() + _inv.armor_display()
		var empty_i := -1
		var merge_i := -1
		for i in disp.size():
			var e: Dictionary = disp[i]
			if e.is_empty():
				if empty_i < 0:
					empty_i = i
			elif int(e.get("id", 0)) == int(_held_stack.get("id", 0)) and int(e.get("count", 0)) < PlayerInventory.MAX_STACK:
				if merge_i < 0:
					merge_i = i
		if merge_i >= 0:
			_inv.op_slot(merge_i, _held_stack, 0)
		elif empty_i >= 0:
			_inv.op_slot(empty_i, _held_stack, 0)
		else:
			print("M10_INV lost held stack id=%d n=%d (inv full)" % [int(_held_stack.get("id", 0)), int(_held_stack.get("count", 0))])
	_held_stack = {}
	_inv.mark_dirty()
	_refresh_hotbar()
	print("M10_INV close")


## Panel-local coords -> inventory slot index (-1 = no slot / armor /
## outside). Uses the slot widgets' own bg geometry: robust to resize.
func _panel_slot_at(gp: Vector2) -> int:
	# Panel nodes are in the panel's DESIGN space; _panel.scale s (11-21 UI
	# auto-shrink) sits between screen px and layout px. Inverting the node
	# global transform (pivot 0,0 => origin == global_position) converts the
	# screen click exactly into that space — hand-comparing raw px would
	# hit the wrong slots at s<1.
	var local: Vector2 = _panel.get_global_transform().affine_inverse() * gp
	for i in 36:  # clickable rows only (36..39 = armor, map=-1)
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
	return "GoDot  fps %.0f\npos %.1f %.1f %.1f\nregion %d,%d   seed %d\nregions %d (gen %d disk %d) cols %d\ndirty %d  flushes %d\nworst frame %.1f ms\nDay %d  %02d:%02d\naim %s" % [
		_fps, p.x, p.y, p.z, anc.x, anc.y, st["seed"], st["regions"],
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


## M13i (Mike: "a simple compass and day/time at the very top middle of the
## HUD"): refresh the top-centre strip every frame. Line 1 = a scrolling
## cardinal compass (current heading bracketed); line 2 = "Day N  HH:MM".
func _update_top_hud() -> void:
	if _top_label == null or world == null or player == null:
		return
	# total-minutes method (round, not truncate) so float drift can't show 14:23
	# where 14:24 is meant. _time 0..1 -> 0..1440 minutes of the in-world day.
	var total_min := int(round(world._time * 1440.0)) % 1440
	var _hr: int = int(total_min / 60)
	var _mn: int = total_min % 60
	_top_label.text = _compass_text() + "\nDay %d   %02d:%02d" % [world._day, _hr, _mn]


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
		_mode_label.text = "Creative mode ON" if on else "Creative mode OFF"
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
