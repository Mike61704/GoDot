extends "res://tests/pad_menu.gd"
## End-to-end pad map navigation. Repeat on the mobile renderer with -- --touch.

func select(control:Control) -> void:
	check(control.is_visible_in_tree(),"visible " + control.name)
	if failures: return
	await aim(control)
	tap(JOY_BUTTON_A)
	await settle()

func run() -> void:
	if DisplayServer.get_name() == "headless": root.size = Vector2i(1280,720)
	var world := WorldRoot.new()
	world.show_hud = true
	world.streaming = true
	world.load_radius = 0
	world.world_seed = 1337
	world.save_root = "user://pad_wayfinder_%d" % Time.get_ticks_usec()
	world.mesh_radius_blocks = 48
	root.add_child(world)
	current_scene = world
	while world.player_held_by_stream or not world._inv_loaded: await physics_frame
	await settle(40)
	Input.joy_connection_changed.emit(DEVICE,true)
	var panel = world.hud.get_node("WorldMap")
	var live = world._living
	tap(JOY_BUTTON_DPAD_UP)
	await settle(8)
	check(paused and panel.visible,"D-pad Up opens the atlas")
	# A transparent aiming target for the stick; it cannot receive any input.
	var point := Control.new()
	point.mouse_filter = Control.MOUSE_FILTER_IGNORE
	point.position = panel.chart.size*.5 + Vector2(-120,96)
	panel.chart.add_child(point)
	await select(point)
	await select(panel.card.get_node("PlacePin"))
	await select(panel.card.get_node("TrackButton"))
	var id:String = live.wayfinder.tracked(live)
	check(id.begins_with('pin/'),"unnamed controller pin can be tracked")
	await select(panel.card.get_node("WorldButton"))
	check(panel.chart.zoom < 3,"World fits explored lands")
	tap(JOY_BUTTON_B)
	await settle()
	check(not paused and not panel.visible,"B closes the map")
	var saved = JSON.parse_string(FileAccess.get_file_as_string(live.path))
	check(saved.get('wayfinder',{}).get('track','')==id and id!='',"pin persisted on disk")
	tap(JOY_BUTTON_DPAD_UP)
	await settle()
	check(panel.visible and panel.chart.tracked==id and panel.chart.zoom==3.0,"reopen local with target")
	tap(JOY_BUTTON_B)
	Input.joy_connection_changed.emit(DEVICE,false)
	await create_timer(1.0).timeout
	world.queue_free()
	await settle()
	if not failures: print("WAYFINDER_PAD_OK touch=",SettingsStore.touch_enabled())
	quit(int(failures > 0))
