class_name GameMenu
extends Control
## M6 main menu (t_ee253a23) + M6c professional polish (t_0949d991):
## pre-rendered backdrop with a slow drift tween, the GoDot wordmark in a
## pixel font with outline+shadow beside a block icon, a dark StyleBox theme
## with accent hovers, styled tooltips, a version string, settings-panel
## section headers / live readouts / active-preset highlight, and hover/click
## AudioStreamPlayer stubs (M8 replaces the procedural blips with the pack).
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
## M6c adds (pinned by the NEW menu_test checks): Backdrop, BackdropScrim,
##   BlockIcon, WordmarkRow, VersionLabel, HoverSfx, ClickSfx,
##   PlayerGroupLabel, GraphicsGroupLabel, PresetLabel, <Slider>Value labels.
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
## BACKDROP = res://assets/menu_bg.png: a PRE-RENDERED world still captured
## by tests/backdrop_capture.tscn at Pretty settings (M6c card: live 3D
## behind the menu is deliberately deferred to M7). freeze_backdrop=true
## (set by tests/menu_capture.gd before add_child) pins the drift pose so the
## capture png stays byte-stable across runs.
##
## SOUND HOOKS (M8 contract, docs/M6_HANDOFF.md): HoverSfx / ClickSfx are
## AudioStreamPlayers on this node carrying tiny PROCEDURAL blips generated
## in _build_sfx() (no asset, no license). M8 (t_126988be) replaces
## .stream with the CC0 pack's ui_hover / ui_click samples and adds audio/*
## volume rows to SettingsStore.DEFAULTS — node names and wiring stay.
##
## MENU_BOOT_MS is printed on the FIRST _process tick after _init: the
## main-scene-tree boot interval (instantiate -> first idle frame), the
## only engine phase M6 controls. Budget <= 500 ms, asserted by the
## windowed gate (tests/menu_capture.tscn prints it every capture run).

const WORLD_SCENE := "res://scenes/world.tscn"
const VERSION_STRING := "v0.6-m6c"

const BACKDROP_PATH := "res://assets/menu_bg.png"
const BLOCK_ICON_PATH := "res://assets/block_icon.png"
const WORDMARK_FONT_PATH := "res://assets/fonts/PressStart2P-Regular.ttf"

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

# M6c palette: deep-navy UI plates + amber accent (blocky-craft read, the
# backdrop stays readable underneath thanks to the scrim).
const ACCENT := Color(0.95, 0.62, 0.18)
const INK_TEXT := Color(0.88, 0.90, 0.95)
const INK_DIM := Color(0.62, 0.66, 0.74)
const PLATE := Color(0.09, 0.11, 0.16, 0.92)
const PLATE_HOVER := Color(0.15, 0.18, 0.25, 0.95)
const PLATE_PRESS := Color(0.20, 0.16, 0.10, 0.98)

var ready_built := false        # menu_test gates on this (deferred _ready)
var last_boot_ms := -1          # MENU_BOOT_MS value printed this process
var freeze_backdrop := false    # capture harness pins the drift pose
var _t_init := 0
var _boot_printed := false
var _drift_started := false

var main_box: VBoxContainer
var single_panel: VBoxContainer
var settings_panel: VBoxContainer
var seed_input: LineEdit
var saves_list: ItemList
var backdrop: TextureRect
var hover_sfx: AudioStreamPlayer
var click_sfx: AudioStreamPlayer
var _save_seeds: Array = []     # parallel to SavesList rows (-1 = note row)
var _rows := {}                 # settings key -> [control, value-label|null]
var _preset_btns: Array = []    # [Button, preset-name] for highlight sync
var _sb_btn_accent: StyleBoxFlat  # active-preset / hover-accent plate


func _init() -> void:
	_t_init = Time.get_ticks_msec()


