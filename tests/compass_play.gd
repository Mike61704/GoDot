extends SceneTree
## With -- --touch, check a look drag through the tape and actual Fold controls.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	root.size = Vector2i(1280,720)
	var world := WorldRoot.new()
	world.streaming = true
	world.show_hud = true
	world.world_seed = 1337
	world.save_root = "user://compass_" + str(Time.get_ticks_usec())
	world.load_radius = 0
	world.threaded_streaming = false
	root.add_child(world)
	world.process_mode = Node.PROCESS_MODE_DISABLED
	world.player_held_by_stream = false
	var hud = world.hud
	hud._update_loading()
	var strip = hud.get_node("Root2D/TopCompass")
	var mini = hud.get_node("MiniMap")
	var live = world._living
	var nav = live.wayfinder
	var h := WorldGen.column_height(world.rd,128,128) + 1
	var p := Vector3(119.5,h+.84,128.5)
	world.player.position = p
	world.player.view_yaw = 0
	world.player.rotation.y = 0
	world._day = 123
	world._time = .7375
	live.populate(p)
	var id: String = nav.add_pin(live, Vector2(p.x+30, p.z+40), "Southwatch iron mine")
	assert(nav.track(live,id))
	hud._update_top_hud()
	if strip.target.get("id") != id:
		push_error("GameHUD did not pick up Wayfinder pin")
		quit(1)
		return
	assert(strip.clock == "Day 123   17:42" and strip.target.distance == 50 and strip.target.edge == 1)
	live.state.steeds = {"test_mount":{"feet":[p.x-16, h, p.z-8]}}
	live.state.wolf_friend = {"source":"test_wolf", "feet":[p.x+12,h,p.z-14]}
	assert(live.conjure.join(live) and live.conjure.cast(live))
	var spirit = live.conjure.ally.node
	spirit.position = p + Vector3(-5,0,-12)
	hud._update_top_hud()
	for frame in 20: mini._process(.016)
	for kind in ["horse", "wolf", "spirit"]:
		assert(strip.marks.any(func(m): return m.kind == kind), "Missing compass " + kind)
		assert(mini.waypoints.values().any(func(m): return m.kind == kind), "Missing mini " + kind)
	assert(mini.visible and mini.waypoints[id].edge)
	var controls = world.get_node_or_null("TouchControls")
	# Creative and F3 may be toggled while tracking on compact desktops.
	if not controls:
		root.size = Vector2i(577,360)
		hud.set_creative_state(true,true)
		hud.set_debug(true)
		hud._update_top_hud()
		var top: Rect2 = strip.get_global_rect()
		assert(not top.intersects(hud._mode_label.get_global_rect()), "Creative toast covers compass")
		assert(not top.intersects(hud._label.get_global_rect()), "Debug covers compass")
		hud.set_debug(false)
		hud.set_creative_state(false,false)
	if DisplayServer.get_name() != "headless":
		for z in range(5,10):
			for x in range(6,11): world._mount_col(Vector2i.ZERO,x,z)
		world.player.reset_physics_interpolation()
		world._m9_tick(.016)
		world._apply_daylight()
		hud._refresh_hotbar()
		live.label.text = ""
		live.hud.last = [4,16,20,90,20,100,100,75,100,68,false,"Dark Knight",6,9,Vector2.ZERO,false,"",3]
		live.hud.queue_redraw()
		var sizes := [Vector2i(577,360),Vector2i(1280,720),Vector2i(1920,1080)]
		if controls: sizes = [Vector2i(1013,450),Vector2i(900,800),Vector2i(900,1150)]
		for dims in sizes:
			root.size = dims
			for frame in 5:
				hud._update_top_hud()
				mini._process(.016)
				await RenderingServer.frame_post_draw
			var frame_rect: Rect2 = strip.get_global_rect()
			assert(frame_rect.end.y < live.hud.combat_rect.position.y)
			assert(absf(frame_rect.position.x + strip.sight * strip.scale.x - root.get_visible_rect().size.x*.5) <= 1)
			if controls: assert(not frame_rect.intersects(controls.zones.pause))
			assert(not frame_rect.intersects(live.hud.get_global_rect()))
			var image := root.get_texture().get_image()
			assert(image.get_size() == dims)
			var path := OS.get_environment("COMPASS_VIEW").path_join("compass-%d-%d.png" % [dims.x,dims.y])
			if OS.has_environment("COMPASS_VIEW"):
				assert(image.save_png(path) == OK)
				print("COMPASS_VIEW ", path)
	if controls:
		var event := InputEventScreenTouch.new()
		event.position = strip.get_global_rect().get_center()
		event.pressed = true
		root.push_input(event,true)
		var drag := InputEventScreenDrag.new()
		drag.relative = Vector2(45,0)
		drag.position = event.position + drag.relative
		root.push_input(drag,true)
		event.pressed = false
		root.push_input(event,true)
		hud._update_top_hud()
		assert(strip.heading > 0 and strip.heading < 90, "Compass swallowed touch look")
		print("COMPASS_TOUCH_OK")
	var moving: String = live.wayfinder.markers(live).filter(func(m):return m.kind == "spirit")[0].id
	assert(nav.track(live,moving))
	spirit.position = p+Vector3(0,0,-6)
	hud._update_top_hud()
	mini._process(.016)
	assert(strip.target.distance == 6 and not mini.waypoints[moving].edge)
	live.conjure.dismiss()
	hud._update_top_hud()
	mini._process(.016)
	assert(strip.target.is_empty() and not mini.waypoints.has(moving))
	print("COMPASS_PLAY_OK")
	quit()
