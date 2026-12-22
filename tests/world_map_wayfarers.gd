extends "res://tests/world_map_test.gd"
## Real paused map, isolated APPDATA. Also run --rendering-method mobile -- --touch.
var world := WorldRoot.new()
var panel
var chart

func run() -> void:
	root.size = Vector2i(1280,720)
	world.streaming = true
	world.show_hud = true
	world.world_seed = 1337
	world.save_root = "user://wayfarers_" + str(Time.get_ticks_usec())
	world.load_radius = 0
	world.threaded_streaming = false
	root.add_child(world)
	current_scene = world
	world.player_held_by_stream = false
	world.hud._update_loading()
	world.player.position = Vector3(117.5,WorldGen.column_height(world.rd,117,136)+2,136.5)
	world._living.populate(world.player.position)
	panel = world.hud.get_node("WorldMap")
	chart = panel.chart
	key(KEY_M)
	assert(paused and panel.visible and chart.zoom == 3.0 and chart.center == chart.player)
	if not panel.card.has_node("WorldButton"):
		push_error("Cannot fit the explored world from the local map")
		quit(1)
		return
	click("WorldButton")
	assert(chart.zoom < 3.0)
	var area := Rect2(Vector2.ZERO,chart.size).grow(-12)
	for p in [Vector2.ZERO, Vector2(256,256)]:
		assert(area.has_point(chart.size*.5 + (p-chart.center)*chart.zoom))
	click("CenterButton")
	assert(chart.zoom == 3.0 and chart.center == chart.player)
	var point := screen(chart) + Vector2(-120,96)
	mouse(point,MOUSE_BUTTON_LEFT)
	if not panel.card.has_node("PinName") or not panel.card.get_node("PinName").is_visible_in_tree():
		push_error("A tap on empty terrain must offer a pin")
		quit(1)
		return
	click("PinName")
	var field: LineEdit = panel.card.get_node("PinName")
	assert(field.has_focus())
	for code in [KEY_M,KEY_E]:
		var e := InputEventKey.new()
		e.keycode = code
		e.unicode = code
		e.pressed = true
		root.push_input(e,true)
	assert(panel.visible and field.text == "ME", "map key must type while naming")
	key(KEY_ESCAPE)
	assert(panel.visible and not field.visible, "cancel draft before closing map")
	var live = world._living
	var nav = live.wayfinder
	assert(nav.markers(live).all(func(m): return m.kind != "pin"))
	mouse(point,MOUSE_BUTTON_LEFT)
	field.text = "Larch camp"
	if not panel.card.has_node("PlacePin"):
		push_error("Missing pin commit action")
		quit(1)
		return
	click("PlacePin")
	var pins: Array = nav.markers(live).filter(func(m): return m.kind == "pin")
	assert(pins.size() == 1 and pins[0].label == "Larch camp")
	var local: Vector2 = chart.get_global_transform_with_canvas().affine_inverse() * point
	assert(pins[0].pos.distance_to(chart.player+(local-chart.size*.5)/3.0) < .1)
	click("TrackButton")
	assert(nav.tracked(live) == pins[0].id)
	key(KEY_M)
	var remote := Vector2(-4956,2230)
	var far: String = nav.add_pin(live,remote,"North crossing")
	live.state.steeds = {"stable/test":{"feet":[39,98,143]}}
	live.clock += 1
	nav.tick(live,world.player.position)
	key(KEY_M)
	assert(chart.zoom == 3.0 and chart.center == chart.player)
	click("WorldButton")
	assert(chart.zoom < .25 and area.has_point(chart.size*.5 + (remote-chart.center)*chart.zoom))
	mouse(on_map(remote),MOUSE_BUTTON_LEFT)
	click("TrackButton")
	assert(nav.tracked(live) == far)
	await capture("remote")
	click("DeletePin")
	assert(nav.tracked(live) == far, "deletion needs confirmation")
	click("DeletePin")
	assert(nav.tracked(live) == "" and nav.markers(live).all(func(m): return m.id != far))
	click("CenterButton")
	for kind in ["horse","town"]:
		var marker: Dictionary = nav.markers(live).filter(func(m): return m.kind == kind)[0]
		mouse(on_map(marker.pos),MOUSE_BUTTON_LEFT)
		assert(not panel.card.get_node("DeletePin").visible)
		click("TrackButton")
		assert(nav.tracked(live) == marker.id)
		click("TrackButton")
		assert(nav.tracked(live) == "")
	key(KEY_ESCAPE)
	key(KEY_M)
	for i in 34: await process_frame
	if not chart.has_method("layout_marks"):
		push_error("Duplicate local + discovered landmark tags cover the player")
		quit(1)
		return
	var layout: Array = chart.layout_marks()
	assert(layout.filter(func(m): return m.kind == "town").size() == 1)
	for m in layout:
		assert(m.at.distance_to(chart.size*.5) >= 33)
		if m.id: assert(chart.pick(m.pos) == m.id)
	await capture("local")
	key(KEY_ESCAPE)
	# Discover a seeded vault, then evict both terrain and plan before opening the atlas.
	var cell := Vector2i(-3,2)
	world._register_region(cell,WorldGen.generate_region(world.world_seed,cell.x,cell.y),"given")
	live.vaults.scan(live,world.player.position)
	var plan: Dictionary = live.vaults.plans[cell]
	assert(not plan.is_empty(), "Expected a vault in the remote region")
	var vault_id := "vault/"+str(cell)
	live.clock += 1
	nav.tick(live,Vector3(cell.x*256+.5,0,cell.y*256+.5)+Vector3(plan.entry))
	live.state["dead/"+vault_id+"/warden"] = world._day
	world._unload_far()
	live.vaults.scan(live,world.player.position)
	assert(not world.regions.has(cell) and not live.vaults.plans.has(cell))
	live.clock += 1
	nav.tick(live,Vector3(live.vaults.plans[Vector2i.ZERO].entry)+Vector3(.5,0,.5))
	var before := world.regions.keys()
	key(KEY_M)
	click("WorldButton")
	if not chart.get("pages") or not chart.pages.has(cell):
		push_error("World view missing explored terrain after eviction")
		quit(1)
		return
	assert(area.has_point(chart.size*.5 + (Vector2(cell)*256-chart.center)*chart.zoom))
	assert(world.regions.keys() == before and not chart._pending.has(cell))
	for i in 34: await process_frame
	assert(not chart.vaults.has(cell) and live.state.has("dead/"+vault_id+"/warden"))
	var seen := {}
	var remote_vault := {}
	for m in chart.layout_marks():
		if m.id == vault_id:
			assert(remote_vault.is_empty())
			remote_vault = m
		elif m.kind in ["town","vault"]:
			assert(m.id == m.kind+"/"+str(Vector2i.ZERO) and not seen.has(m.kind))
			assert(not m.cleared)
			seen[m.kind] = true
	assert(seen.size() == 2, "discoveries replace previews")
	assert(not remote_vault.is_empty(), "Eviction lost the discovered vault")
	if not remote_vault.cleared or "Cleared" not in remote_vault.label:
		push_error("Evicted vault lost its checkmark or Cleared label")
		quit(1)
		return
	await capture("atlas")
	click("CenterButton")
	for i in 40: key(KEY_MINUS)
	assert(chart.center == chart.extent.get_center())
	key(KEY_PLUS)
	assert(chart.zoom > chart._fit_zoom())
	# A refused commit must leave the typed name intact, never remove an old pin.
	key(KEY_M)
	for i in 31: assert(nav.add_pin(live,Vector2(900+i,900)) != "")
	key(KEY_M)
	mouse(on_map(chart.player+Vector2(75,32)),MOUSE_BUTTON_LEFT)
	field.text = "Refused"
	click("PlacePin")
	assert(field.visible and field.text == "Refused" and "32" in panel.status.text)
	assert(nav.markers(live).filter(func(m): return m.kind == "pin").size() == 32)
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	assert(not paused and not panel.visible)
	# Dry regions no longer force four roads or a bridge. Trace every surveyed
	# branch, including the actual river crossing south of the castle.
	var south := WorldGen.generate_region(world.world_seed,0,1)
	world._register_region(Vector2i.DOWN,south,"given")
	key(KEY_M)
	for i in 34: await process_frame
	var expected := 0
	for rd in [world.rd,south]:
		for route in rd.king_roads:
			var line := PackedVector2Array()
			for p: Vector3 in route: line.append(Vector2(p.x,p.z))
			assert(chart.roads.has(line),"missing surveyed carriageway")
			expected += 1
	assert(expected >= 2 and chart.roads.size() == expected)
	assert(chart.bridges.any(func(deck): return deck.has(Vector2(128.5,364.5))),"missing south bridge")
	key(KEY_ESCAPE)
	print("WORLD_MAP_WAYFARERS_OK")
	quit()

func screen(control: Control) -> Vector2:
	return control.get_global_transform_with_canvas() * (control.size*.5)

func click(tag: String) -> void:
	mouse(screen(panel.card.get_node(tag)),MOUSE_BUTTON_LEFT)

func on_map(pos: Vector2) -> Vector2:
	return chart.get_global_transform_with_canvas() * (chart.size*.5 + (pos-chart.center)*chart.zoom)

func capture(tag: String) -> void:
	if DisplayServer.get_name() == "headless" or not OS.has_environment("MAP_VIEW"): return
	for dim in [Vector2i(577,360),Vector2i(1280,720),Vector2i(1920,1080)]:
		root.size = dim
		for i in 3: await RenderingServer.frame_post_draw
		var path := OS.get_environment("MAP_VIEW").path_join("%s-%d.png" % [tag,dim.x])
		assert(root.get_texture().get_image().save_png(path) == OK)
