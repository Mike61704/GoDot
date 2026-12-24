extends "res://tests/chest_panel_test.gd"
## Real button input; keep typed, sparse and customized stacks through disk reload.
var failures := 0

func check(ok: bool, message: String):
	if not ok:
		failures += 1
		print("SORT_FAIL ",message)

func tap(button: Control):
	mouse(center(button),true)
	mouse(center(button),false)

func run():
	var live := Storage.new()
	var inv: PlayerInventory = live.world._inventory
	root.add_child(inv)
	inv.ensure_ready()
	var hud := GameHUD.new()
	root.add_child(hud)
	hud.attach_inventory(inv)
	var seed := inv.snapshot_slots()
	seed[0] = {id=15,count=9}
	seed[9] = {id=313,count=2}
	seed[12] = {id=15,count=41}
	seed[17] = {id=103,count=1,wear=7,runes=[{id=2}]}
	seed[22] = {id=15,count=39}
	seed[23] = {id=103,count=1,wear=3}
	seed[34] = {id=2,count=4}
	seed[35] = {id=103,count=1}
	seed[39] = {id=313,count=7}
	inv.restore_slots(seed)
	inv.equipped.weapon = 201
	inv.select_slot(4)
	inv.storage.a = [{id=313,count=16,slot=1},{id=15,count=9,slot=23},
		{id=313,count=2,slot=8},{id=103,count=1,slot=7,wear=5,runes=[{id=4}]}]
	var original := inv.storage.duplicate(true)
	key(KEY_E)
	await process_frame
	var button := hud._panel.get_node_or_null("SortBag") as Button
	if not button:
		print("SORT_FAIL missing inventory button")
		quit(1)
		return
	check(button.is_visible_in_tree(),"bag button hidden")
	if hud.touch_ui: tap(hud._panel_slots[0].bg)
	tap(button)
	var bag := inv.snapshot_slots()
	check(hud._drag_slot==-1 and inv.storage==original,"stale selection or changed chest")
	check(bag.slice(0,9)==seed.slice(0,9) and inv.selected_index()==4 and inv.equipped.weapon==201,"hotbar or equipment")
	check(bag[9]==seed[34] and bag[10]=={id=15,count=64} and bag[11]=={id=15,count=16},"blocks together, full stack first")
	check(bag[12]=={id=313,count=9} and bag[39].is_empty(),"reserve consolidation")
	check(bag.has(seed[17]) and bag.has(seed[23]) and bag.has(seed[35]),"instance data changed")
	tap(button)
	check(inv.snapshot_slots()==bag,"sort twice must be stable")
	await capture("bag")
	key(KEY_ESCAPE)
	inv.restore_slots(seed)
	hud.open_chest(live,"a")
	await process_frame
	var panel = hud._station
	var chest_btn := panel.card.get_node_or_null("SortStorage") as Button
	var pack_btn := panel.card.get_node_or_null("SortBag") as Button
	if not chest_btn or not pack_btn:
		print("SORT_FAIL missing storage controls")
		quit(1)
		return
	tap(chest_btn)
	var chest := Store.slots(live,"a")
	check(chest[0]=={id=15,count=9} and chest[1]=={id=313,count=18} and chest[2].get("wear")==5,"chest order")
	check(inv.snapshot_slots()==seed and panel.usage.text=="3 / 24","sort crossed inventory boundary")
	tap(pack_btn)
	check(Store.slots(live,"a")==chest and inv.snapshot_slots()[9]==seed[34],"independent backpack sort")
	await capture("chest")
	var saved_bag := inv.snapshot_slots()
	var path := "user://sorted_%d.json" % Time.get_ticks_usec()
	check(inv.save_to_disk(path) and inv.load_from_disk(path),"disk reload")
	DirAccess.remove_absolute(path)
	# JSON decodes numeric metadata as floats and StringName keys as strings.
	var reloaded := Store.slots(live,"a")
	check(reloaded[2].wear==5 and reloaded[2].runes[0].id==4,"chest runes on disk")
	check(inv.snapshot_slots()[13].wear==7 and inv.snapshot_slots()[13].runes[0].id==2,"bag runes on disk")
	check(JSON.parse_string(JSON.stringify([inv.snapshot_slots(),reloaded]))==JSON.parse_string(JSON.stringify([saved_bag,chest])),"disk order and metadata")
	inv.storage.a = original.a.duplicate(true)
	live.decor.records.erase("a")
	tap(chest_btn)
	check(inv.storage==original,"stale chest sorted")
	live.decor.records.a = [507,1,2,3,0]
	inv.storage.a.append({id=313,count=2,slot=1})
	var bad := inv.storage.duplicate(true)
	tap(chest_btn)
	check(inv.storage==bad,"invalid sparse storage rewritten")
	key(KEY_ESCAPE)
	inv.set_creative(true)
	key(KEY_E)
	check(not button.is_visible_in_tree(),"Creative catalog shows sort")
	await create_timer(.7).timeout
	print("INVENTORY_SORT_OK" if not failures else "INVENTORY_SORT_FAIL"," touch=",hud.touch_ui)
	quit(int(failures>0))