func _ready() -> void:
	# defensive: in-game returns happen with the mouse captured by the
	# world (ESC-released path) — the menu always wants a visible cursor.
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	SettingsStore.apply_window_mode_from_settings()
	_build_theme()
	_build_layout()
	_build_main()
	_build_single_player()
	_build_settings()
	_build_sfx()
	show_main()
	ready_built = true


func _process(_dt: float) -> void:
	# Top-level Control safety net (M6 first windowed capture caught the
	# opposite): a Control whose parent is NOT a Control/Container (bare
	# Node2D harness roots; any host where no window-resize event fires)
	# never gets the engine's viewport auto-resize, anchors collapse to
	# 0x0 and every widget lands at negative coords off-screen. Sync size
	# to the viewport every frame - cheap, and it makes the capture prove
	# the same pixels the main-scene boot path would paint.
	var vs := get_viewport().get_visible_rect().size
	if size != vs and not (get_parent() is Container) and not (get_parent() is Control):
		size = vs
	if backdrop != null and not freeze_backdrop and not _drift_started \
			and backdrop.size.x > 100.0:
		_drift_started = true
		_start_backdrop_drift()
	if not _boot_printed:
		_boot_printed = true
		last_boot_ms = Time.get_ticks_msec() - _t_init
		print("MENU_BOOT_MS=%d" % last_boot_ms)


# ---- theme (M6c) ----------------------------------------------------------

