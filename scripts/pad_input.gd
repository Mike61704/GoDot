extends CanvasLayer
## One local player. Godot maps Xbox, SDL and Android devices to JoyAxis/JoyButton.
## Own only the events we generate; leave InputMap and the OS pointer alone.
const PanelTheme := preload("res://scripts/panel_style.gd")
const DEAD := .20
const MOUSE_DEVICE := 40
const GRIMOIRE_HOLD_MS := 450
var device := -1
var show_buttons := false
var focused := true
var left := Vector2.ZERO
var right := Vector2.ZERO
var pointer := Node2D.new()
var click := false
var held := {}

# Character and Merchant receive events before the global pointer. Keep focus
# per panel, and send UI actions rather than keys that may be bound to shortcuts.
class PanelNavigation:
	const DIRECTIONS := {JOY_BUTTON_DPAD_LEFT:&"ui_left", JOY_BUTTON_DPAD_RIGHT:&"ui_right",
		JOY_BUTTON_DPAD_UP:&"ui_up", JOY_BUTTON_DPAD_DOWN:&"ui_down"}
	var dpad := false
	var accepting := false

	func route(panel: Node, event: InputEvent) -> void:
		var pad := panel.get_node_or_null("/root/GraphicsBoot/PadInput")
		if event is InputEventJoypadMotion:
			if pad and pad.guide.visible: return
			if event.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y] and absf(event.axis_value) > DEAD:
				dpad = false
			return
		var id: int = event.button_index
		if id not in DIRECTIONS and id != JOY_BUTTON_A: return
		var viewport := panel.get_viewport()
		if pad and pad.guide.visible:
			viewport.set_input_as_handled()
			return
		if id == JOY_BUTTON_A:
			if event.pressed: accepting = dpad or not pad or not pad.pointer.visible
			if not accepting: return
		elif event.pressed:
			# The release of the Down that opened Grimoire isn't navigation.
			dpad = true
		var action := InputEventAction.new()
		action.action = DIRECTIONS.get(id,&"ui_accept")
		action.pressed = event.pressed
		viewport.push_input(action,true)
		viewport.set_input_as_handled()

# Pseudo-buttons kept separate from Godot's digital button range.
const RT := 100
const LT := 101
const SHORTCUTS := {
	JOY_BUTTON_X:"interact", JOY_BUTTON_Y:"inventory", JOY_BUTTON_RIGHT_STICK:"eat",
	JOY_BUTTON_DPAD_LEFT:"craft", JOY_BUTTON_DPAD_RIGHT:"character", JOY_BUTTON_DPAD_UP:"map"
}
var world: Node
var playing := false
var moving := false
var sprint := false
var guard_code := 0
var jump_code := 0
var triggers := {}
var down_deadline := 0

# Check on release too: a long frame may straddle the hold threshold.
func _resolve_down(released: bool) -> void:
	if not down_deadline: return
	var long_press := Time.get_ticks_msec() >= down_deadline
	if not released and not long_press: return
	down_deadline = 0
	if long_press:
		_key(Bindings.key("grimoire"))
		_sync()
		if not playing: _move(Vector2.ZERO)
	else:
		_key(Bindings.key("summon"))

func _sync() -> void:
	var scene := get_tree().current_scene
	if not scene or not scene.has_method("_cancel_world_input") or scene.scripted_drive:
		scene = null
	var active: bool = scene and is_instance_valid(scene.player) and scene.player.captured() \
		and not scene.player.inventory_open and not get_tree().paused
	if scene != world or active != playing:
		_cancel()
		world = scene
		playing = active
		# A newly opened panel can consume releases (D-pad focus in
		# Character / shop). Only analog triggers need a latch across modes.
		for id in held.keys():
			if id not in [RT,LT]: held.erase(id)

func _move_player(value: Vector2) -> void:
	if not moving and value.is_zero_approx(): return
	moving = false
	if not is_instance_valid(world) or not is_instance_valid(world.player): return
	# The existing analog channel feeds walking, boats and mounted travel.
	# A finger on the touch stick takes priority until lifted.
	var controls := world.get_node_or_null("TouchControls")
	if controls and controls.fingers.find_key("move") != null: return
	world.player.touch_move = value
	moving = not value.is_zero_approx()

