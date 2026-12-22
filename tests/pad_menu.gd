extends SceneTree
## Inject standard Godot events through Input, never call the adapter directly.
const DEVICE := 5
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		push_error(why)

func axis(id: JoyAxis, value: float, device := DEVICE) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = device
	e.axis = id
	e.axis_value = value
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func button(id: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = DEVICE
	e.button_index = id
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func tap(id: JoyButton) -> void:
	button(id,true)
	button(id,false)

func settle(frames := 3) -> void:
	for i in frames: await process_frame

func aim(control: Control) -> void:
	var target := control.get_global_transform_with_canvas() * (control.size * .5)
	var cursor := root.get_node_or_null("GraphicsBoot/PadInput/Pointer") as Node2D
	if not cursor: return
	for i in 200:
		var offset := target - cursor.position
		if offset.length() < 5: break
		var move := offset.normalized() * clampf(offset.length() / 40, .43, 1)
		axis(JOY_AXIS_LEFT_X,move.x)
		axis(JOY_AXIS_LEFT_Y,move.y)
		await process_frame
	axis(JOY_AXIS_LEFT_X,0)
	axis(JOY_AXIS_LEFT_Y,0)
	await settle()
	check(cursor.visible and cursor.position.distance_to(target) < 6,"aim at " + control.name)

func capture(label: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	var path := "user://pad_%s_%dx%d.png" % [label,root.size.x,root.size.y]
	check(root.get_texture().get_image().save_png(path) == OK,"capture")
	print(ProjectSettings.globalize_path(path))

func run() -> void:
	if DisplayServer.get_name() == "headless": root.size = Vector2i(1280,720)
	var menu := load("res://scenes/menu.tscn").instantiate() as GameMenu
	root.add_child(menu)
	current_scene = menu
	await settle(6)
	Input.joy_connection_changed.emit(DEVICE,true)
	axis(JOY_AXIS_LEFT_X,.1)
	await settle()
	var cursor := root.get_node_or_null("GraphicsBoot/PadInput/Pointer") as Node2D
	check(not cursor or not cursor.visible,"idle gamepad must not steal pointer")
	axis(JOY_AXIS_LEFT_X,.8)
	await settle()
	axis(JOY_AXIS_LEFT_X,0)
	check(cursor and cursor.visible,"hotplug stick must reveal pointer")
	if cursor:
		var settings := menu.main_box.get_node("SettingsButton") as Button
		var presses := [0]
		settings.pressed.connect(func(): presses[0] += 1)
		await aim(settings)
		await capture("menu")
		button(JOY_BUTTON_A,true)
		await settle()
		check(Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT),"A must depress mouse")
		button(JOY_BUTTON_A,false)
		await settle()
		check(menu.card.visible and presses[0] == 1,"one A click must open settings exactly once")
		tap(JOY_BUTTON_B)
		await settle()
		check(not menu.card.visible,"B returns to title")
		button(JOY_BUTTON_BACK,true)
		await settle()
		var guide := root.get_node_or_null("GraphicsBoot/PadInput/Guide") as CanvasItem
		check(guide and guide.visible,"View shows layout reference")
		if guide:
			await capture("layout")
			tap(JOY_BUTTON_A)
			check(presses[0] == 1,"guide prevents stray clicks")
		button(JOY_BUTTON_BACK,false)
		await settle()
		check(guide and not guide.visible,"release hides reference")
		Input.joy_connection_changed.emit(DEVICE,false)
		check(not cursor.visible and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT),"disconnect cleanup")
	await settle(12)
	menu.queue_free()
	await settle()
	if not failures: print("PAD_MENU_OK")
	quit(int(failures > 0))
