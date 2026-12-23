extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	root.size = Vector2i(1280,720)
	var world := WorldRoot.new()
	world.streaming = true
	world.show_hud = true
	world.world_seed = 1337
	world.save_root = "user://mini_map_test_" + str(Time.get_ticks_usec())
	world.load_radius = 0
	world.threaded_streaming = false
	root.add_child(world)
	world.process_mode = Node.PROCESS_MODE_DISABLED
	world.player_held_by_stream = false
	world.hud._update_loading()
	var h := WorldGen.column_height(world.rd,128,128) + 1
	world.player.position = Vector3(128.5,h+0.9,128.5)
	world._living.populate(world.player.position)
	var chart = world.hud.get_node_or_null("MiniMap")

	if not chart:
		push_error("No minimap attached to gameplay HUD")
		quit(1)
		return
	chart._process(1.0/60)
	assert(chart._row == 4 and not chart.visible, "Do not scan or display a full tile on boot")
	for frame in 23: chart._process(1.0/60)
	assert(chart.visible and chart.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	assert(chart.position.x < 24 and chart.position.y > root.size.y/2)
	assert(chart.get("terrain") != null, "Missing sampled surface")
	var pixels: Image = chart.terrain
	var road := pixels.get_pixel(32,32)
	var roof := pixels.get_pixel(26,25)
	var meadow := pixels.get_pixel(28,34)
	assert(road != roof and road != meadow and roof != meadow)
	assert(pixels.get_pixel(54,27).b > pixels.get_pixel(54,27).r)
	world.player.view_yaw = -PI/2
	chart._process(.016)
	assert(chart.heading.is_equal_approx(Vector2.RIGHT), "Heading must agree with east on compass")
	var merchant = world._living.actors["(0, 0)/merchant"]
	var count: int = chart.markers.size()
	assert(count >= 6)
	merchant.node.position.x += 60
	chart._process(.016)
	assert(chart.markers.size() == count - 1)
	merchant.node.position.x -= 60
	world._living.add_actor("visitor","citizen","merchant",world.player.position + Vector3.RIGHT*10)
	chart._process(.016)
	assert(chart.markers["visitor"][1] == "town", "Citizens must not look hostile")
	world._living.remove_actor("visitor")
	if OS.get_cmdline_user_args().has("--review"):
		assert(not OS.get_environment("MINI_MAP_REVIEW_DIR").is_empty())
		await review(world,chart)
	world._living.label.text = "A long settlement interaction prompt ".repeat(5)
	chart._process(.016)
	assert(chart.get_rect().end.y < root.size.y-114, "Map obscures long prompts")
	world.hud._toggle_inv()
	chart._process(0.016)
	assert(not chart.visible)
	world.hud._close_inv()
	chart._process(.016)
	assert(chart.visible)
	world.player.release_capture()
	var paused_row: int = chart._row
	chart._process(.016)
	assert(not chart.visible and chart._row == paused_row)
	world.player.resume_capture()
	WorldGen.set_block(world.rd,128,h,128,Blocks.Id.BRICK)
	world.player.position.x = 128.5
	for frame in 32: chart._process(.016)
	assert(pixels.get_pixel(32,32) != road, "Player edits should change the map")
	world.player.position = Vector3(-.5,h,130)
	for frame in 32: chart._process(.016)
	assert(chart.visible and chart.origin.x == -33)
	assert(pixels.get_pixel(32,32) == Color("171720") and pixels.get_pixel(33,32) != Color("171720"))
	print("MINI_MAP_OK")
	quit()

func review(world,chart) -> void:
	for z in range(6,10):
		for x in range(6,11): world._mount_col(Vector2i.ZERO,x,z)
	world.player.position.x -= 9
	world.player.rotation.y = world.player.view_yaw
	world._living.add_actor("scout","enemy","goblin",world.player.position+Vector3(-7,0,11))
	world._m9_tick(.016)
	for frame in 32: chart._process(.016)
	world.hud._refresh_hotbar()
	world.hud._update_top_hud()
	world._living.label.text = "    12 gold    Trade with merchant"
	world._living.hud.refresh(world._living)
	for dims in [Vector2i(1280,720),Vector2i(577,360),Vector2i(1920,1080)]:
		root.size = dims
		for frame in 6:
			chart._process(.016)
			await RenderingServer.frame_post_draw
		var path := OS.get_environment("MINI_MAP_REVIEW_DIR").path_join("minimap-%d.png" % dims.x)
		assert(root.get_texture().get_image().save_png(path) == OK)
		print("MINI_MAP_VIEW ",path)