func _flat(sb_bg: Color, border: Color, radius: int, pad: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = sb_bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad * 0.6
	sb.content_margin_bottom = pad * 0.6
	return sb


func _build_theme() -> void:
	var t := Theme.new()
	var f: Font = null
	if ResourceLoader.exists(WORDMARK_FONT_PATH):
		f = load(WORDMARK_FONT_PATH)
		if f != null:
			t.default_font = f
			t.default_font_size = 16
	# --- Button: dark plate, amber edge on hover (the card's "accent hover")
	var sb_n := _flat(PLATE, Color(0.28, 0.32, 0.42), 3, 18.0)
	var sb_h := _flat(PLATE_HOVER, ACCENT, 3, 18.0)
	var sb_p := _flat(PLATE_PRESS, ACCENT, 3, 18.0)
	var sb_d := _flat(Color(0.10, 0.11, 0.14, 0.72), Color(0.22, 0.24, 0.28), 3, 18.0)
	# active-preset plate: filled accent border + faint accent wash
	_sb_btn_accent = _flat(Color(0.16, 0.13, 0.07, 0.95), ACCENT, 3, 18.0)
	_sb_btn_accent.set_border_width_all(2)
	var sb_f := StyleBoxFlat.new()
	sb_f.draw_center = false
	sb_f.border_color = Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.45)
	sb_f.set_border_width_all(1)
	sb_f.set_corner_radius_all(3)
	sb_f.content_margin_left = -1.0
	sb_f.content_margin_right = -1.0
	for nm in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		t.set_stylebox(nm, "Button", sb_n)
	t.set_stylebox("hover", "Button", sb_h)
	t.set_stylebox("hover_pressed", "Button", sb_h)
	t.set_stylebox("pressed", "Button", sb_p)
	t.set_stylebox("disabled", "Button", sb_d)
	t.set_stylebox("focus", "Button", sb_f)
	t.set_color("font_color", "Button", INK_TEXT)
	t.set_color("font_hover_color", "Button", Color(1.0, 0.80, 0.45))
	t.set_color("font_pressed_color", "Button", ACCENT)
	t.set_color("font_disabled_color", "Button", Color(0.45, 0.47, 0.52))
	t.set_color("font_focus_color", "Button", INK_TEXT)
	t.set_font_size("font_size", "Button", 18)
	# --- LineEdit
	t.set_stylebox("normal", "LineEdit", _flat(Color(0.07, 0.08, 0.11, 0.95), Color(0.30, 0.34, 0.42), 3, 10.0))
	t.set_stylebox("focus", "LineEdit", _flat(Color(0.07, 0.08, 0.11, 0.98), ACCENT, 3, 10.0))
	t.set_stylebox("read_only", "LineEdit", _flat(Color(0.09, 0.10, 0.12, 0.9), Color(0.2, 0.22, 0.26), 3, 10.0))
	t.set_color("font_color", "LineEdit", INK_TEXT)
	t.set_color("caret_color", "LineEdit", ACCENT)
	t.set_color("selection_color", "LineEdit", Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.35))
	t.set_color("placeholder_text_color", "LineEdit", INK_DIM)
	# --- ItemList (saved-worlds list)
	t.set_stylebox("normal", "ItemList", _flat(Color(0.06, 0.07, 0.10, 0.95), Color(0.30, 0.34, 0.42), 3, 8.0))
	t.set_stylebox("hovered", "ItemList", _flat(Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.10), Color(0.30, 0.34, 0.42), 3, 8.0))
	t.set_stylebox("selected", "ItemList", _flat(Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.28), ACCENT, 3, 8.0))
	t.set_stylebox("selected_focus", "ItemList", _flat(Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.28), ACCENT, 3, 8.0))
	t.set_stylebox("focus", "ItemList", _flat(Color(0.06, 0.07, 0.10, 0.95), ACCENT, 3, 8.0))
	t.set_color("font_color", "ItemList", INK_TEXT)
	t.set_color("font_selected_color", "ItemList", Color(1.0, 0.88, 0.60))
	# --- CheckBox rows: transparent plates so the default check icon reads
	for nm in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var csb := StyleBoxFlat.new()
		csb.draw_center = false
		csb.content_margin_left = 6.0
		csb.content_margin_right = 6.0
		t.set_stylebox(nm, "CheckBox", csb)
	t.set_color("font_color", "CheckBox", INK_TEXT)
	t.set_color("font_hover_color", "CheckBox", Color(1.0, 0.80, 0.45))
	t.set_font_size("font_size", "CheckBox", 16)
	# --- HSlider: dark groove + accent fill
	var gs := StyleBoxFlat.new()
	gs.bg_color = Color(0.10, 0.11, 0.15, 0.9)
	gs.set_corner_radius_all(2)
	gs.content_margin_top = 5.0
	gs.content_margin_bottom = 5.0
	t.set_stylebox("slider", "HSlider", gs)
	var ga := StyleBoxFlat.new()
	ga.bg_color = Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.85)
	ga.set_corner_radius_all(2)
	t.set_stylebox("grabber_area", "HSlider", ga)
	var gah := StyleBoxFlat.new()
	gah.bg_color = Color(1.0, 0.80, 0.45)
	gah.set_corner_radius_all(2)
	t.set_stylebox("grabber_area_highlight", "HSlider", gah)
	# --- Labels + section headers
	t.set_color("font_color", "Label", INK_TEXT)
	# --- Tooltip styling: dark plate + accent edge + small pixel type
	# (defensive names: theme item strings that the engine never queries
	# are inert no-ops, so trying both plausible spellings is free)
	for tp in ["Panel", "TooltipPanel"]:
		t.set_stylebox("panel", tp, _flat(Color(0.05, 0.06, 0.09, 0.97), ACCENT, 2, 8.0))
	for lb in ["TooltipLabel", "Label"]:
		t.set_color("font_color", lb, INK_TEXT)
	t.set_font_size("font_size", "TooltipLabel", 14)
	if f != null:
		t.set_font("font", "TooltipLabel", f)
	theme = t


# ---- layout ---------------------------------------------------------------

