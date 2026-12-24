class_name GameMenu
extends Control
## Live valley and responsive title, world picker and settings.
const PanelScale = preload("res://scripts/panel_scale.gd")
const WORLD_SCENE := "res://scenes/world.tscn"
const VERSION_STRING := "VoxelCraft   /   5.18.4   Harbours Beta 1"
const SaveNames := preload("res://scripts/save_names.gd")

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

var _touch := SettingsStore.touch_enabled()
var _choices := {}
var ready_built := false        # menu_test gates on this (deferred _ready)
var last_boot_ms := -1          # MENU_BOOT_MS value printed this process
var freeze_backdrop := false    # capture harness pins the drift pose
var _t_init := 0
var _boot_printed := false


var main_box: VBoxContainer
var single_panel: VBoxContainer
var settings_panel: VBoxContainer
var seed_input: LineEdit
var name_input: LineEdit
var saves_list: ItemList
var hover_sfx: AudioStreamPlayer
var click_sfx: AudioStreamPlayer
var _save_seeds: Array[int] = []
var _rows := {}                 # settings key -> [control, value-label|null]
var _preset_btns: Array = []    # [Button, preset-name] for highlight sync
var _sb_btn_accent: StyleBoxFlat  # active-preset / hover-accent plate


func _init() -> void:
	_t_init = Time.get_ticks_msec()


const Mixer := preload("res://scripts/audio_mixer.gd")

func _ready() -> void:
	Mixer.setup()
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
	if DisplayServer.get_name()!='headless' and AudioServer.get_driver_name()!='Dummy':
		var score:=preload('res://scripts/frontier_score.gd').new()
		add_child(score)
		score.start(true)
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
	t.default_font_size = 20
	# --- Button: dark plate, amber edge on hover (the card's "accent hover")
	var sb_n := _flat(PLATE, Color(0.28, 0.32, 0.42), 5, 9.0)
	var sb_h := _flat(PLATE_HOVER, ACCENT, 5, 9.0)
	var sb_p := _flat(PLATE_PRESS, ACCENT, 5, 9.0)
	var sb_d := _flat(Color(0.10, 0.11, 0.14, 0.72), Color(0.22, 0.24, 0.28), 5, 9.0)
	# active-preset plate: filled accent border + faint accent wash
	_sb_btn_accent = _flat(Color(0.16, 0.13, 0.07, 0.95), ACCENT, 5, 9.0)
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
	t.set_font_size("font_size", "Button", 21)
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
	t.set_font_size("font_size", "CheckBox", 19)
	for state in ["checked","unchecked"]:
		var marker := Image.create(18,18,false,Image.FORMAT_RGBA8)
		marker.fill(ACCENT if state == "checked" else INK_DIM)
		marker.fill_rect(Rect2i(2,2,14,14),PLATE)
		if state == "checked": marker.fill_rect(Rect2i(4,4,10,10),ACCENT)
		t.set_icon(state,"CheckBox",ImageTexture.create_from_image(marker))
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
	theme = t


# ---- layout ---------------------------------------------------------------

var stage: Control
var card: Panel
var pages: VBoxContainer
var key_page := preload("res://scripts/key_controls.gd").new()
var controls_tab: Button
var graphics_tab: Button
var audio_tab: Button
var audio_page := VBoxContainer.new()
var rendering_page: VBoxContainer
var tab_pages := {}
var driver_status: Label
# Keep the launch preference across trips into a world and back to the menu.
static var _launch_driver := ""
var pending := ""
var key_buttons := key_page.buttons
var key_hint := key_page.hint

func _build_layout() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var valley := preload("res://scripts/menu_valley.gd").new()
	valley.name = "Backdrop"
	valley.frozen = freeze_backdrop
	add_child(valley)
	var shade := TextureRect.new()
	shade.name = "BackdropScrim"
	var grad := GradientTexture2D.new()
	grad.gradient = Gradient.new()
	grad.gradient.colors = PackedColorArray([Color("091828d6"),Color("0c1f3600")])
	grad.fill_to = Vector2(.75,0)
	shade.texture = grad
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(shade)
	_build_stage()