func _hold_key(code: int, down: bool) -> int:
	# Shield and ladder checks poll the bound key. Release the original key
	# even if the binding changes between press and release.
	if code:
		var e := InputEventKey.new()
		# Remapped InputMap keys match the default keyboard device.
		e.set_meta("pad_key", true)
		e.keycode = code
		e.pressed = down
		Input.parse_input_event(e)
	return code if down else 0

func _world_button(index: MouseButton, down: bool) -> void:
	# As with TouchControls, never send gameplay clicks into the GUI.
	var e := InputEventMouseButton.new()
	e.button_index = index
	e.pressed = down
	world._unhandled_input(e)

func _play_button(id: int, down: bool) -> void:
	match id:
		JOY_BUTTON_A: jump_code = _hold_key(Bindings.key("jump") if down else jump_code,down)
		JOY_BUTTON_B: guard_code = _hold_key(Bindings.key("guard") if down else guard_code,down)
		JOY_BUTTON_LEFT_STICK:
			if down: Input.action_press("sprint")
			elif sprint: Input.action_release("sprint")
			sprint = down
		RT, LT:
			if not down and not triggers.has(id): return
			if down: triggers[id] = true
			else: triggers.erase(id)
			_world_button(MOUSE_BUTTON_LEFT if id == RT else MOUSE_BUTTON_RIGHT,down)
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
			if down: _world_button(MOUSE_BUTTON_WHEEL_UP if id == JOY_BUTTON_LEFT_SHOULDER else MOUSE_BUTTON_WHEEL_DOWN,true)
		JOY_BUTTON_START:
			if down: _pause()
		JOY_BUTTON_DPAD_DOWN:
			if down: down_deadline = Time.get_ticks_msec() + GRIMOIRE_HOLD_MS
			else: _resolve_down(true)
		_:
			if down and id in SHORTCUTS: _key(Bindings.key(SHORTCUTS[id]))

func _trigger(id: int, value: float) -> void:
	_button(id,value >= (.28 if held.has(id) else .55))


var scroll_delay := 0.0
var pause_panel: ColorRect
var touch_source := -1

func _pause() -> void:
	world._cancel_world_input()
	var controls := world.get_node_or_null("TouchControls")
	if controls:
		controls.back()
		return
	if not pause_panel:
		pause_panel = ColorRect.new()
		pause_panel.color = Color("0b131edb")
		add_child(pause_panel)
		pause_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var box := VBoxContainer.new()
		pause_panel.add_child(box)
		box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		box.grow_horizontal = Control.GROW_DIRECTION_BOTH
		box.grow_vertical = Control.GROW_DIRECTION_BOTH
		box.add_theme_constant_override("separation",12)
		var title := Label.new()
		title.text = "Paused"
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.add_theme_font_size_override("font_size",28)
		title.add_theme_color_override("font_color",Color("ffca73"))
		box.add_child(title)
		for label in ["Resume", "Save & Quit"]:
			var button := Button.new()
			button.text = label
			PanelTheme.skin(button,label == "Resume")
			button.custom_minimum_size = Vector2(248,52)
			button.focus_mode = Control.FOCUS_NONE
			button.pressed.connect(_resume.bind(label == "Save & Quit"))
			box.add_child(button)
		var hint := Label.new()
		hint.text = "Hold View / Select for controls"
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hint.add_theme_color_override("font_color",PanelTheme.SOFT)
		box.add_child(hint)
		move_child(pointer,-1)
		move_child(guide,-1)
	pause_panel.show()
	world.player.release_capture()
	get_tree().paused = true

func _resume(leave := false) -> void:
	pause_panel.hide()
	get_tree().paused = false
	if leave: world.return_to_menu()
	else: world.player.resume_capture()

func _back() -> void:
	if pause_panel and pause_panel.visible:
		_resume()
	elif world and world.get_node_or_null("TouchControls"):
		world.get_node("TouchControls").back()
	elif world and not world.player.inventory_open and not get_tree().paused:
		world.player.resume_capture()
	else:
		_key(KEY_ESCAPE)

