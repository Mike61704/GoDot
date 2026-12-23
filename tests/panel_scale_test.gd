extends SceneTree
## Optional PANEL_VIEW is an absolute filename prefix for rendered comparisons.
var failed := false
var reference := {}

func _initialize() -> void:
	run.call_deferred()

func inspect_card(tag: String, card: Control) -> void:
	for dim in [Vector2i(1280,720), Vector2i(1920,1080), Vector2i(577,360)]:
		root.size = dim
		for frame in 4: await process_frame
		var view := root.get_visible_rect()
		var rect := card.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, card.size)
		if tag == "inventory": reference[dim] = rect.size
		var target: Vector2 = reference[dim]
		print(tag, " ", dim, " ", rect)
		var coverage := rect.size / view.size
		var too_small := rect.size.x < target.x - 1 or rect.size.y < target.y - 1
		if tag != "inventory" and maxf(coverage.x, coverage.y) < 0.95:
			too_small = true
		if view.size != Vector2(dim) or not view.grow(-5).encloses(rect) \
				or rect.get_center().distance_to(view.get_center()) > 1.0 or too_small:
			printerr("PANEL_FIT_FAIL ", tag, " ", dim)
			failed = true
		var prefix := OS.get_environment("PANEL_VIEW")
		if not prefix.is_empty():
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png(prefix + "_%s_%d.png" % [tag,dim.x]) == OK)

func key(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event,true)

func run() -> void:
	WorldConfig.save_root = "user://panel_scale_" + str(Time.get_ticks_usec())
	var world := WorldRoot.new()
	world.streaming = true
	world.show_hud = true
	world.world_seed = 1337
	world.save_root = WorldConfig.save_root
	world.load_radius = 0
	world.threaded_streaming = false
	root.add_child(world)
	world.player_held_by_stream = false
	world.hud._update_loading()
	world._inventory.set_creative(false)
	var live = world._living
	var hud = world.hud
	await process_frame
	key(Bindings.key("inventory"))
	assert(hud.is_inventory_open())
	await inspect_card("inventory", hud._panel)
	key(Bindings.key("craft"))
	assert(hud._craft.is_open())
	await inspect_card("craft", hud._craft._panel)
	key(KEY_ESCAPE)
	for id in [505,637]:
		var cam = world.player.get_node("Camera3D")
		var pos = cam.global_position - cam.global_basis.z * 2
		live.decor.records["test"] = [id,pos.x,pos.y-.5,pos.z,0]
		live.decor.mount("test")
		assert(live.decor.target(cam) == "test")
		hud.open_furnace(live,"test")
		assert(hud._furnace and hud._furnace.card)
		await inspect_card("furnace" if id == 505 else "bloomery", hud._furnace.card)
		key(KEY_ESCAPE)
		live.decor.pieces["test"].queue_free()
		live.decor.pieces.erase("test")
		live.decor.records.erase("test")
		await process_frame
	await process_frame
	var sheet = preload("res://scripts/character_sheet.gd").new()
	live.add_child(sheet)
	sheet.open(live)
	await inspect_card("character", sheet.card)
	sheet.close()
	await process_frame
	var shop = preload("res://scripts/trade_panel.gd").new()
	live.add_child(shop)
	shop.show_shop(live,{"kind":"merchant","key":"test"})
	await inspect_card("trade", shop.card)
	shop.close()
	await process_frame
	key(KEY_M)
	var atlas = hud.get_node("WorldMap")
	assert(atlas.visible)
	for frame in 40: await process_frame
	await inspect_card("map", atlas.card)
	atlas.close()
	world.queue_free()
	await process_frame
	var menu := GameMenu.new()
	root.add_child(menu)
	menu.show_settings()
	await inspect_card("settings", menu.card)
	menu.controls_tab.pressed.emit()
	assert(menu.key_page.is_visible_in_tree())
	await inspect_card("keys", menu.card)
	menu.audio_tab.pressed.emit()
	assert(menu.audio_page.is_visible_in_tree())
	await inspect_card("audio", menu.card)
	menu.show_single()
	await inspect_card("worlds", menu.card)
	menu.show_main()
	assert(root.get_visible_rect().grow(1).encloses(menu.stage.get_global_rect()))
	if not failed: print("PANEL_SCALE_OK")
	quit(1 if failed else 0)