func _build_layout() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.name = "Background"
	bg.color = Color(0.05, 0.06, 0.09)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	# M6c backdrop: pre-rendered scenic still, overscanned ~3% so the slow
	# drift tween can float without ever exposing an edge (M7 may replace
	# this with the live streaming world; the TextureRect just loses its
	# source at that point).
	if ResourceLoader.exists(BACKDROP_PATH):
		var bd := TextureRect.new()
		bd.name = "Backdrop"
		bd.texture = load(BACKDROP_PATH)
		bd.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bd.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		# Project default filter is NEAREST (pixel-art game). A photographic
		# 2880x1920 still downscaled into the window goes to hell with
		# NEAREST aliasing, so this ONE texture overrides: linear + mips.
		bd.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		bd.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bd.set_anchors_preset(Control.PRESET_FULL_RECT)
		bd.offset_left = -48.0
		bd.offset_right = 48.0
		bd.offset_top = -27.0
		bd.offset_bottom = 27.0
		add_child(bd)
		backdrop = bd
	# scrim: keeps button text readable no matter how bright the still is
	var scrim := ColorRect.new()
	scrim.name = "BackdropScrim"
	scrim.color = Color(0.02, 0.03, 0.06, 0.60)
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(scrim)
	var box := VBoxContainer.new()
	box.name = "CenterBox"
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -280.0
	box.offset_right = 280.0
	box.offset_top = -340.0
	box.offset_bottom = 340.0
	box.add_theme_constant_override("separation", 12)
	add_child(box)
	# wordmark row: block icon + title share a centered HBox (icon from
	# assets/block_icon.png, baked NEAREST from the atlas tile — the pixel
	# font at the same weight would otherwise look top-heavy)
	var wrow := HBoxContainer.new()
	wrow.name = "WordmarkRow"
	wrow.alignment = BoxContainer.ALIGNMENT_CENTER
	wrow.add_theme_constant_override("separation", 14)
	box.add_child(wrow)
	var icon := TextureRect.new()
	icon.name = "BlockIcon"
	if ResourceLoader.exists(BLOCK_ICON_PATH):
		icon.texture = load(BLOCK_ICON_PATH)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP
	icon.custom_minimum_size = Vector2(64, 64)
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrow.add_child(icon)
	var title := Label.new()
	title.name = "TitleLabel"
	title.text = "GoDot"
	var ls := LabelSettings.new()
	ls.font_size = 46
	ls.font_color = Color(0.96, 0.90, 0.78)
	if ResourceLoader.exists(WORDMARK_FONT_PATH):
		ls.font = load(WORDMARK_FONT_PATH)
	ls.outline_size = 8
	ls.outline_color = Color(0.04, 0.05, 0.08, 0.95)
	ls.shadow_size = 6
	ls.shadow_offset = Vector2(4, 6)
	ls.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	title.label_settings = ls
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wrow.add_child(title)
	var sub := Label.new()
	sub.name = "SubtitleLabel"
	sub.text = "streamed voxel sandbox"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", INK_DIM)
	sub.add_theme_constant_override("outline_size", 4)
	sub.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.08, 0.9))
	box.add_child(sub)
	box.add_child(_spacer(22))
	main_box = VBoxContainer.new()
	main_box.name = "MainButtons"
	box.add_child(main_box)
	single_panel = VBoxContainer.new()
	single_panel.name = "SinglePlayerPanel"
	box.add_child(single_panel)
	settings_panel = VBoxContainer.new()
	settings_panel.name = "SettingsPanel"
	box.add_child(settings_panel)
	# version string bottom-left (M6c card)
	var ver := Label.new()
	ver.name = "VersionLabel"
	ver.text = VERSION_STRING
	ver.add_theme_font_size_override("font_size", 14)
	ver.add_theme_color_override("font_color", Color(0.55, 0.58, 0.66, 0.9))
	ver.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	ver.offset_left = 18.0
	ver.offset_top = -36.0
	ver.offset_right = 240.0
	ver.offset_bottom = -14.0
	ver.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ver)


func _start_backdrop_drift() -> void:
	# ~26 s in / ~26 s out infinite sine zoom: slow, non-repetitive-feeling,
	# zero per-frame code. Captures freeze it (see freeze_backdrop).
	backdrop.pivot_offset = backdrop.size * 0.5
	var tw := backdrop.create_tween()
	tw.set_loops()
	tw.tween_property(backdrop, "scale", Vector2(1.055, 1.055), 26.0) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(backdrop, "scale", Vector2.ONE, 26.0) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c