func _build_stage() -> void:
	stage = Control.new()
	stage.size = Vector2(1200,700)
	add_child(stage)
	main_box = VBoxContainer.new()
	main_box.name = "MainButtons"
	main_box.position = Vector2(42,118)
	main_box.size = Vector2(484,460)
	main_box.add_theme_constant_override("separation",14)
	stage.add_child(main_box)
	var title := Label.new()
	title.name = "TitleLabel"
	title.text = "VoxelCraft"
	title.add_theme_font_override("font",load(WORDMARK_FONT_PATH))
	title.add_theme_font_size_override("font_size", 48)
	title.add_theme_color_override("font_color",Color("fff4cc"))
	title.add_theme_color_override("font_outline_color",Color("152736"))
	title.add_theme_constant_override("outline_size",9)
	title.add_theme_color_override("font_shadow_color",Color("132130"))
	title.add_theme_constant_override("shadow_offset_y",7)
	title.add_theme_constant_override("shadow_outline_size",5)
	main_box.add_child(title)
	main_box.add_child(_spacer(22))
	var ver := Label.new()
	ver.name = "VersionLabel"
	ver.text = VERSION_STRING
	ver.position = Vector2(42,646)
	ver.add_theme_color_override("font_color",Color("c3d4df"))
	stage.add_child(ver)
	card = Panel.new()
	card.position = Vector2(168,22)
	card.size = Vector2(864,656)
	var frame := _flat(Color("102232fa"),Color("547184"),8,0)
	frame.shadow_size = 18
	frame.shadow_color = Color("00000066")
	card.add_theme_stylebox_override("panel",frame)
	stage.add_child(card)
	pages = VBoxContainer.new()
	pages.position = Vector2(34,24)
	pages.size = Vector2(796,606)
	pages.add_theme_constant_override("separation",12)
	card.add_child(pages)
	single_panel = VBoxContainer.new()
	single_panel.name = "SinglePlayerPanel"
	single_panel.add_theme_constant_override("separation",15)
	pages.add_child(single_panel)
	settings_panel = VBoxContainer.new()
	settings_panel.name = "SettingsPanel"
	settings_panel.add_theme_constant_override("separation",7)
	resized.connect(_fit)
	_fit()

func _fit() -> void:
	if card.visible:
		# The settings and world cards are centered inside the wider title stage.
		PanelScale.fit(stage, size, card.size)
		return
	var factor := minf(size.x / stage.size.x, size.y / stage.size.y)
	stage.scale = Vector2.ONE * factor
	stage.position = (size-stage.size*factor)*.5

func _tabs() -> void:
	if _touch:
		_build_touch_tabs()
		return
	rendering_page = VBoxContainer.new()
	driver_status = Label.new()
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation",12)
	pages.add_child(tabs)
	graphics_tab = _mk_button(tabs,"GraphicsTab","Graphics")
	var rendering_tab := _mk_button(tabs, "RenderingTab", "Rendering")
	controls_tab = _mk_button(tabs,"ControlsTab","Key bindings & Magic")
	audio_tab = _mk_button(tabs, "AudioTab", "Audio")
	tab_pages = {graphics_tab: settings_panel, rendering_tab: rendering_page,
		controls_tab: key_page, audio_tab: audio_page}
	_add_gameplay_page(tabs)
	_add_hud_page(tabs)
	for tab in tab_pages:
		tab.pressed.connect(_switch.bind(tab))
		pages.add_child(tab_pages[tab])
	_build_rendering()
	_build_audio()
	key_page.build(self)
	var back := _mk_button(pages, "SettingsBackButton", "Back")
	back.pressed.connect(show_main)

func _add_gameplay_page(tabs: HBoxContainer) -> void:
	var tab := _mk_button(tabs, "GameplayTab", "Gameplay")
	tabs.move_child(tab, 1)
	var page := VBoxContainer.new()
	page.name = "GameplayPanel"
	page.size_flags_vertical = SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 8)
	tab_pages[tab] = page
	var heading := Label.new()
	heading.text = "DIFFICULTY"
	heading.add_theme_color_override("font_color", ACCENT)
	page.add_child(heading)
	var group := ButtonGroup.new()
	var key := "gameplay/difficulty"
	_choices[key] = {}
	for value in SettingsStore.DIFFICULTIES.size():
		var caption: String = SettingsStore.DIFFICULTIES[value]
		var button := _mk_button(page, "Difficulty" + caption, caption)
		button.size_flags_vertical = SIZE_EXPAND_FILL
		_add_choice(button, group, key, value)
	var help := Label.new()
	help.name = "DifficultyHelp"
	help.text = "Peaceful keeps animals but removes monsters. Combat quests need Easy or higher.\nMedium is the original difficulty. You can change it while paused."
	help.add_theme_font_size_override("font_size", 19)
	page.add_child(help)

