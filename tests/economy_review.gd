extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func click(panel,x:int,y:int) -> void:
	var where:Vector2 = panel.card.position+Vector2(x,y)*panel.card.scale
	var motion := InputEventMouseMotion.new()
	motion.position = where
	root.push_input(motion,true)
	for pressed in [true,false]:
		var e := InputEventMouseButton.new()
		e.position = where
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		root.push_input(e,true)
	await process_frame
	await process_frame

func run() -> void:
	root.size = Vector2i(1280,800)
	var w := (load("res://scenes/world.tscn") as PackedScene).instantiate() as WorldRoot
	w.world_seed = 1337
	w.save_root = "user://live_check_"+str(Time.get_ticks_usec())
	w.load_radius = 0
	root.add_child(w)
	for frame in 180:
		await physics_frame
		if w._living.initialized and not w._living.actors.is_empty(): break
	assert(w._living.initialized)
	var live = w._living
	var site:Dictionary = live.sites[Vector2i.ZERO]
	w.player.global_position = Vector3(site.center)+Vector3(.5,1.85,.5)
	for frame in 50: await physics_frame
	assert(live.actors.has("(0, 0)/merchant"))
	var a = live.actors["(0, 0)/blacksmith"]
	w.player.global_position = a.node.position+Vector3(0,.85,1.1)
	w._inventory.add(Blocks.Id.GOLD_ORE,10)
	var event := InputEventKey.new()
	event.keycode = KEY_F
	event.pressed = true
	root.push_input(event,true)
	assert(paused)
	var panel = live.get_child(-1)
	await process_frame
	await process_frame
	await click(panel,315,104)
	assert(not panel.buy)
	await click(panel,154,215)
	assert(panel.selected==308)
	await click(panel,154,161)
	assert(panel.selected==28)
	await click(panel,852,360)
	assert(panel.quantity==2)
	panel.adjust(8)
	await process_frame
	await click(panel,650,495)
	assert(w._inventory.gold==250)
	panel.choose(255,true)
	for frame in 6: await RenderingServer.frame_post_draw
	var path := "res://artifacts/economy.png"
	assert(root.get_texture().get_image().save_png(path)==OK)
	await click(panel,660,495)
	assert(w._inventory.gold==0 and w._inventory.has(255))
	event.keycode = KEY_ESCAPE
	root.push_input(event,true)
	assert(not paused and w.player.captured())
	await create_timer(.65).timeout
	print("CAPTURE_OK ",path)
	quit()