func _click(down: bool) -> void:
	if not down and not click: return
	if not pointer.visible: _move(Vector2.ZERO)
	var controls := world.get_node_or_null("TouchControls") if world else null
	# Touch-only overlay targets are painted, not Godot Buttons.
	if controls and down:
		if controls.zones.back.has_point(pointer.position):
			controls.back()
			return
		if controls.pause_open:
			if controls.zones.exit.has_point(pointer.position):
				get_tree().paused = false
				world.return_to_menu()
			return
	_mouse(MOUSE_BUTTON_LEFT,down)
	# Mobile bag selects on press, not release. A stationary tap still
	# selects; a drag to another slot finishes with a second real tap.
	if controls and world.hud.is_inventory_open() and not world._inventory.is_creative():
		var slot: int = world.hud._panel_slot_at(pointer.position)
		if down:
			touch_source = slot
		elif slot >= 0 and slot != touch_source and touch_source >= 0 and world.hud._drag_slot == touch_source:
			_mouse(MOUSE_BUTTON_LEFT,true)
			_mouse(MOUSE_BUTTON_LEFT,false)

func _scroll(value: float, delta: float) -> void:
	if absf(value) < .18:
		scroll_delay = 0
		return
	scroll_delay -= delta
	if scroll_delay > 0: return
	scroll_delay = .08 / absf(value)
	var index := MOUSE_BUTTON_WHEEL_UP if value < 0 else MOUSE_BUTTON_WHEEL_DOWN
	_mouse(index,true)
	_mouse(index,false)


# Keep the reference silent: gameplay and UI already own confirmation sounds.
var guide := Node2D.new()
const COLUMNS := [
	[["LS", "Move"], ["RS", "Look"], ["A", "Jump / swim up"], ["LS press", "Hold to sprint"],
	["RT", "Attack / mine / rotate"], ["LT", "Use / place"], ["B", "Hold to guard"], ["LB / RB", "Cycle hotbar"]],
	[["X", "Use · View+X pick up"], ["RS press", "Eat / drink / nock"], ["Y", "Inventory"], ["D-left", "Crafting"],
	["D-right", "Character"], ["D-up", "Map"], ["D-down", "Tap to summon"], ["D-down", "Hold for Grimoire"], ["Menu", "Pause / back"]]
]

func _draw_guide() -> void:
	var view := get_viewport().get_visible_rect()
	var scale_ui := minf(1.6,minf(view.size.x/576,view.size.y/360))
	var gold := Color("ffd087")
	var ink := Color("fff4da")
	var font := ThemeDB.fallback_font
	guide.draw_rect(view,Color("061018a8"))
	var origin := view.get_center() - Vector2(278,169) * scale_ui
	guide.draw_set_transform(origin,0,Vector2.ONE * scale_ui)
	guide.draw_rect(Rect2(0,0,556,338),Color("14242e"))
	guide.draw_rect(Rect2(1,1,554,336),Color("b99560"),false,2)
	guide.draw_string(font,Vector2(17,30),"Controller",HORIZONTAL_ALIGNMENT_LEFT,-1,21,ink)
	guide.draw_string(font,Vector2(17,28),"Hold View / Select for this guide",HORIZONTAL_ALIGNMENT_RIGHT,522,14,gold)
	for column in 2:
		for row in COLUMNS[column].size():
			var pair: Array = COLUMNS[column][row]
			var point := Vector2(17+column*267,64+row*24)
			guide.draw_rect(Rect2(point-Vector2(1,16),Vector2(73,22)),Color("293e49"))
			guide.draw_string(font,point,pair[0],HORIZONTAL_ALIGNMENT_CENTER,71,14,gold)
			guide.draw_string(font,point+Vector2(82,0),pair[1],HORIZONTAL_ALIGNMENT_LEFT,-1,15,ink)
	guide.draw_line(Vector2(17,271),Vector2(539,271),Color("866e52"),1)
	guide.draw_string(font,Vector2(17,296),"MENUS     LS   Move pointer         RS   Scroll up / down",HORIZONTAL_ALIGNMENT_LEFT,-1,15,gold)
	guide.draw_string(font,Vector2(17,320),"A   Click or hold to drag          X   Right click          B   Back",HORIZONTAL_ALIGNMENT_LEFT,-1,15,ink)