func _add_hud_page(tabs: HBoxContainer) -> void:
	var tab := _mk_button(tabs,"HudTab","HUD")
	var page := VBoxContainer.new()
	page.name = "HudPanel"
	page.size_flags_vertical = SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation",12)
	tab_pages[tab] = page
	var heading := Label.new()
	heading.text = "HUD SIZE"
	heading.add_theme_color_override("font_color",ACCENT)
	page.add_child(heading)
	var help := Label.new()
	help.text = "Auto adjusts to your screen. Larger sizes shrink to fit when space is tight."
	help.add_theme_font_size_override("font_size",18)
	help.add_theme_color_override("font_color",INK_DIM)
	page.add_child(help)
	for key in SettingsStore.HUD_PARTS:
		_choice_row(page, key.get_slice("/",1).capitalize(), SettingsStore.HUD_PARTS[key], key)
	var reset := _mk_button(page,"HudReset","Reset all to Auto")
	reset.pressed.connect(func():
		var changes := {}
		for key in SettingsStore.HUD_PARTS: changes[key] = 0
		SettingsStore.set_values(changes)
		_sync_rows())

func _build_audio() -> void:
	audio_page.add_theme_constant_override('separation',18)
	for bus in Mixer.BUSES:
		_add_slider_row(bus+'Volume',bus+':','audio/'+bus,0,100,1)
	_add_toggle_row('AudioMute','Mute all sound','audio/mute')

func _switch(selected: Button) -> void:
	key_page.select("Actions")
	for b in tab_pages:
		tab_pages[b].visible = b == selected
		if b == selected:
			b.add_theme_stylebox_override("normal",_sb_btn_accent)
		else:
			b.remove_theme_stylebox_override("normal")

func _listen(action: String) -> void:
	pending = "" if action == pending else action
	key_page.refresh(pending)

func _reset_keys() -> void:
	var edits := {}
	for a in Bindings.ACTIONS: edits[a] = Bindings.ACTIONS[a][1]
	_save_keys(edits)

func _save_keys(edits: Dictionary) -> void:
	var ok := Bindings.save(edits)
	_listen("")
	if not ok: key_hint.text = "Could not save your bindings."

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	if pending != "":
		get_viewport().set_input_as_handled()
		if event.keycode == KEY_ESCAPE:
			_listen("")
			return
		var why := Bindings.conflict(pending,event.keycode)
		if why != "":
			key_hint.text = why + ". Try another key or Esc."
			return
		_save_keys({pending:event.keycode})
	elif event.keycode == KEY_ESCAPE and card.visible:
		get_viewport().set_input_as_handled()
		if single_panel.visible and rename_actions.visible:
			_finish_rename()
		else:
			show_main()



func _spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c


func _mk_button(parent: Node, btn_name: String, label: String) -> Button:
	var b := Button.new()
	b.name = btn_name
	b.text = label
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 68 if _touch else 44
	if parent == main_box:
		b.custom_minimum_size.y = 68
		b.add_theme_font_size_override("font_size",26)
		if btn_name in ["SinglePlayerButton","ResumeButton"]:
			for state in ["normal","pressed","hover"]:
				var fill := Color("ffcf64") if state == "hover" else Color("ffb641")
				var style := _flat(fill, Color("c27623"),5,12)
				style.border_width_bottom = 5 if state != "pressed" else 1
				b.add_theme_stylebox_override(state,style)
			for c in ["font_color","font_focus_color","font_pressed_color","font_hover_color"]:
				b.add_theme_color_override(c,Color("212834"))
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
	hover_sfx.bus = &"Effects"
	hover_sfx.volume_db = -12.0
	add_child(hover_sfx)
	click_sfx = AudioStreamPlayer.new()
	click_sfx.name = "ClickSfx"
	click_sfx.stream = _mk_sfx_stream(620.0, 920.0, 0.09, 0.42)
	click_sfx.bus = &"Effects"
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


func _view(home: bool, worlds: bool) -> void:
	stage.get_node("VersionLabel").visible = home
	main_box.visible = home
	card.visible = not home
	_fit()
	for child in pages.get_children():
		child.visible = (child == single_panel) == worlds
	_switch(controls_tab if _touch else graphics_tab)
	if home or worlds:
		for page in tab_pages.values():
			page.hide()

func show_main() -> void:
	_view(true,false)