func _mk_button(parent: Node, btn_name: String, label: String) -> Button:
	var b := Button.new()
	b.name = btn_name
	b.text = label
	parent.add_child(b)
	# M8 sound hook: hover/click stubs play first, the caller's action
	# connects after. Hidden panels never emit mouse_entered, so no stray
	# hovers from the inactive views.
	b.mouse_entered.connect(_sfx_hover)
	b.pressed.connect(_sfx_click)
	return b


# ---- sfx (M8 sound hook, see docs/M6_HANDOFF.md) ---------------------------

static func _mk_sfx_stream(f0: float, f1: float, dur_s: float, amp: float) -> AudioStreamWAV:
	# tiny procedural blip: linear pitch glide f0->f1, 8 ms attack then
	# exponential tail. 22050 Hz mono 16-bit — a few KB, no asset file.
	var mix := 22050
	var n := int(dur_s * float(mix))
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	for i in n:
		var t := float(i) / float(n)
		var f := f0 + (f1 - f0) * t
		phase += TAU * f / float(mix)
		var env := 1.0
		if i < int(0.008 * float(mix)):
			env = float(i) / float(int(0.008 * float(mix)))
		else:
			env = exp(-4.5 * t)
		var s := int(amp * env * sin(phase) * 32767.0)
		if s > 32767:
			s = 32767
		if s < -32768:
			s = -32768
		data[i * 2] = s & 0xFF
		data[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix
	wav.stereo = false
	# 4.7: loop_mode's enum constants no longer resolve from GDScript; the
	# property DEFAULT is LOOP_NONE, which is exactly what a one-shot blip
	# wants, so we simply never touch it.
	wav.data = data
	return wav


func _build_sfx() -> void:
	hover_sfx = AudioStreamPlayer.new()
	hover_sfx.name = "HoverSfx"
	hover_sfx.stream = _mk_sfx_stream(480.0, 500.0, 0.05, 0.16)
	hover_sfx.volume_db = -12.0
	add_child(hover_sfx)
	click_sfx = AudioStreamPlayer.new()
	click_sfx.name = "ClickSfx"
	click_sfx.stream = _mk_sfx_stream(620.0, 920.0, 0.09, 0.42)
	click_sfx.volume_db = -9.0
	add_child(click_sfx)


func _sfx_hover() -> void:
	if hover_sfx != null:
		hover_sfx.play()


func _sfx_click() -> void:
	if click_sfx != null:
		click_sfx.play()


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
	_refresh_preset_highlight()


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

func _header(text: String, nm: String) -> void:
	var hl := Label.new()
	hl.name = nm
	hl.text = text
	hl.add_theme_font_size_override("font_size", 20)
	hl.add_theme_color_override("font_color", ACCENT)
	hl.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.08, 0.9))
	hl.add_theme_constant_override("outline_size", 4)
	settings_panel.add_child(hl)


