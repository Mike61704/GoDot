extends 'res://tests/writ_field.gd'
## Field Journal shortcuts must not invent an audience, even while standing at the board.

func views(panel: Control, tag: String):
	if DisplayServer.get_name() == 'headless' or not OS.has_environment('ROUTES_VIEW'): return
	for size in [Vector2i(577,360),Vector2i(1280,720),Vector2i(1920,1080)]:
		root.size = size
		for i in 5: await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var file := '%s_%dx%d.png' % [tag,image.get_width(),image.get_height()]
		assert(image.save_png(OS.get_environment('ROUTES_VIEW').path_join(file)) == OK)
		print('ROUTE_VIEW ',file)
		if panel.has_node('JournalButton'): check_button(panel)

func check_button(panel: Control):
	var link: Button = panel.get_node('JournalButton')
	assert(link.is_visible_in_tree() and link.text == 'Journal')
	var rect := link.get_global_transform_with_canvas() * Rect2(Vector2.ZERO,link.size)
	assert(root.get_visible_rect().encloses(rect))
	if w.player.touch_mode: assert(not w.get_node('TouchControls').zones.back.intersects(rect))
	for other in panel.get_children():
		if other == link or not other.visible: continue
		if other is BaseButton or other is Label or other is LineEdit:
			assert(not link.get_rect().intersects(other.get_rect()),'Journal overlaps '+str(other.name))

func stick(value: Vector2):
	for axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
		var event := InputEventJoypadMotion.new()
		event.axis = axis
		event.axis_value = value.x if axis == JOY_AXIS_LEFT_X else value.y
		Input.parse_input_event(event)
	Input.flush_buffered_events()

func aim_at(link: Button):
	var pointer: Node2D = root.get_node('GraphicsBoot/PadInput/Pointer')
	var target := link.get_global_transform_with_canvas() * (link.size * .5)
	for i in 180:
		var delta := target - pointer.position
		if delta.length() < 6: break
		stick(delta.normalized() * clampf(delta.length()/60,.4,1))
		await process_frame
	stick(Vector2.ZERO)
	assert(pointer.visible and pointer.position.distance_to(target) < 6)

func activate(link: Button, method: String):
	match method:
		'keyboard':
			await press(KEY_TAB)
			assert(link.has_focus())
			await press(KEY_ENTER)
		'pad':
			await aim_at(link)
			await pad(JOY_BUTTON_A)
		'touch':
			var center := link.get_global_transform_with_canvas() * (link.size * .5)
			for down in [true,false]:
				var event := InputEventScreenTouch.new()
				event.position = root.get_final_transform() * center
				event.pressed = down
				Input.parse_input_event(event)
				Input.flush_buffered_events()
				await process_frame
		'mouse': await click(link)

func run():
	root.size = Vector2i(1280,720)
	await boot()
	await open_job('beacons',true)
	var job := await open_job('kiln')
	w._inventory.add(B.LOG,3)
	var before: Array = w._inventory.snapshot_slots()
	var craft = w.hud._craft
	var atlas = w.hud.get_node('WorldMap')
	var touch: bool = w.player.touch_mode
	var methods := ['touch','pad'] if touch else ['mouse','keyboard','pad']
	Input.joy_connection_changed.emit(0,true)
	for action in ['craft','map']:
		for method in methods:
			match method:
				'touch': await zone(action)
				'pad': await pad(JOY_BUTTON_DPAD_LEFT if action == 'craft' else JOY_BUTTON_DPAD_UP)
				_: await press(Bindings.key(action))
			var panel: Control = craft._panel if action == 'craft' else atlas.card
			assert(panel.is_visible_in_tree() and not w.player.captured())
			var opened_at: float = live.clock
			if action == 'map':
				assert(paused and atlas.next_button.text == 'Find writ')
				for i in 34: await process_frame
			if method == methods.front(): await views(panel,action)
			assert(panel.has_node('JournalButton'),'JOURNAL_ROUTE_MISSING '+action)
			check_button(panel)
			if action == 'map' and method == methods.front():
				await activate(atlas.next_button,method)
				assert(atlas.chart.selected == 'writ/'+job.id)
			await activate(panel.get_node('JournalButton'),method)
			assert(not craft.is_open() and not atlas.visible and not w.hud.is_inventory_open())
			assert(paused and w.player.inventory_open and not w.player.captured())
			var sheet = live.get_node('CharacterSheet')
			assert(sheet.page == 'Journal' and sheet.journal.source.is_empty())
			assert(sheet.journal.selected == job.id and sheet.card.get_node('Track').has_focus())
			assert(not sheet.card.has_node('Deliver') and not sheet.card.has_node('Accept'))
			var clock: float = live.clock
			if action == 'map': assert(opened_at == clock and atlas.chart.tiles.is_empty())
			if action == 'craft' and method == methods.front(): await views(sheet.card,'journal')
			for i in 3: await process_frame
			assert(clock == live.clock and not w._lmb_held and not w._rmb_held)
			match method:
				'touch': await zone('back')
				'pad': await pad(JOY_BUTTON_B)
				_: await press(KEY_ESCAPE)
			assert(not paused and not w.player.inventory_open and w.player.captured())
			assert(not live.has_node('CharacterSheet') and w._inventory.snapshot_slots() == before)
			assert(live.wayfinder.tracked(live) == 'writ/'+job.id)
			print('JOURNAL_ROUTE ',action,' ',method,' ',job.id)
	Input.joy_connection_changed.emit(0,false)
	await stop_world()
	print('WRIT_ROUTES_OK touch=',touch)
	quit()