func show_single() -> void:
	_view(false,true)
	_refresh_saves()
	if not _touch:
		start_button.grab_focus()

func show_settings() -> void:
	_view(false,false)
	(controls_tab if _touch else graphics_tab).grab_focus()
	_sync_rows()
	_refresh_preset_highlight()


func _on_single_player_pressed() -> void:
	show_single()


func _on_settings_pressed() -> void:
	show_settings()


func _on_quit_pressed() -> void:
	get_tree().quit()


# ---- single player view ----------------------------------------------------

var delete_button: Button
var rename_button: Button
var start_button: Button
var play_actions: HBoxContainer
var rename_actions: HBoxContainer
var rename_seed: int
var _draft_name := ""
var confirm_delete: ConfirmationDialog
var delete_seed: int
var world_note: Label

func _request_delete() -> void:
	var rows := saves_list.get_selected_items()
	if rows.size() != 1: return
	delete_seed = _save_seeds[rows[0]]
	confirm_delete.dialog_text = "Move world %d to the Recycle Bin?\nThis includes terrain, builds and inventory.\nStart this seed again to generate a fresh world." % delete_seed
	confirm_delete.popup_centered()

func _delete_confirmed() -> void:
	if not delete_seed in _save_seeds: return
	var folder := WorldConfig.save_root.path_join("seed_%d" % delete_seed)
	var parent := DirAccess.open(WorldConfig.save_root)
	if parent == null or parent.is_link(folder.get_file()) or not DirAccess.dir_exists_absolute(folder):
		world_note.text = "Could not access this world."
		return
	var error := _trash_world(ProjectSettings.globalize_path(folder))
	if error != OK:
		world_note.text = "Could not remove world %d. Your save was kept." % delete_seed
		return
	seed_input.text = str(delete_seed)
	_refresh_saves()
	world_note.text = "World %d removed. Create a world to reuse this seed." % delete_seed

func _trash_world(path: String) -> Error:
	return OS.move_to_trash(path)

func _build_single_player() -> void:
	var fields := HBoxContainer.new()
	fields.add_theme_constant_override("separation", 16)
	single_panel.add_child(fields)
	name_input = _world_field(fields, "WorldNameInput", "World name")
	name_input.max_length = SaveNames.LIMIT
	name_input.text_submitted.connect(_name_submitted)
	seed_input = _world_field(fields, "SeedInput", "Seed", 310)
	seed_input.text = str(WorldConfig.DEFAULT_SEED)
	seed_input.max_length = 20
	if _touch:
		seed_input.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	seed_input.text_changed.connect(_on_seed_changed)
	play_actions = _world_actions()
	start_button = _mk_button(play_actions, "StartButton", "Create world")
	start_button.add_theme_stylebox_override("normal", _sb_btn_accent)
	start_button.pressed.connect(_on_start_pressed)
	_mk_button(play_actions, "NewSeed", "New seed").pressed.connect(_new_seed)
	_mk_button(play_actions, "SPBackButton", "Back").pressed.connect(show_main)
	rename_actions = _world_actions()
	var save := _mk_button(rename_actions, "SaveWorldName", "Save name")
	save.add_theme_stylebox_override("normal", _sb_btn_accent)
	save.pressed.connect(_save_name)
	_mk_button(rename_actions, "CancelRename", "Cancel").pressed.connect(_finish_rename)
	rename_actions.hide()
	var svl := Label.new()
	svl.text = "Saved worlds"
	svl.add_theme_font_size_override("font_size", 26)
	svl.add_theme_color_override("font_color", ACCENT)
	single_panel.add_child(svl)
	saves_list = ItemList.new()
	saves_list.name = "SavesList"
	saves_list.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	saves_list.add_theme_font_size_override("font_size", 21)
	single_panel.size_flags_vertical = SIZE_EXPAND_FILL
	saves_list.size_flags_vertical = SIZE_EXPAND_FILL
	saves_list.add_theme_constant_override("v_separation", 30 if _touch else 15)
	saves_list.item_selected.connect(_on_save_activated)
	saves_list.item_activated.connect(_on_save_activated)
	single_panel.add_child(saves_list)
	var actions := _world_actions()
	rename_button = _mk_button(actions, "RenameWorld", "Rename")
	rename_button.pressed.connect(_begin_rename)
	delete_button = _mk_button(actions,"DeleteWorld","Delete world")
	delete_button.add_theme_color_override("font_color",Color("ffab90"))
	delete_button.pressed.connect(_request_delete)
	world_note = Label.new()
	world_note.add_theme_font_size_override("font_size", 21 if _touch else 18)
	world_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	single_panel.add_child(world_note)
	confirm_delete = ConfirmationDialog.new()
	confirm_delete.title = "Delete world"
	confirm_delete.ok_button_text = "Delete world"
	confirm_delete.confirmed.connect(_delete_confirmed)
	add_child(confirm_delete)