func _ready() -> void:
	layer = 120
	process_mode = PROCESS_MODE_ALWAYS
	pointer.name = "Pointer"
	pointer.hide()
	pointer.draw.connect(_draw_pointer)
	add_child(pointer)
	guide.name = "Guide"
	guide.draw.connect(_draw_guide)
	guide.hide()
	add_child(guide)
	Input.joy_connection_changed.connect(_connection)
	get_window().focus_exited.connect(_blur)
	get_window().focus_entered.connect(_focus)
	get_viewport().size_changed.connect(_cancel)

func _connection(id: int, connected: bool) -> void:
	if not connected and id == device:
		_cancel()
		device = -1
		show_buttons = false
		held.clear()

func _blur() -> void:
	focused = false
	held.clear()
	_cancel()

func _focus() -> void:
	focused = true

func _notification(what: int) -> void:
	if not is_node_ready(): return
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT]: _blur()
	if what in [NOTIFICATION_APPLICATION_RESUMED,NOTIFICATION_APPLICATION_FOCUS_IN]: _focus()

func _cancel() -> void:
	down_deadline = 0
	held.erase(JOY_BUTTON_DPAD_DOWN)
	guide.hide()
	_move_player(Vector2.ZERO)
	if sprint: Input.action_release("sprint")
	sprint = false
	guard_code = _hold_key(guard_code,false)
	jump_code = _hold_key(jump_code,false)
	if not triggers.is_empty() and is_instance_valid(world): world._cancel_world_input()
	triggers.clear()
	left = Vector2.ZERO
	right = Vector2.ZERO
	if click:
		_mouse(MOUSE_BUTTON_LEFT,false,true)
		if touch_source >= 0 and is_instance_valid(world) and is_instance_valid(world.hud):
			world.hud._cancel_drag()
			world.hud._refresh_panel()
	touch_source = -1
	scroll_delay = 0
	pointer.hide()

func prompt(text: String) -> String:
	if not show_buttons or text.is_empty(): return text
	var use := OS.get_keycode_string(Bindings.key("interact"))
	var eat := OS.get_keycode_string(Bindings.key("eat"))
	text = text.replace("Shift+"+use+" ", "View+X ")
	# Wolf orders put the binding after the name and current order.
	text = text.replace(" RMB   ", " LT   ").replace(" Use   ", " LT   ")
	if text.begins_with("Tap Drink"): return text.replace("Tap Drink", "RS Drink")
	for pair in [["RMB", "LT"], ["Use", "LT"], ["Interact", "X"], [use, "X"], [eat,"RS"]]:
		if text.begins_with(pair[0]+" "):
			text = pair[1] + text.trim_prefix(pair[0])
			break
	if "Dismount" in text and "Gallop" in text:
		return "X Dismount • A Jump • LS Gallop"
	return text.replace(OS.get_keycode_string(Bindings.key("rotate"))+"   Rotate", "RT   Rotate")

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or (event is InputEventMouseButton and event.device != MOUSE_DEVICE): show_buttons = false
	if event is InputEventKey and event.pressed and not event.has_meta("pad_key"): show_buttons = false
	if pause_panel and pause_panel.visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_resume()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch or (event is InputEventMouse and event.device != MOUSE_DEVICE):
		if pointer.visible and not click: pointer.hide()
		return
	if not (event is InputEventJoypadMotion or event is InputEventJoypadButton): return
	# Consume before Godot's default ui_accept/cancel and focus traversal.
	get_viewport().set_input_as_handled()
	if not focused: return
	if event.device != device:
		if event is InputEventJoypadMotion and absf(event.axis_value) <= DEAD: return
		if event is InputEventJoypadButton and not event.pressed: return
		if device >= 0 and not held.is_empty(): return
		_cancel()
		device = event.device
	if event is InputEventJoypadButton or absf(event.axis_value) > DEAD: show_buttons = true
	_sync()
	if event is InputEventJoypadMotion:
		match event.axis:
			JOY_AXIS_LEFT_X: left.x = event.axis_value
			JOY_AXIS_LEFT_Y: left.y = event.axis_value
			JOY_AXIS_RIGHT_X: right.x = event.axis_value
			JOY_AXIS_RIGHT_Y: right.y = event.axis_value
			JOY_AXIS_TRIGGER_RIGHT: _trigger(RT,event.axis_value)
			JOY_AXIS_TRIGGER_LEFT: _trigger(LT,event.axis_value)
	else:
		_button(event.button_index,event.pressed)
	get_viewport().set_input_as_handled()

