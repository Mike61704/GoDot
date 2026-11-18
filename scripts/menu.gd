class_name GameMenu
extends Control
## M6 main menu (task t_ee253a23): boot screen -> Single Player (seed pick +
## existing-save list) -> world.tscn, plus the Settings panel persisted
## through SettingsStore (user://settings.cfg). project.godot main_scene
## points HERE; world.tscn is the only other scene.
##
## Built entirely in code (GameHUD pattern: no per-widget tscn uid churn),
## so the HEADLESS ASSERT SURFACE is the node names below — tests/menu_test.gd
## pins them. Renaming any of these breaks the MENU_OK gate:
##   TitleLabel ("GoDot"), SinglePlayerButton, MultiplayerButton
##   (disabled, tooltip "coming later" — ZERO networking, it is a roadmap
##   label), SettingsButton, QuitButton, SeedInput (default "1337"),
##   StartButton, SPBackButton, SavesList, SettingsBackButton,
##   SensSlider, FovSlider, ViewDistSlider, FullscreenToggle,
##   TexturesToggle, FogToggle, FogDensitySlider, SkyToggle,
##   PresetFastButton, PresetBalancedButton, PresetPrettyButton.
##
## SEED MECHANISM (the M7+saves contract, see docs/M6_HANDOFF.md): Start
## calls WorldConfig.set_world(seed) — a process-global static pair
## (seed, save_root) that WorldRoot resolves at _ready (its world_seed/
## save_root exports still WIN when explicitly set, the WorldConfig
## convention tests rely on). No autoloads; scene change keeps statics.
##
## ESC from in-game lands here via WorldRoot.return_to_menu() AFTER the
## dirty-region flush (same seed-scoped paths), so _refresh_saves() below
## reflects the just-saved world on the next panel open.
##
## MENU_BOOT_MS is printed on the FIRST _process tick after _init: the
## main-scene-tree boot interval (instantiate -> first idle frame), the
## only engine phase M6 controls. Budget <= 500 ms, asserted by the
## windowed gate (tests/menu_capture.tscn prints it every capture run).

const WORLD_SCENE := "res://scenes/world.tscn"

# panel-internal UI ranges (the VALUE semantics live in SettingsStore keys)
const SENS_MIN := 0.0005
const SENS_MAX := 0.0060
const SENS_STEP := 0.0001
const FOV_MIN := 60.0
const FOV_MAX := 110.0
const VD_MAX := 768.0
const VD_STEP := 64.0
const FOG_DENS_MAX := 0.0120
const FOG_DENS_STEP := 0.0005

var ready_built := false        # menu_test gates on this (deferred _ready)
var last_boot_ms := -1          # MENU_BOOT_MS value printed this process
var _t_init := 0
var _boot_printed := false

var main_box: VBoxContainer
var single_panel: VBoxContainer
var settings_panel: VBoxContainer
var seed_input: LineEdit
var saves_list: ItemList
var _save_seeds: Array = []     # parallel to SavesList rows (-1 = note row)
var _rows := {}                 # settings key -> [control, value-label|null]


func _init() -> void:
	_t_init = Time.get_ticks_msec()


func _ready() -> void:
	# defensive: in-game returns happen with the mouse captured by the
	# world (ESC-released path) — the menu always wants a visible cursor.
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	SettingsStore.apply_window_mode_from_settings()
	_build_layout()
	_build_main()
	_build_single_player()
	_build_settings()
	show_main()
	ready_built = true


func _process(_dt: float) -> void:
	# Top-level Control safety net (M6 first windowed capture caught the
	# opposite): a Control whose parent is NOT a Control/Container (bare
	# Node2D harness roots; any host where no window-resize event fires)
	# never gets the engine's viewport auto-resize, anchors collapse to
	# 0x0 and every widget lands at negative coords off-screen. Sync size
	# to the viewport every frame - cheap, and it makes the capture prove
	# the same pixels the main-scene path would paint.
	var vs := get_viewport().get_visible_rect().size
	if size != vs and not (get_parent() is Container) and not (get_parent() is Control):
		size = vs
	if not _boot_printed:
		_boot_printed = true
		last_boot_ms = Time.get_ticks_msec() - _t_init
		print("MENU_BOOT_MS=%d" % last_boot_ms)


# ---- layout ---------------------------------------------------------------

func _build_layout() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.name = "Background"
	bg.color = Color(0.05, 0.06, 0.09)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var box := VBoxContainer.new()
	box.name = "CenterBox"
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -240
	box.offset_right = 240
	box.offset_top = -330
	box.offset_bottom = 330
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	var title := Label.new()
	title.name = "TitleLabel"
	title.text = "GoDot"
	title.add_theme_font_size_override("font_size", 64)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var sub := Label.new()
	sub.name = "SubtitleLabel"
	sub.text = "streamed voxel sandbox"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", Color(0.65, 0.70, 0.80))
	box.add_child(sub)
	box.add_child(_spacer(18))
	main_box = VBoxContainer.new()
	main_box.name = "MainButtons"
	box.add_child(main_box)
	single_panel = VBoxContainer.new()
	single_panel.name = "SinglePlayerPanel"
	box.add_child(single_panel)
	settings_panel = VBoxContainer.new()
	settings_panel.name = "SettingsPanel"
	box.add_child(settings_panel)