func _world_actions() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	single_panel.add_child(row)
	return row


func _world_field(fields: HBoxContainer, id: String, caption: String, width := 0) -> LineEdit:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = SIZE_EXPAND_FILL if width == 0 else SIZE_FILL
	column.custom_minimum_size.x = width
	fields.add_child(column)
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", 26)
	label.add_theme_color_override("font_color", ACCENT)
	column.add_child(label)
	var field := LineEdit.new()
	field.name = id
	field.add_theme_color_override("font_uneditable_color", Color("bed2e2"))
	field.add_theme_color_override("font_placeholder_color", INK_DIM)
	field.add_theme_font_size_override("font_size", 22 if _touch else 20)
	field.custom_minimum_size.y = 64 if _touch else 50
	column.add_child(field)
	return field


func _on_seed_changed(t: String) -> void:
	# sanitize to digits + a single optional leading minus (int64 seeds)
	var out := ""
	for i in t.length():
		var c := t[i]
		if (c >= "0" and c <= "9") or (c == "-" and i == 0):
			out += c
	if out != t:
		seed_input.text = out
	_sync_seed()


func _valid_seed() -> bool:
	# Don't silently select the default save mid-edit, or clamp an overflow
	# to a different seed. Accept zero, negative seeds and leading zeroes.
	var text := seed_input.text
	if not text.is_valid_int(): return false
	var digits := text.trim_prefix("-").lstrip("0")
	var limit := "9223372036854775808" if text.begins_with("-") else "9223372036854775807"
	return digits.length() < limit.length() or (digits.length() == limit.length() and digits <= limit)


func _refresh_saves() -> void:
	saves_list.clear()
	_save_seeds.clear()
	var lst := SettingsStore.list_world_saves()
	if lst.is_empty():
		saves_list.add_item("(no saved worlds yet)", null, false)
	for entry in lst:
		var sd := int(entry["seed"])
		_set_world_row(saves_list.add_item(""), sd)
		_save_seeds.append(sd)
	_sync_seed()


func _set_world_row(row: int, sd: int) -> void:
	var title := SaveNames.read(sd)
	saves_list.set_item_text(row, "%s   /   Seed %d" % ["World" if title.is_empty() else title, sd])
	saves_list.set_item_metadata(row, title)


func _new_seed() -> void:
	var sd := randi_range(1, 999999999)
	while sd in _save_seeds:
		sd += 1
	seed_input.text = str(sd)
	_sync_seed()
	if not _touch:
		name_input.grab_focus()


func _sync_seed() -> void:
	# Typing an existing seed resumes that world, never implicitly renames it.
	# Keep the new-world draft separate while editing through a matching seed.
	var valid := _valid_seed()
	var idx := _save_seeds.find(seed_input.text.to_int()) if valid else -1
	var existing := idx >= 0
	if name_input.editable and not rename_actions.visible:
		_draft_name = name_input.text
	name_input.editable = not existing
	name_input.focus_mode = FOCUS_NONE if existing else FOCUS_ALL
	name_input.text = saves_list.get_item_metadata(idx) if existing else _draft_name
	name_input.placeholder_text = "World" if existing else "Optional · up to %d characters" % SaveNames.LIMIT
	start_button.disabled = not valid
	start_button.text = "Play world" if existing else "Create world"
	delete_button.disabled = not existing
	rename_button.disabled = not existing
	if existing:
		saves_list.select(idx)
		saves_list.ensure_current_is_visible()
		world_note.text = "Choose New seed to create a different world."
	else:
		saves_list.deselect_all()
		world_note.text = "Choose a saved world or start with a new seed." if valid else "Enter a valid seed or choose New seed."


func _on_save_activated(idx: int) -> void:
	if idx < 0 or idx >= _save_seeds.size():
		return
	if not rename_actions.visible:
		seed_input.text = str(_save_seeds[idx])
		_sync_seed()


