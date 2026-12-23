extends SceneTree

const Market = preload("res://scripts/trade_panel.gd")
const IRON_CHESTPLATE := 255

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
	var w := (load("res://scenes/world.tscn") as PackedScene).instantiate() as WorldRoot
	w.world_seed = 1337
	w.save_root = "user://live_check_"+str(Time.get_ticks_usec())
	w.load_radius = 0
	root.add_child(w)
	current_scene = w
	w._time = .5 # Noon, during the 08:00–16:00 shift.
	for frame in 180:
		await physics_frame
		if w._living.initialized and not w._living.actors.is_empty(): break
	assert(w._living.initialized)
	var live = w._living
	var site:Dictionary = live.sites[Vector2i.ZERO]
	w.player.global_position = Vector3(site.center)+Vector3(.5,1.85,.5)
	for frame in 50: await physics_frame
	assert(live.actors.has("(0, 0)/merchant"))
	var smith:Dictionary = live.actors["(0, 0)/blacksmith"]
	# The smith spawns in the square. Run his normal commute within the frame budget.
	for tick in 600:
		live.resident(smith,.05)
		if smith.has("shop_action"): break
	assert(live.ShopShift.available(live,smith))
	var station:Vector3 = live.ShopShift.station(live,smith)
	# Walk in from the open front of the forge, clear of the anvil.
	w.player.global_position = Vector3(smith.node.position.x,station.y+.85,station.z+4.5)
	w.player.velocity = Vector3.ZERO
	w.player.view_yaw = 0
	w.player.view_pitch = -.2
	Input.action_press("move_forward")
	for frame in 60:
		await physics_frame
		if w.player.global_position.z < station.z+1.6: break
	Input.action_release("move_forward")
	for frame in 8: await physics_frame
	assert(w.player.is_on_floor() and w.player.captured())
	assert(live.label.visible and "Trade with Blacksmith" in live.label.text,live.label.text)
	w._inventory.add(Blocks.Id.GOLD_ORE,10)
	# Sell lists only owned goods. Keep a second eligible row to test selection.
	w._inventory.add(308,1)
	assert(w._inventory.count_of(Blocks.Id.GOLD_ORE)==10 and w._inventory.gold==0)
	var event := InputEventKey.new()
	event.keycode = KEY_F
	event.pressed = true
	root.push_input(event,true)
	assert(paused)
	var panel = live.get_child(-1)
	assert(panel is Market and panel.key==smith.key)
	assert(w.player.inventory_open and not w.player.captured())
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
	for i in 8: await click(panel,852,360)
	assert(panel.quantity==10)
	await click(panel,650,495)
	assert(w._inventory.gold==250 and not w._inventory.has(Blocks.Id.GOLD_ORE))
	assert(w._inventory.count_of(308)==1 and panel.selected!=Blocks.Id.GOLD_ORE)
	assert(panel.feedback=="Sale complete" and panel.wear.trust==1)
	await click(panel,120,104)
	assert(panel.buy)
	# Scroll the chestplate into view and select it through the real list.
	var rows:ItemList = panel.card.find_children("*","ItemList",false,false)[0]
	for i in rows.item_count:
		if rows.get_item_metadata(i)!=IRON_CHESTPLATE: continue
		var rect := rows.get_item_rect(i)
		var scroll := rows.get_v_scroll_bar()
		scroll.value = rect.position.y
		await process_frame
		var center := rows.position+rect.get_center()-Vector2(0,scroll.value)
		await click(panel,int(center.x),int(center.y))
		break
	assert(panel.selected==IRON_CHESTPLATE and panel.quantity==1 and not w._inventory.has(IRON_CHESTPLATE))
	for frame in 6: await RenderingServer.frame_post_draw
	var path := "res://artifacts/economy.png"
	assert(root.get_texture().get_image().save_png(path)==OK)
	await click(panel,660,495)
	assert(w._inventory.gold==0 and w._inventory.count_of(IRON_CHESTPLATE)==1)
	assert(panel.feedback=="Purchase complete" and panel.wear.trust==2)
	event.keycode = KEY_ESCAPE
	root.push_input(event,true)
	assert(not paused and w.player.captured() and not w.player.inventory_open)
	await create_timer(.65).timeout
	print("CAPTURE_OK ",path)
	quit()
