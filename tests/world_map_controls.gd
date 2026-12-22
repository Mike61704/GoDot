extends "res://tests/pad_menu.gd"
## Inject touch through Input so Godot performs the same mouse emulation as on-device.
var world := WorldRoot.new()
var panel
var chart

func run() -> void:
	root.size = Vector2i(577,360)
	world.streaming = true
	world.show_hud = true
	world.world_seed = 1337
	world.save_root = "user://world_map_controls_" + str(Time.get_ticks_usec())
	world.load_radius = 0
	world.threaded_streaming = false
	root.add_child(world)
	current_scene = world
	world.player_held_by_stream = false
	world.player.set_physics_process(false)
	world.hud._update_loading()
	world.player.position = Vector3(117.5,WorldGen.column_height(world.rd,117,136)+2,136.5)
	world._living.populate(world.player.position)
	panel = world.hud.get_node("WorldMap")
	chart = panel.chart
	await settle(4)
	var live = world._living
	var nav = live.wayfinder
	var controls = world.get_node_or_null("TouchControls")
	if controls:
		touch(controls.zones.map.get_center())
		await settle()
		assert(panel.visible and paused and not panel.close_button.visible)
		touch(center(panel.world_button))
		assert(chart.zoom < 3)
		touch(center(panel.card.get_node("CenterButton")))
		assert(chart.zoom == 3)
		var start := center(chart) + Vector2(-64,48)
		var end := start + Vector2(62,0)
		touch(start,end)
		assert(chart.center.x < chart.player.x and not panel.pin_name.visible)
		touch(start)
		assert(panel.pin_name.visible)
		await settle(34)
		await views("draft")
		touch(center(panel.place_button))
		assert(not panel.pin_name.visible and panel.delete_button.visible)
		touch(center(panel.track_button))
		assert(nav.tracked(live).begins_with("pin/"))
		touch(controls.zones.back.get_center())
		await settle()
		assert(not paused and not panel.visible)
	root.size = Vector2i(1280,720)
	Input.joy_connection_changed.emit(DEVICE,true)
	await settle()
	tap(JOY_BUTTON_DPAD_UP)
	await settle(34)
	assert(panel.visible and paused and "LS" in panel.hint.text)
	await aim(panel.world_button)
	tap(JOY_BUTTON_A)
	await settle()
	assert(chart.zoom < 3)
	await aim(panel.card.get_node("CenterButton"))
	tap(JOY_BUTTON_A)
	await settle()
	assert(chart.zoom == 3)
	await aim(chart)
	axis(JOY_AXIS_RIGHT_Y,-.85)
	await settle()
	axis(JOY_AXIS_RIGHT_Y,0)
	assert(chart.zoom > 3)
	axis(JOY_AXIS_LEFT_X,-.72)
	await settle(13)
	axis(JOY_AXIS_LEFT_X,0)
	await settle()
	tap(JOY_BUTTON_A)
	await settle()
	assert(panel.pin_name.visible)
	await aim(panel.place_button)
	tap(JOY_BUTTON_A)
	await settle()
	assert(panel.delete_button.visible)
	var id: String = chart.selected
	await aim(panel.track_button)
	tap(JOY_BUTTON_A)
	await settle()
	assert(nav.tracked(live) == id)
	await views("pad")
	await aim(panel.delete_button)
	for i in 2:
		tap(JOY_BUTTON_A)
		await settle()
	assert(nav.tracked(live) == "" and not chart.markers.has(id))
	tap(JOY_BUTTON_B)
	await settle()
	assert(not panel.visible and not paused and world.player.captured())
	Input.joy_connection_changed.emit(DEVICE,false)
	if not failures: print("WORLD_MAP_CONTROLS_OK touch=",world.player.touch_mode)
	quit(int(failures > 0))

func center(c: Control) -> Vector2:
	return c.get_global_transform_with_canvas() * (c.size*.5)

func touch(point: Vector2, end := Vector2.INF) -> void:
	var transform := root.get_final_transform()
	for down in [true,false]:
		if not down and end.is_finite():
			var drag := InputEventScreenDrag.new()
			drag.position = transform * end
			drag.relative = drag.position - transform * point
			Input.parse_input_event(drag)
			Input.flush_buffered_events()
			point = end
		var e := InputEventScreenTouch.new()
		e.position = transform * point
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()

func views(tag: String) -> void:
	if DisplayServer.get_name() == "headless" or not OS.has_environment("MAP_VIEW"): return
	for dim in [Vector2i(577,360),Vector2i(1280,720),Vector2i(1920,1080)]:
		root.size = dim
		for i in 3: await RenderingServer.frame_post_draw
		var path := OS.get_environment("MAP_VIEW").path_join("%s-%d.png" % [tag,dim.x])
		assert(root.get_texture().get_image().save_png(path) == OK)
