extends SceneTree

const Store = preload("res://scripts/chest_store.gd")

class Storage:
	var world := {"_inventory": PlayerInventory.new()}
	var decor := {"records": {"a": [507,1,2,3,0]}}
	var field: Node
	var saves := 0
	func save(): saves += 1
	func say(_text): pass

func _initialize():
	run.call_deferred()

func key(code: Key):
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event,true)

func capture(stage: String):
	var path := OS.get_environment("CHEST_VIEW")
	if path.is_empty(): return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(path+"_"+stage+".png") == OK)

func mouse(point: Vector2, down: bool, shift := false):
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion,true)
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.shift_pressed = shift
	root.push_input(event,true)

func center(control: Control) -> Vector2:
	return control.get_global_transform_with_canvas() * (control.size/2)

func quick(control: Control):
	mouse(center(control),true,true)
	mouse(center(control),false,true)

func run():
	var live := Storage.new()
	var inv: PlayerInventory = live.world._inventory
	root.add_child(inv)
	inv.ensure_ready()
	var player = preload("res://scripts/player.gd").new()
	var camera := Camera3D.new()
	camera.name = "Camera3D"
	player.add_child(camera)
	root.add_child(player)
	player.set_physics_process(false)
	player.resume_capture()
	var hud = GameHUD.new()
	root.add_child(hud)
	hud.player = player
	hud.attach_inventory(inv)
	live.world.hud = hud
	await process_frame
	assert(hud.has_method("open_chest"), "Chest has no HUD interaction")
	inv.add(Blocks.Id.LOG,23)
	inv.add(Blocks.Id.STONE,64)
	inv.add(Blocks.Id.PLANKS,12)
	inv.storage["a"] = [{"id":Blocks.Id.DIRT,"count":18,"slot":2}]
	preload("res://scripts/homestead.gd").hint(live,"a",true)
	await process_frame
	assert(player.inventory_open and not player.captured() and not hud._hot_root.visible)
	key(Bindings.key("craft"))
	key(Bindings.key("inventory"))
	assert(not hud.is_inventory_open() and not hud._craft.is_open())
	var panel = hud._station
	assert(panel.card.has_node("Chest23"), "All 24 chest slots must be visible")
	var chest := panel.card.get_node("Chest23") as Control
	var hot := panel.card.get_node("Bag0") as Control
	var bag := panel.card.get_node("Bag35") as Control
	assert(center(chest).x < center(hot).x and center(bag).y < center(hot).y)
	assert(panel.card.size.y > chest.position.y + chest.size.y, str([panel.card.size,chest.get_rect()]))
	assert(not chest.get_rect().intersects(hot.get_rect()))
	assert(panel.card.has_node("SetHome"), "Oak chest needs Set home")
	assert(panel.usage.text == "1 / 24")
	var before := inv.snapshot_slots()
	mouse(center(hot),true)
	mouse(Vector2.ZERO,false)
	mouse(center(hot),true)
	assert(not panel.hover.text.is_empty(), "Press must identify the selected item")
	root.focus_exited.emit()
	mouse(center(chest),false)
	assert(inv.snapshot_slots()==before and live.saves==0)
	mouse(center(hot),true)
	mouse(center(chest),false)
	assert(Store.slots(live,"a")[23].count==23 and inv.snapshot_slots()[0].is_empty())
	assert(not panel.hover.text.is_empty(), "Dropped stack name missing")
	await capture("survival")
	mouse(center(chest),true)
	mouse(center(bag),false)
	assert(inv.snapshot_slots()[35].count==23 and Store.slots(live,"a")[23].is_empty())
	if hud.touch_ui:
		mouse(center(bag),true)
		mouse(center(bag),false)
	else:
		quick(bag)
	assert(panel.hover.text.is_empty(), "Empty slot still shows the moved item")
	assert(Store.slots(live,"a")[0].count==23)
	quick(panel.card.get_node("Chest0"))
	assert(inv.snapshot_slots()==before and live.saves==4)
	mouse(center(hot),true)
	key(KEY_ESCAPE)
	mouse(center(chest),false)
	assert(inv.snapshot_slots()==before and live.saves==4)
	assert(not player.inventory_open and player.captured() and hud._hot_root.visible)
	await process_frame
	inv.set_creative(true)
	hud.open_chest(live,"a")
	await process_frame
	panel = hud._station
	assert("Creative" in panel.status.text and "read-only" in panel.status.text)
	var stored := Store.slots(live,"a")
	quick(panel.card.get_node("Chest2"))
	mouse(center(panel.card.get_node("Bag0")),true)
	mouse(center(panel.card.get_node("Chest23")),false)
	assert(Store.slots(live,"a")==stored and inv.snapshot_slots()==before and live.saves==4)
	await capture("creative")
	var close := center(panel.card.get_node("Close"))
	mouse(close,true)
	mouse(close,false)
	assert(not player.inventory_open and player.captured())
	for id in [521,522,639,615,945]:
		await process_frame
		live.decor.records.a[0] = id
		preload("res://scripts/homestead.gd").hint(live,"a",true)
		await process_frame
		assert(hud._station and hud._station.card.has_node("SetHome") == (id in [615,945]),str(id))
		key(KEY_ESCAPE)
	await process_frame
	inv.set_creative(false)
	live.decor.records.a[0]=507
	for id in [577,565]:
		inv.add(id,5)
		hud.open_chest(live,"a")
		await process_frame
		panel=hud._station
		var slot:Control=panel.card.get_node("Bag3")
		var dest:Control=panel.card.get_node("Chest23")
		mouse(center(slot),true)
		mouse(center(dest),false)
		assert(Store.slots(live,"a")[23]=={"id":id,"count":5})
		inv.add(id,2)
		quick(dest)
		assert(inv.snapshot_slots()[3]=={"id":id,"count":7} and Store.slots(live,"a")[23].is_empty())
		key(KEY_ESCAPE)
		await process_frame
		inv.remove(id,7)
	print("CHEST_PANEL_OK")
	quit()