func _button(id: int, down: bool) -> void:
	if held.has(id) == down: return
	if down: held[id] = true
	else: held.erase(id)
	if id == JOY_BUTTON_BACK:
		_cancel()
		guide.visible = down
		guide.queue_redraw()
		return
	if guide.visible:
		if playing and down and id == JOY_BUTTON_X: Bindings.pickup(true)
		return
	if playing:
		_play_button(id,down)
		_sync()
		if down and not playing and id in [JOY_BUTTON_START,JOY_BUTTON_Y,JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_UP]:
			_move(Vector2.ZERO)
		return
	match id:
		JOY_BUTTON_A:
			_click(down)
		JOY_BUTTON_X:
			if down and not click:
				_mouse(MOUSE_BUTTON_RIGHT,true)
				_mouse(MOUSE_BUTTON_RIGHT,false)
		JOY_BUTTON_B, JOY_BUTTON_START:
			if down: _back()

func _key(code: int) -> void:
	for down in [true,false]:
		var e := InputEventKey.new()
		e.set_meta("pad_key", true)
		e.keycode = code
		e.pressed = down
		get_viewport().push_input(e,true)

func _stick(value: Vector2) -> Vector2:
	var amount := clampf((value.length()-DEAD)/(1.0-DEAD),0,1)
	return value.normalized() * amount

func _process(delta: float) -> void:
	if device < 0 or not focused or guide.visible: return
	_sync()
	_resolve_down(false)
	var motion := _stick(left)
	if playing:
		_move_player(motion)
		var aim := _stick(right)
		if not aim.is_zero_approx():
			var radians := aim * aim.length() * Vector2(3.65,2.65) * minf(.05,delta)
			if world.player.touch_mode: world.player.touch_look(radians)
			else: world.player._look_by(radians / .0025)
		return
	_scroll(_stick(right).y,delta)
	if motion.is_zero_approx(): return
	var speed := clampf(get_viewport().get_visible_rect().size.y * 1.3, 540, 1500)
	_move(motion * (.32 + .68 * motion.length()) * speed * minf(delta,.05))

func _move(delta: Vector2) -> void:
	var view := get_viewport().get_visible_rect()
	if not pointer.visible:
		pointer.position = view.get_center()
		pointer.show()
	var previous := pointer.position
	pointer.position = (previous + delta).clamp(Vector2.ZERO,view.size - Vector2.ONE)
	var transform := get_viewport().get_final_transform()
	var e := InputEventMouseMotion.new()
	e.device = MOUSE_DEVICE
	e.position = transform * pointer.position
	e.global_position = e.position
	e.relative = e.position - transform * previous
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if click else 0
	Input.parse_input_event(e)

func _mouse(index: MouseButton, down: bool, cancel := false) -> void:
	if not pointer.visible: _move(Vector2.ZERO)
	if index == MOUSE_BUTTON_LEFT:
		click = down
		pointer.queue_redraw()
	var e := InputEventMouseButton.new()
	e.device = MOUSE_DEVICE
	e.position = Vector2(-32,-32) if cancel else get_viewport().get_final_transform() * pointer.position
	e.global_position = e.position
	e.button_index = index
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if click else 0
	e.pressed = down
	e.canceled = cancel
	Input.parse_input_event(e)

func _draw_pointer() -> void:
	var arrow := PackedVector2Array([Vector2.ZERO,Vector2(0,24),Vector2(6,18),Vector2(11,28),Vector2(16,25),Vector2(11,16),Vector2(21,16),Vector2.ZERO])
	pointer.draw_polyline(arrow,Color("17121a"),5,true)
	pointer.draw_colored_polygon(arrow,Color("ffbc43") if click else Color("fff3cd"))
