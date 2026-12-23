extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	root.size = Vector2i(1280,720)
	var world := WorldRoot.new()
	world.streaming = true
	world.show_hud = true
	world.world_seed = 1337
	world.save_root = "user://world_map_test_" + str(Time.get_ticks_usec())
	world.load_radius = 0
	world.threaded_streaming = false
	root.add_child(world)
	world.player_held_by_stream = false
	world.hud._update_loading()
	world.player.position = Vector3(117.5,WorldGen.column_height(world.rd,117,136)+2,136.5)
	world._living.populate(world.player.position)
	key(KEY_M)
	var panel = world.hud.get_node_or_null("WorldMap")
	if not panel or not panel.visible or not paused:
		push_error("M did not open the world map and pause play")
		quit(1)
		return
	assert(world.player.inventory_open and not world.player.captured())
	assert(panel.get_node_or_null("Card/Chart"), "Missing map surface")
	var chart = panel.get_node("Card/Chart")
	var start: Vector3 = world.player.position
	var regions := world.regions.keys()
	assert(chart.tiles.is_empty())
	for frame in 34: await process_frame
	assert(chart.tiles.has(Vector2i.ZERO) and chart.sites.has(Vector2i.ZERO))
	assert(world.regions.keys() == regions and world.player.position == start)
	var home: Vector2 = chart.center
	key(KEY_RIGHT)
	assert(chart.center.x > home.x)
	key(KEY_HOME)
	assert(chart.center == home)
	var initial: float = chart.zoom
	var mid: Vector2 = chart.get_global_transform_with_canvas() * (chart.size * .5)
	mouse(mid,MOUSE_BUTTON_WHEEL_UP)
	assert(chart.zoom > initial)
	mouse(mid,MOUSE_BUTTON_LEFT,true)
	var move := InputEventMouseMotion.new()
	move.position = mid + Vector2(60,0)
	move.relative = Vector2(60,0)
	move.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(move,true)
	mouse(move.position,MOUSE_BUTTON_LEFT,false)
	assert(chart.center.x < home.x and not world._lmb_held)
	var button = panel.get_node("Card/CenterButton")
	mouse(button.get_global_transform_with_canvas() * (button.size * .5),MOUSE_BUTTON_LEFT)
	assert(chart.center.is_equal_approx(home))
	if DisplayServer.get_name() != "headless" and OS.has_environment("MAP_VIEW"):
		for width in [577,1280,1920]:
			root.size = Vector2i(width,360 if width == 577 else int(width*.5625))
			for frame in 4: await RenderingServer.frame_post_draw
			var path := OS.get_environment("MAP_VIEW").path_join("map-%s.png" % width)
			assert(root.get_texture().get_image().save_png(path) == OK)
			print("WORLD_MAP_VIEW ",path)
	key(KEY_ESCAPE)
	assert(not paused and not panel.visible and world.player.captured())
	key(KEY_E)
	key(KEY_M)
	assert(world.hud.is_inventory_open() and not panel.visible)
	key(KEY_ESCAPE)
	world._rmb_held = true
	key(KEY_M)
	assert(panel.visible)
	assert(not world._rmb_held, 'opening map clears placement input')
	key(KEY_M)
	assert(not panel.visible and not world.player.inventory_open)
	key(KEY_C)
	key(KEY_M)
	assert(world.player.inventory_open and not panel.visible)
	key(KEY_ESCAPE)
	key(KEY_K)
	key(KEY_M)
	assert(paused and not panel.visible and world._living.has_node("CharacterSheet"))
	key(KEY_ESCAPE)
	SettingsStore.current()["keys/map"] = KEY_J
	key(KEY_M)
	assert(not panel.visible)
	key(KEY_J)
	assert(panel.visible and "J" in panel.get_node("Card/CloseButton").text)
	key(KEY_J)
	assert(not paused and world.player.captured())
	print("WORLD_MAP_OK")
	quit()

func key(code: Key) -> void:
	for down in [true,false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = down
		root.push_input(e)
func mouse(at: Vector2, index: MouseButton, pressed = null) -> void:
	for down in ([true,false] if pressed == null else [pressed]):
		var e := InputEventMouseButton.new()
		e.position = at
		e.button_index = index
		e.pressed = down
		# Callers pass viewport coordinates, not native window pixels.
		root.push_input(e,true)
