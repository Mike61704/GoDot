extends SceneTree
## Run windowed with a fresh disposable APPDATA containing 'driver-panel'.

var menu: GameMenu
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> bool:
	if not ok:
		failures += 1
		push_error(message)
	return ok

func _settle() -> void:
	for i in 4:
		await process_frame

func _click(control: Control) -> void:
	var rect := control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)
	_check(control.is_visible_in_tree() and root.get_visible_rect().encloses(rect), str(control.name) + ' clipped')
	_mouse(root, rect.get_center())
	await _settle()

func _mouse(window: Window, point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	window.push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.pressed = down
		window.push_input(event, true)

func _run() -> void:
	if not 'driver-panel' in OS.get_user_data_dir() or FileAccess.file_exists('user://settings.cfg'):
		push_error('Requires fresh driver-panel user data')
		quit(1)
		return
	menu = preload('res://scenes/menu.tscn').instantiate()
	menu.freeze_backdrop = true
	root.add_child(menu)
	await _settle()
	await _click(menu.find_child('SettingsButton', true, false))
	var tab := menu.find_child('RenderingTab', true, false) as Button
	if not _check(tab != null, 'Missing Rendering tab'):
		quit(1)
		return
	await _click(tab)
	var active := RenderingServer.get_current_rendering_driver_name()
	var note := menu.find_child('DriverStatus', true, false) as Label
	var shafts: bool = SettingsStore.current()['graphics/shafts']
	_check(not note.text.contains('Restart needed'), 'Unexpected pending change')
	for entry in [['DriverChoice', 'graphics/driver', 'Auto', ['auto', 'vulkan', 'd3d12', 'gl_compatibility']],
			['StrengthChoice', 'graphics/shaft_strength', 'Strong', [1, 2, 3]],
			['ResolutionChoice', 'graphics/render_percent', 'Auto', [0, 60, 70, 85, 100]]]:
		var choice := menu.find_child(entry[0], true, false) as OptionButton
		_check(choice.text == entry[2], 'Incorrect default: ' + choice.name)
		_check(choice.item_count == entry[3].size(), 'Wrong choices: ' + choice.name)
		for index in range(-1, choice.item_count):
			await _click(choice)
			var popup := choice.get_popup()
			if not _check(popup.visible, 'Dropdown did not open: ' + choice.name):
				break
			var item := posmod(index, choice.item_count)
			# Route through the embedded window in screen pixels, not popup design units.
			var bounds := Rect2(popup.position, popup.size)
			_check(root.get_visible_rect().encloses(bounds), 'Clipped popup: ' + choice.name)
			_mouse(root, bounds.position + bounds.size * Vector2(0.5, (item + 0.5) / choice.item_count))
			await _settle()
			_check(SettingsStore.load_cfg().get(entry[1]) == entry[3][item], 'Not persisted: %s %d' % [choice.name, item])
			if entry[1] == 'graphics/driver':
				_check(note.text.contains('Restart needed') == (item != 0), note.text)
	_check(RenderingServer.get_current_rendering_driver_name() == active, 'Driver switched live')
	_check(note.text.contains('Active:') and note.text.contains('next normal launch'), note.text)
	_check(SettingsStore.current()['graphics/shafts'] == shafts, 'Strength changed lighting toggle')
	await _click(menu.find_child('SettingsBackButton', true, false))
	await _click(menu.find_child('SettingsButton', true, false))
	await _click(tab)
	for name in ['DriverChoice','StrengthChoice','ResolutionChoice']:
		var choice := menu.find_child(name, true, false) as OptionButton
		_check(choice.selected == choice.item_count - 1, name + ' lost selection')
	if DisplayServer.get_name() != 'headless':
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		_check(image.save_png('user://panel.png') == OK, 'Unable to save panel')
		print('PANEL ', image.get_size(), ' ', OS.get_user_data_dir())
	await create_timer(0.3).timeout
	if failures == 0:
		print('DRIVER_PANEL_OK ', active, ' ', note.text)
	quit(int(failures > 0))
