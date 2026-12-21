extends SceneTree
## Run with -- --touch. BAG_VIEW optionally prefixes rendered screenshots.

class Storage:
	var world := {"_inventory": PlayerInventory.new()}
	var decor := {"records": {"a": [507,1,2,3,0]}}
	var field: Node
	var saves := 0
	func save(): saves += 1
	func say(_text): pass

var failed := false

func _initialize():
	run.call_deferred()

func expect(ok: bool, why: String):
	if not ok:
		failed = true
		push_error(why)

func tap(control: Control):
	var point := control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion,true)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = point
		root.push_input(event,true)

func check_cancel(live: Storage, panel, start: Control, end: Control):
	var inv: PlayerInventory = live.world._inventory
	var bag := inv.snapshot_slots()
	var stored := inv.storage.duplicate(true)
	var saves := live.saves
	var a := start.get_global_rect().get_center()
	var b := end.get_global_rect().get_center()
	for touch in [true,false]:
		for dest in [a,b]:
			var label := "%s cancel %s to %s" % ["Touch" if touch else "Mouse",start.name,dest]
			var press = InputEventScreenTouch.new() if touch else InputEventMouseButton.new()
			if not touch: press.button_index = MOUSE_BUTTON_LEFT
			press.position = a
			press.pressed = true
			Input.parse_input_event(press)
			Input.flush_buffered_events()
			expect(not panel.source.is_empty(),label+" did not start")
			if dest != a:
				var motion = InputEventScreenDrag.new() if touch else InputEventMouseMotion.new()
				motion.position = dest
				motion.relative = dest-a
				Input.parse_input_event(motion)
			var release = press.duplicate()
			release.position = dest
			release.pressed = false
			release.canceled = true
			Input.parse_input_event(release)
			Input.flush_buffered_events()
			expect(panel.source.is_empty() and inv.snapshot_slots()==bag and inv.storage==stored and live.saves==saves,label)

func capture(stage: String):
	await process_frame
	await process_frame
	var prefix := OS.get_environment("BAG_VIEW")
	if prefix.is_empty() or DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	expect(root.get_texture().get_image().save_png(prefix+"_"+stage+".png")==OK,"capture")

func check_back(button: Control):
	var back := Rect2(root.get_visible_rect().size.x - 82,8,74,46)
	expect(not button.get_global_rect().intersects(back),"Close overlaps overlay Back: "+str(button.get_path()))

func run():
	if DisplayServer.get_name()=="headless": root.size = Vector2i(900,450)
	var live := Storage.new()
	var inv: PlayerInventory = live.world._inventory
	root.add_child(inv)
	inv.ensure_ready()
	inv.add(Blocks.Id.LOG,12)
	inv.add(568)
	var hud := GameHUD.new()
	root.add_child(hud)
	hud.attach_inventory(inv)
	live.world.hud = hud
	hud._toggle_inv()
	await capture("bag")
	check_back(hud._panel.get_node("CloseButton"))
	var before := inv.snapshot_slots()
	tap(hud._panel_slots[27].bg)
	expect(inv.snapshot_slots()==before,"Tap must select without removing the stack")
	tap(hud._panel_slots[0].bg)
	expect(inv.snapshot_slots()[9].get("count")==12,"Tap a destination to move")
	for cell in hud._panel_slots:
		expect(cell.bg.get_global_rect().size.x >= 46,"Small inventory slot")
	tap(hud._panel_slots[0].bg)
	var quick := hud._panel.get_node_or_null("QuickMove")
	expect(quick != null,"Missing quick move")
	if quick: tap(quick)
	expect(inv.snapshot_slots()[0].get("count")==12,"Quick move to hotbar")
	var pack := inv.snapshot_slots()
	pack[9] = {"id":568,"count":2}
	var full := pack.duplicate(true)
	for i in full.size():
		if full[i].is_empty(): full[i] = {"id":Blocks.Id.LOG,"count":1}
	inv.restore_slots(full)
	inv.equipped.shield = 569
	hud._refresh_panel()
	tap(hud._panel_slots[0].bg)
	var equip := hud._panel.get_node_or_null("Equip")
	expect(equip != null,"Missing equip")
	if equip: tap(equip)
	expect(inv.snapshot_slots()==full and inv.equipped.get("shield")==569,"Full pack refuses swap without freeing the duplicate hotbar shield")
	hud._close_inv()
	inv.restore_slots(pack)
	inv.equipped.erase("shield")
	hud._toggle_inv()
	tap(hud._panel_slots[0].bg)
	if equip: tap(equip)
	pack[9].count = 1
	expect(inv.equipped.get("shield")==568 and inv.snapshot_slots()==pack,"Equip only the selected backpack shield")
	hud._close_inv()
	hud.open_chest(live,"a")
	await capture("chest")
	var card: Control = hud._station.card
	check_back(card.get_node("Close"))
	var first: Control = card.get_node("Bag0")
	expect(first.get_global_rect().size.x >= 46,"Chest cell too small")
	var chest := card.get_node("Chest0")
	check_cancel(live,hud._station,first,chest)
	tap(first)
	expect(live.saves == 1 and inv.count_of(Blocks.Id.LOG)==0,"Tap to store")
	check_cancel(live,hud._station,chest,first)
	tap(chest)
	expect(live.saves == 2 and inv.count_of(Blocks.Id.LOG)==12,"Tap to retrieve")
	hud._close_station()
	hud._toggle_craft()
	await capture("craft")
	var craft := hud._craft
	check_back(craft._panel.get_node("CloseButton"))
	var next := craft._panel.get_node_or_null("NextRecipes")
	expect(next != null,"No recipe paging")
	if next:
		tap(next)
		expect(craft._scroll.scroll_vertical > 0,"Tap next to scroll recipes")
		tap(craft._panel.get_node("PrevRecipes"))
		expect(craft._scroll.scroll_vertical == 0,"Return to first recipes")
	for control in [craft._tabs.get_child(0),craft._craft_btn,craft._filter,craft._list.get_child(0)]:
		expect(control.get_global_rect().size.y >= 44,"Small craft control: "+str(control.name))
	tap(craft._tabs.get_child(0))
	await process_frame
	tap(craft._list.get_child(1))
	tap(craft._craft_btn)
	expect(inv.count_of(Blocks.Id.LOG)==12,"Refused craft must not spend materials")
	tap(craft._list.get_child(0))
	tap(craft._craft_btn)
	expect(inv.count_of(Blocks.Id.PLANKS)==4 and inv.count_of(Blocks.Id.LOG)==11,"One tap crafts once")
	tap(craft._panel.get_node("CloseButton"))
	expect(not craft.is_open(),"Tap closes craft")
	inv.set_creative(true)
	hud._toggle_inv()
	await capture("creative")
	tap(hud._panel_slots[32].bg)
	tap(hud._panel_slots[0].bg)
	expect(inv.selected_index()==5 and inv.selected_id()==hud._visible_ids()[0],"Pick a creative hotbar item")
	var all := hud._panel.get_node_or_null("BrowseAll")
	expect(all != null,"Creative catalog needs keyboard-free browsing")
	if all:
		tap(all)
		tap(hud._next_page)
		expect(hud._page==1,"Page through all items")
	tap(hud._panel.get_node("CloseButton"))
	expect(not hud.is_inventory_open(),"Tap closes inventory")
	if not failed: print("MOBILE_INVENTORY_OK ",root.get_visible_rect().size)
	quit(int(failed))