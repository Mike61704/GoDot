extends GameMenu
## The same settings pages as the title, without a second world or music track.
var world
var initial: Dictionary

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var shade:=ColorRect.new()
	shade.color=Color("081420a6")
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(shade)
	_build_theme()
	_build_stage()
	_build_settings()
	_build_sfx()
	var frame:=Panel.new()
	frame.position=Vector2(326,161)
	frame.size=Vector2(548,405)
	frame.add_theme_stylebox_override("panel",_flat(Color("102232fa"),Color("547184"),8,0))
	main_box.add_sibling(frame)
	stage.move_child(frame,0)
	main_box.visibility_changed.connect(func(): frame.visible=main_box.visible)
	main_box.position=Vector2(358,200)
	main_box.size=Vector2(484,348)
	var title:Label=main_box.get_node("TitleLabel")
	title.text="Paused"
	title.add_theme_font_size_override("font_size",38)
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var note:=Label.new()
	note.name="Hint"
	note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_color_override("font_color",Color("c3d4df"))
	note.add_theme_font_size_override("font_size",17)
	note.custom_minimum_size.y=28
	var gap:=main_box.get_child(1)
	gap.replace_by(note)
	gap.queue_free()
	_mk_button(main_box,"ResumeButton","Resume").pressed.connect(finish.bind(false))
	_mk_button(main_box,"SettingsButton","Settings").pressed.connect(show_settings)
	_mk_button(main_box,"SaveTitleButton","Save & Return to Title").pressed.connect(finish.bind(true))
	ready_built=true

func begin(host) -> void:
	world=host
	initial=SettingsStore.current().duplicate(true)
	show()
	show_main()

func show_main() -> void:
	super.show_main()
	stage.get_node("VersionLabel").hide()
	var hint:Label=main_box.get_node("Hint")
	hint.text="Choose Resume to return to your world." if _touch else "Esc to resume   /   Settings for controls and HUD size"
	var cfg:=SettingsStore.current()
	for key in ["player/view_distance_blocks","graphics/textures","graphics/fog","graphics/fog_density","graphics/sky","graphics/enhanced_lighting","graphics/shaft_strength","graphics/shafts","graphics/ray_reflections","graphics/cave_darkness"]:
		if initial.get(key)!=cfg.get(key):
			hint.text="World graphics and distance update on the next load."
			break
	main_box.get_node("ResumeButton").grab_focus()

func back() -> void:
	if pending!="": _listen("")
	elif card.visible: show_main()
	else: finish(false)

func _input(event: InputEvent) -> void:
	if not visible: return
	if event is InputEventKey and event.keycode==KEY_ESCAPE and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		back()
	else:
		super._input(event)

func finish(leave: bool) -> void:
	if not visible: return
	# Save while gameplay is still frozen. Only the scene switch is deferred.
	if leave and (not world._inv_loaded or world.player_held_by_stream):
		main_box.get_node("Hint").text="Resume to finish loading, then retry saving."
		return
	if leave and not world._do_menu_return():
		main_box.get_node("Hint").text="Save failed. Check free space and retry."
		main_box.get_node("SaveTitleButton").grab_focus()
		return
	hide()
	var cfg:=SettingsStore.current()
	var controls=world.get_node_or_null("TouchControls")
	# A fresh world's live values can differ from the settings defaults.
	if initial["player/mouse_sensitivity"]!=cfg["player/mouse_sensitivity"]:
		world.player.mouse_sensitivity=cfg["player/mouse_sensitivity"]
	if initial["player/fov"]!=cfg["player/fov"]:
		world.player.camera().fov=cfg["player/fov"]
	if initial["graphics/day_length"]!=cfg["graphics/day_length"]:
		world._day_len=cfg["graphics/day_length"]
	if initial["window/fullscreen"]!=cfg["window/fullscreen"]:
		SettingsStore.apply_window_mode_from_settings()
	if initial["graphics/render_percent"]!=cfg["graphics/render_percent"]:
		preload("res://scripts/graphics_boot.gd").apply_scale(get_viewport())
	# Resizing while paused may have applied an intermediate selection.
	if controls:
		controls.settings=cfg
		controls.player.touch_auto_jump=cfg["touch/auto_jump"]
		controls._layout()
	if world.hud and not leave: world.hud.refresh_scale()
	get_parent().process_mode=Node.PROCESS_MODE_DISABLED
	if leave:
		# Unpause after the queued scene switch, not for one last pickup tick.
		get_tree().set_deferred("paused",false)
	else:
		get_tree().paused=false
		world.player.resume_capture()
	if controls: controls._sync_modal()