func _spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c


func _mk_button(parent: Node, btn_name: String, label: String) -> Button:
	var b := Button.new()
	b.name = btn_name
	b.text = label
	parent.add_child(b)
	return b


# ---- main view ------------------------------------------------------------

func _build_main() -> void:
	var sp := _mk_button(main_box, "SinglePlayerButton", "Single Player")
	sp.pressed.connect(_on_single_player_pressed)
	var mp := _mk_button(main_box, "MultiplayerButton", "Multiplayer")
	# M6 scope: multiplayer is a DISABLED label, zero networking code —
	# the roadmap's M12+/multiplayer milestone owns this button.
	mp.disabled = true
	mp.tooltip_text = "coming later"
	var st := _mk_button(main_box, "SettingsButton", "Settings")
	st.pressed.connect(_on_settings_pressed)
	var qb := _mk_button(main_box, "QuitButton", "Quit")
	qb.pressed.connect(_on_quit_pressed)


func show_main() -> void:
	main_box.visible = true
	single_panel.visible = false
	settings_panel.visible = false


func show_single() -> void:
	main_box.visible = false
	single_panel.visible = true
	settings_panel.visible = false
	_refresh_saves()


func show_settings() -> void:
	main_box.visible = false
	single_panel.visible = false
	settings_panel.visible = true
	_sync_rows()


func _on_single_player_pressed() -> void:
	show_single()


func _on_settings_pressed() -> void:
	show_settings()


func _on_quit_pressed() -> void:
	get_tree().quit()


# ---- single player view ----------------------------------------------------

func _build_single_player() -> void:
	var sl := Label.new()
	sl.text = "World seed (blank/invalid = 1337):"
	single_panel.add_child(sl)
	seed_input = LineEdit.new()
	seed_input.name = "SeedInput"
	seed_input.text = str(WorldConfig.DEFAULT_SEED)
	seed_input.max_length = 19
	seed_input.text_changed.connect(_on_seed_changed)
	single_panel.add_child(seed_input)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var startb := _mk_button(row, "StartButton", "Start")
	startb.pressed.connect(_on_start_pressed)
	var backb := _mk_button(row, "SPBackButton", "Back")
	backb.pressed.connect(show_main)
	single_panel.add_child(row)
	var svl := Label.new()
	svl.text = "Saved worlds (from saves/ seed dirs):"
	single_panel.add_child(svl)
	saves_list = ItemList.new()
	saves_list.name = "SavesList"
	saves_list.custom_minimum_size = Vector2(440, 150)
	saves_list.item_activated.connect(_on_save_activated)
	single_panel.add_child(saves_list)


func _on_seed_changed(t: String) -> void:
	# sanitize to digits + a single optional leading minus (int64 seeds)
	var out := ""
	for i in t.length():
		var c := t[i]
		if (c >= "0" and c <= "9") or (c == "-" and i == 0):
			out += c
	if out != t:
		seed_input.text = out


func _parse_seed(t: String) -> int:
	var s := t.strip_edges()
	if s.is_valid_int():
		return int(s)
	return WorldConfig.DEFAULT_SEED


func _refresh_saves() -> void:
	saves_list.clear()
	_save_seeds.clear()
	var lst := SettingsStore.list_world_saves()
	if lst.is_empty():
		saves_list.add_item("(no saved worlds yet)", null, false)
		_save_seeds.append(-1)
		return
	for entry in lst:
		var e: Dictionary = entry
		saves_list.add_item("seed %d  -  %d region file(s)" % [e["seed"], e["regions"]])
		_save_seeds.append(int(e["seed"]))


func _on_save_activated(idx: int) -> void:
	if idx < 0 or idx >= _save_seeds.size():
		return
	var s: int = int(_save_seeds[idx])
	if s >= 0:
		seed_input.text = str(s)


func _on_start_pressed() -> void:
	# THE SEED MECHANISM (M7 API): process-global WorldConfig static pair;
	# WorldRoot resolves world_seed=0 -> WorldConfig.seed at _ready.
	var sd := _parse_seed(seed_input.text)
	WorldConfig.set_world(sd)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	print("MENU_START seed=%d save_root=%s" % [sd, WorldConfig.save_root])
	get_tree().call_deferred("change_scene_to_file", WORLD_SCENE)


# ---- settings view ----------------------------------------------------------