func _begin_rename() -> void:
	var rows := saves_list.get_selected_items()
	if rows.size() != 1: return
	rename_seed = _save_seeds[rows[0]]
	play_actions.hide()
	rename_actions.show()
	seed_input.editable = false
	seed_input.focus_mode = FOCUS_NONE
	saves_list.mouse_filter = MOUSE_FILTER_IGNORE
	saves_list.focus_mode = FOCUS_NONE
	delete_button.disabled = true
	rename_button.disabled = true
	name_input.editable = true
	name_input.focus_mode = FOCUS_ALL
	name_input.grab_focus()
	name_input.edit()
	name_input.select_all()
	world_note.text = "Leave the name blank to restore the default."


func _finish_rename() -> void:
	seed_input.editable = true
	seed_input.focus_mode = FOCUS_ALL
	saves_list.mouse_filter = MOUSE_FILTER_STOP
	saves_list.focus_mode = FOCUS_ALL
	_sync_seed()
	rename_actions.hide()
	play_actions.show()
	rename_button.grab_focus()


func _name_submitted(_text: String) -> void:
	if rename_actions.visible:
		_sfx_click()
		_save_name()
	else:
		seed_input.grab_focus()


func _save_name() -> void:
	if not rename_actions.visible: return
	if not SaveNames.write(rename_seed, name_input.text, false):
		world_note.text = "Could not save the name. Try again or cancel."
		return
	_set_world_row(_save_seeds.find(rename_seed), rename_seed)
	_finish_rename()
	world_note.text = "World name saved for seed %d." % rename_seed


func _on_start_pressed() -> void:
	# THE SEED MECHANISM (M7 API): process-global WorldConfig static pair;
	# WorldRoot resolves world_seed=0 -> WorldConfig.seed at _ready.
	if rename_actions.visible or not _valid_seed(): return
	var sd := seed_input.text.to_int()
	if not sd in _save_seeds and not SaveNames.write(sd, name_input.text, true):
		world_note.text = "Could not save the world name. Check the seed and try again."
		return
	WorldConfig.set_world(sd, WorldConfig.save_root)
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


func _build_rendering() -> void:
	rendering_page.name = "RenderingPanel"
	rendering_page.custom_minimum_size.y = 482
	rendering_page.add_theme_constant_override("separation", 10)
	if _launch_driver.is_empty():
		_launch_driver = SettingsStore.current().get("graphics/driver", "auto")
	_render_choice("DriverChoice", "Graphics driver", "graphics/driver",
		{"Auto": "auto", "Vulkan": "vulkan", "DirectX 12": "d3d12", "Compatibility": "gl_compatibility"},
		"Auto prefers DirectX 12 on Windows with Adreno and Vulkan elsewhere.")
	driver_status.name = "DriverStatus"
	driver_status.add_theme_color_override("font_color", ACCENT)
	rendering_page.add_child(driver_status)
	_render_choice("ResolutionChoice", "3D render resolution", "graphics/render_percent",
		{"Auto": 0, "60%": 60, "70%": 70, "85%": 85, "100%": 100},
		"Auto uses 70% on high-resolution Adreno displays and native resolution elsewhere.\nLower values improve performance without shrinking the interface.")
	_render_choice("StrengthChoice", "Ray strength", "graphics/shaft_strength",
		{"Subtle": 1, "Strong": 2, "Dramatic": 3},
		"Adjusts sunlight through mist. Turn on Volumetric rays in Game & graphics.\nRequires Forward+ (Vulkan or DirectX 12).")


func _render_choice(node_name: String, title: String, key: String, options: Dictionary, hint: String) -> void:
	if rendering_page.get_child_count() > 0:
		rendering_page.add_child(_spacer(14))
		rendering_page.add_child(HSeparator.new())
	var row := HBoxContainer.new()
	rendering_page.add_child(row)
	var label := Label.new()
	label.text = title
	label.add_theme_font_size_override("font_size", 24)
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(label)
	var choice := OptionButton.new()
	choice.name = node_name
	choice.custom_minimum_size = Vector2(300, 48)
	for caption in options:
		choice.add_item(caption)
		choice.set_item_metadata(choice.item_count - 1, options[caption])
	row.add_child(choice)
	var popup := choice.get_popup()
	popup.add_theme_stylebox_override("panel", _flat(Color("102232"), ACCENT, 5, 8))
	popup.add_theme_stylebox_override("hover", _sb_btn_accent)
	popup.add_theme_constant_override("v_separation", 10)
	choice.mouse_entered.connect(_sfx_hover)
	choice.item_selected.connect(func(index: int) -> void:
		_sfx_click()
		_on_setting_changed(key, choice.get_item_metadata(index), null)
		if key == "graphics/driver":
			_update_driver_status())
	_rows[key] = [choice, null]
	var help := Label.new()
	help.text = hint
	help.add_theme_color_override("font_color", Color("bed2e2"))
	help.add_theme_font_size_override("font_size", 19)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rendering_page.add_child(help)