func _build_settings() -> void:
	_header("PLAYER", "PlayerGroupLabel")
	_add_slider_row("SensSlider", "Mouse look:", "player/mouse_sensitivity",
		SENS_MIN, SENS_MAX, SENS_STEP)
	_add_slider_row("FovSlider", "Field of view:", "player/fov",
		FOV_MIN, FOV_MAX, 1.0)
	_add_slider_row("ViewDistSlider", "View distance:", "player/view_distance_blocks",
		0.0, VD_MAX, VD_STEP)
	_add_toggle_row("FullscreenToggle", "Fullscreen", "window/fullscreen")
	_header("GRAPHICS", "GraphicsGroupLabel")
	_add_toggle_row("TexturesToggle", "Textures (off = flat palette)", "graphics/textures")
	_add_toggle_row("FogToggle", "Distance fog", "graphics/fog")
	_add_slider_row("FogDensitySlider", "Fog density:", "graphics/fog_density",
		0.0002, FOG_DENS_MAX, FOG_DENS_STEP)
	_add_toggle_row("SkyToggle", "Procedural sky (off = flat gradient)", "graphics/sky")
	_add_slider_row("DayLengthSlider", "Day/night cycle:", "graphics/day_length",
		60.0, 1800.0, 30.0)
	_add_slider_row("CaveDarknessSlider", "Cave darkness:", "graphics/cave_darkness",
		0.0, 1.0, 0.05)
	_header("PRESETS", "PresetLabel")
	var prow := HBoxContainer.new()
	prow.add_theme_constant_override("separation", 8)
	var pf := _mk_button(prow, "PresetFastButton", "Fast")
	pf.pressed.connect(func() -> void: _on_preset_pressed("Fast"))
	var pb := _mk_button(prow, "PresetBalancedButton", "Balanced")
	pb.pressed.connect(func() -> void: _on_preset_pressed("Balanced"))
	var pp := _mk_button(prow, "PresetPrettyButton", "Pretty")
	pp.pressed.connect(func() -> void: _on_preset_pressed("Pretty"))
	settings_panel.add_child(prow)
	_preset_btns.append([pf, "Fast"])
	_preset_btns.append([pb, "Balanced"])
	_preset_btns.append([pp, "Pretty"])
	var back := _mk_button(settings_panel, "SettingsBackButton", "Back")
	back.pressed.connect(show_main)


func _on_preset_pressed(preset_name: String) -> void:
	SettingsStore.apply_preset(preset_name)
	_sync_rows()
	_refresh_preset_highlight()


func _add_slider_row(row_name: String, human: String, key: String,
		lmin: float, lmax: float, step: float) -> void:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	var lbl := Label.new()
	lbl.name = row_name + "Label"
	lbl.text = human
	lbl.custom_minimum_size = Vector2(170, 0)
	hb.add_child(lbl)
	var s := HSlider.new()
	s.name = row_name
	s.min_value = lmin
	s.max_value = lmax
	s.step = step
	var init := float(SettingsStore.current().get(key, lmin))  # live initial state
	s.value = init
	s.custom_minimum_size = Vector2(210, 0)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(s)
	var v := Label.new()
	v.name = row_name + "Value"
	v.custom_minimum_size = Vector2(130, 0)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_theme_color_override("font_color", ACCENT)
	# live readout (M6c card): paint the value NOW; _sync_rows repaints on
	# every later open/preset click.
	v.text = _fmt_value(key, init)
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
	_refresh_preset_highlight()


## The preset whose whole key cluster matches the current settings
## exactly ("" = custom mix). DEFAULTS == the Balanced cluster, so a
## no-file boot highlights Balanced — the honest reading, not a guess.
func _active_preset_name() -> String:
	var cur := SettingsStore.current()
	for pname in SettingsStore.PRESETS:
		var cluster: Dictionary = SettingsStore.PRESETS[pname]
		var match_all := true
		for k in cluster:
			if not cur.has(k):
				match_all = false
				break
			var want = cluster[k]
			var got = cur[k]
			if want is bool:
				if bool(got) != bool(want):
					match_all = false
					break
			else:
				if not is_equal_approx(float(got), float(want)):
					match_all = false
					break
		if match_all:
			return String(pname)
	return ""


## Accent-outlines the active preset button; plain for everything else.
func _refresh_preset_highlight() -> void:
	var active := _active_preset_name()
	for pair in _preset_btns:
		var b: Button = pair[0]
		if String(pair[1]) == active and active != "":
			b.add_theme_stylebox_override("normal", _sb_btn_accent)
			b.add_theme_color_override("font_color", Color(1.0, 0.86, 0.55))
		else:
			b.remove_theme_stylebox_override("normal")
			b.remove_theme_color_override("font_color")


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
		"graphics/day_length":
			var mn := val / 60.0
			if abs(mn - round(mn)) < 0.01:
				return "%d min" % int(round(mn))
			return "%.1f min" % mn
		"graphics/cave_darkness":
			return "%d%%" % int(round(val * 100.0))
		_:
			return str(val)