func _build_settings() -> void:
	var pl := Label.new()
	pl.name = "PlayerGroupLabel"
	pl.text = "PLAYER"
	pl.add_theme_color_override("font_color", Color(0.65, 0.70, 0.80))
	settings_panel.add_child(pl)
	_add_slider_row("SensSlider", "Mouse look:", "player/mouse_sensitivity",
		SENS_MIN, SENS_MAX, SENS_STEP)
	_add_slider_row("FovSlider", "Field of view:", "player/fov",
		FOV_MIN, FOV_MAX, 1.0)
	_add_slider_row("ViewDistSlider", "View distance:", "player/view_distance_blocks",
		0.0, VD_MAX, VD_STEP)
	_add_toggle_row("FullscreenToggle", "Fullscreen", "window/fullscreen")
	var gl := Label.new()
	gl.name = "GraphicsGroupLabel"
	gl.text = "GRAPHICS"
	gl.add_theme_color_override("font_color", Color(0.65, 0.70, 0.80))
	settings_panel.add_child(gl)
	_add_toggle_row("TexturesToggle", "Textures (off = flat palette)", "graphics/textures")
	_add_toggle_row("FogToggle", "Distance fog", "graphics/fog")
	_add_slider_row("FogDensitySlider", "Fog density:", "graphics/fog_density",
		0.0002, FOG_DENS_MAX, FOG_DENS_STEP)
	_add_toggle_row("SkyToggle", "Procedural sky (off = flat gradient)", "graphics/sky")
	var prl := Label.new()
	prl.name = "PresetLabel"
	prl.text = "PRESETS"
	prl.add_theme_color_override("font_color", Color(0.65, 0.70, 0.80))
	settings_panel.add_child(prl)
	var prow := HBoxContainer.new()
	prow.add_theme_constant_override("separation", 8)
	var pf := _mk_button(prow, "PresetFastButton", "Fast")
	pf.pressed.connect(func() -> void: _on_preset_pressed("Fast"))
	var pb := _mk_button(prow, "PresetBalancedButton", "Balanced")
	pb.pressed.connect(func() -> void: _on_preset_pressed("Balanced"))
	var pp := _mk_button(prow, "PresetPrettyButton", "Pretty")
	pp.pressed.connect(func() -> void: _on_preset_pressed("Pretty"))
	settings_panel.add_child(prow)
	var back := _mk_button(settings_panel, "SettingsBackButton", "Back")
	back.pressed.connect(show_main)


func _on_preset_pressed(preset_name: String) -> void:
	SettingsStore.apply_preset(preset_name)
	_sync_rows()


func _add_slider_row(row_name: String, human: String, key: String,
		lmin: float, lmax: float, step: float) -> void:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	var lbl := Label.new()
	lbl.name = row_name + "Label"
	lbl.text = human
	lbl.custom_minimum_size = Vector2(150, 0)
	hb.add_child(lbl)
	var s := HSlider.new()
	s.name = row_name
	s.min_value = lmin
	s.max_value = lmax
	s.step = step
	s.value = float(SettingsStore.current().get(key, lmin))  # live initial state
	s.custom_minimum_size = Vector2(220, 0)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(s)
	var v := Label.new()
	v.name = row_name + "Value"
	v.custom_minimum_size = Vector2(120, 0)
	hb.add_child(v)
	settings_panel.add_child(hb)
	s.value_changed.connect(
		func(val: float) -> void: _on_setting_changed(key, val, v))
	_rows[key] = [s, v]


func _add_toggle_row(row_name: String, human: String, key: String) -> void:
	var c := CheckBox.new()
	c.name = row_name
	c.text = human
	c.button_pressed = bool(SettingsStore.current().get(key, false))  # live initial state
	settings_panel.add_child(c)
	c.toggled.connect(
		func(on: bool) -> void: _on_setting_changed(key, on, null))
	_rows[key] = [c, null]


func _on_setting_changed(key: String, val, vlabel: Label) -> void:
	SettingsStore.set_values({key: val})
	if vlabel != null:
		vlabel.text = _fmt_value(key, val)


## Push current() into every tracked control (preset clicks, panel opens).
## Programmatic same-value assignments do NOT re-emit signals, and any
## change that does fire re-saves the identical value — idempotent.
func _sync_rows() -> void:
	var cur := SettingsStore.current()
	for key in _rows:
		var pair: Array = _rows[key]
		var c = pair[0]
		if c is HSlider:
			c.value = float(cur.get(key, c.value))
		elif c is CheckBox:
			c.button_pressed = bool(cur.get(key, c.button_pressed))
		if pair[1] != null:
			(pair[1] as Label).text = _fmt_value(key, float(cur.get(key, 0.0)))


func _fmt_value(key: String, val: float) -> String:
	match key:
		"player/mouse_sensitivity":
			return "%.4f" % val
		"player/fov":
			return "%d deg" % int(round(val))
		"player/view_distance_blocks":
			if val <= 0.0:
				return "unlimited"
			return "%d blocks" % int(val)
		"graphics/fog_density":
			return "%.4f" % val
		_:
			return str(val)