func _update_driver_status() -> void:
	var driver := RenderingServer.get_current_rendering_driver_name()
	var active: String = {"vulkan": "Vulkan", "d3d12": "DirectX 12"}.get(driver, driver)
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		active = "Compatibility (%s)" % driver
	var changed: bool = SettingsStore.current().get("graphics/driver", "auto") != _launch_driver
	driver_status.text = "Active: %s   •   %s" % [active, "Restart needed. Saved for next normal launch." if changed else "Driver changes require a restart."]


func _build_touch_tabs() -> void:
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 12)
	pages.add_child(tabs)
	controls_tab = _mk_button(tabs, "TouchTab", "Touch")
	graphics_tab = _mk_button(tabs, "GraphicsTab", "Graphics")
	audio_tab = _mk_button(tabs, "AudioTab", "Audio")
	var keyboard_tab := _mk_button(tabs, "KeyboardTab", "Key bindings & Magic")
	var touch_page := VBoxContainer.new()
	touch_page.add_theme_constant_override("separation", 10)
	tab_pages = {controls_tab: touch_page, graphics_tab: settings_panel, audio_tab: audio_page,
		keyboard_tab: key_page}
	_add_gameplay_page(tabs)
	_add_hud_page(tabs)
	for tab in tab_pages:
		tab.pressed.connect(_switch.bind(tab))
		var page: VBoxContainer = tab_pages[tab]
		page.custom_minimum_size.y = 446
		pages.add_child(page)
	_choice_row(touch_page, "Size", "Control size", "touch/size")
	_choice_row(touch_page, "Opacity", "Control opacity", "touch/opacity")
	_choice_row(touch_page, "Sensitivity", "Look sensitivity", "touch/sensitivity")
	_choice_row(touch_page, "LeftHanded", "Left-handed", "touch/left_handed")
	_choice_row(touch_page, "InvertY", "Invert vertical look", "touch/invert_y")
	_choice_row(touch_page, "AutoJump", "Auto jump", "touch/auto_jump")
	_build_audio()
	key_page.build(self)
	_mk_button(pages, "SettingsBackButton", "Back").pressed.connect(show_main)


# Direct choices keep every value visible without opening a native popup.
func _choice_row(page: VBoxContainer, id: String, title: String, key: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	var label := Label.new()
	label.text = title
	label.custom_minimum_size.x = 186 if key in SettingsStore.HUD_PARTS else 220
	row.add_child(label)
	var group := ButtonGroup.new()
	_choices[key] = {}
	var values: Array = SettingsStore.TOUCH_CHOICES.get(key, SettingsStore.RENDER_PERCENTAGES)
	if key in SettingsStore.HUD_PARTS: values = SettingsStore.HUD_SIZES
	for value in values:
		var caption := str(value) + "%"
		if value is bool:
			caption = "On" if value else "Off"
		elif value == 0:
			caption = "Auto"
		var button := _mk_button(row, id + caption.trim_suffix("%"), caption)
		if key in SettingsStore.HUD_PARTS:
			button.add_theme_font_size_override("font_size",18)
			button.custom_minimum_size.y = 58
		_add_choice(button, group, key, value)


func _add_choice(button: Button, group: ButtonGroup, key: String, value: Variant) -> void:
	button.toggle_mode = true
	button.button_group = group
	button.add_theme_stylebox_override("pressed", _sb_btn_accent)
	button.add_theme_stylebox_override("hover_pressed", _sb_btn_accent)
	button.pressed.connect(_on_setting_changed.bind(key, value, null))
	_choices[key][value] = button


func _build_settings() -> void:
	if _touch:
		_choice_row(settings_panel, "Resolution", "3D resolution", "graphics/render_percent")
	else:
		_header("PLAYER", "PlayerGroupLabel")
		_add_slider_row("SensSlider", "Mouse look:", "player/mouse_sensitivity",
			SENS_MIN, SENS_MAX, SENS_STEP)
	_add_slider_row("FovSlider", "Field of view:", "player/fov",
		FOV_MIN, FOV_MAX, 1.0)
	_add_slider_row("ViewDistSlider", "View distance:", "player/view_distance_blocks",
		0.0, VD_MAX, VD_STEP)
	if not _touch:
		_add_toggle_row("FullscreenToggle", "Fullscreen", "window/fullscreen")
	_header("GRAPHICS", "GraphicsGroupLabel")
	_add_toggle_row("TexturesToggle", "Block textures", "graphics/textures")
	_add_toggle_row("FogToggle", "Dynamic fog", "graphics/fog")
	_add_slider_row("FogDensitySlider", "Fog density:", "graphics/fog_density",
		0.0002, FOG_DENS_MAX, FOG_DENS_STEP)
	var lighting := HBoxContainer.new()
	settings_panel.add_child(lighting)
	for option in [["SkyToggle","Procedural sky","graphics/sky"],
		["LightingToggle","Enhanced lighting","graphics/enhanced_lighting"],
		["ShaftsToggle","Volumetric rays","graphics/shafts"],
		["RaysToggle","Water reflections","graphics/ray_reflections"]]:
		if _touch and option[0] != "SkyToggle":
			continue
		_add_toggle_row(option[0],option[1],option[2])
		var toggle:CheckBox = _rows[option[2]][0]
		toggle.reparent(lighting,false)
		if option[0]!='SkyToggle':
			toggle.tooltip_text = "Forward+ only. Takes effect when entering a world."
			if option[0]=='RaysToggle': toggle.tooltip_text = "Screen-space ray tracing on water. "+toggle.tooltip_text
			toggle.disabled = RenderingServer.get_current_rendering_method()!='forward_plus' and DisplayServer.get_name()!='headless'
	_add_slider_row("DayLengthSlider", "Day/night cycle:", "graphics/day_length",
		60.0, 1800.0, 30.0)
	_add_slider_row("CaveDarknessSlider", "Cave darkness:", "graphics/cave_darkness",
		0.0, 1.0, 0.05)
	if _touch:
		_tabs()
		return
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
	_tabs()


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
	lbl.custom_minimum_size = Vector2(215, 0)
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
	(audio_page if key.begins_with('audio/') else settings_panel).add_child(hb)
	s.value_changed.connect(
		func(val: float) -> void: _on_setting_changed(key, val, v))
	_rows[key] = [s, v]


func _add_toggle_row(row_name: String, human: String, key: String) -> void:
	var c := CheckBox.new()
	c.name = row_name
	c.text = human
	c.button_pressed = bool(SettingsStore.current().get(key, false))  # live initial state
	(audio_page if key.begins_with('audio/') else settings_panel).add_child(c)
	c.toggled.connect(
		func(on: bool) -> void: _on_setting_changed(key, on, null))
	_rows[key] = [c, null]


func _on_setting_changed(key: String, val, vlabel: Label) -> void:
	var changes := {key: val}
	if key == "graphics/fog_density":
		changes["graphics/fog"] = true
		_rows["graphics/fog"][0].set_pressed_no_signal(true)
	SettingsStore.set_values(changes)
	if key.begins_with('audio/'):Mixer.apply(SettingsStore.current())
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
	if not _touch:
		_update_driver_status()
	var cur := SettingsStore.current()
	for key in _choices:
		_choices[key][cur[key]].button_pressed = true
	for key in _rows:
		var pair: Array = _rows[key]
		var c = pair[0]
		if c is HSlider:
			c.set_value_no_signal(float(cur.get(key, c.value)))
		elif c is OptionButton:
			for index in c.item_count:
				if c.get_item_metadata(index) == cur.get(key):
					c.select(index)
					break
		elif c is CheckBox:
			c.set_pressed_no_signal(bool(cur.get(key, c.button_pressed)))
		if pair[1] != null:
			(pair[1] as Label).text = _fmt_value(key, float(cur.get(key, 0.0)))


func _fmt_value(key: String, val: float) -> String:
	if key.begins_with('audio/'):return str(roundi(val))+'%'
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
			return "%d%%" % roundi(val*100.0/FOG_DENS_MAX)
		"graphics/day_length":
			var mn := val / 60.0
			if abs(mn - round(mn)) < 0.01:
				return "%d min" % int(round(mn))
			return "%.1f min" % mn
		"graphics/cave_darkness":
			return "%d%%" % int(round(val * 100.0))
		_:
			return str(val)
