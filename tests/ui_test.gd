extends SceneTree

var failed := false

func check(ok: bool, why: String) -> void:
	if not ok:
		failed = true
		push_error(why)

func _initialize() -> void:
	run.call_deferred()

func key(code: int) -> void:
	for down in [true,false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = down
		root.push_input(e,true)

func click(c: Control, button := MOUSE_BUTTON_LEFT) -> void:
	var pt := c.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = pt
	root.push_input(motion,true)
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.position = pt
		e.button_index = button
		e.pressed = down
		root.push_input(e,true)

func run() -> void:
	# The test mutates the in-memory view only. Don't write the player's profile.
	SettingsStore.current().clear()
	SettingsStore.current().merge(SettingsStore.DEFAULTS)
	root.size = Vector2i(1280,720)
	var m := GameMenu.new()
	root.add_child(m)
	for i in 4: await process_frame
	var valley := m.get_node("Backdrop")
	var start: Vector3 = valley.camera.position
	valley._process(1)
	check(start != valley.camera.position,"camera still")
	click(m.find_child("SettingsButton",true,false))
	for i in 3: await process_frame
	check(m.settings_panel.is_visible_in_tree(),"settings click")
	click(m.controls_tab)
	for i in 3: await process_frame
	check(m.key_page.is_visible_in_tree(),"keys click")
	click(m.key_buttons.inventory)
	key(KEY_W)
	check(m.pending == "inventory" and "Already" in m.key_hint.text,"duplicate assignment")
	key(KEY_ESCAPE)
	check(m.pending == "" and m.key_page.visible,"cancel remap")
	SettingsStore.current()["keys/inventory"] = KEY_I
	SettingsStore.current()["keys/move_forward"] = KEY_B
	Bindings.apply()
	var codes := []
	for e in InputMap.action_get_events("move_forward"): codes.append(e.keycode)
	check(KEY_B in codes and KEY_UP in codes and not KEY_W in codes,"movement remap")
	m.free()
	var inv := PlayerInventory.new()
	root.add_child(inv)
	inv.add(Blocks.Id.DIRT,9)
	var hud := GameHUD.new()
	root.add_child(hud)
	hud.attach_inventory(inv)
	key(KEY_E)
	check(not hud.is_inventory_open(),"old binding")
	key(KEY_I)
	check(hud.is_inventory_open(),"new binding")
	for dims in [Vector2i(577,360),Vector2i(1920,1080),Vector2i(1024,768)]:
		root.size = dims
		for i in 3: await process_frame
		var bounds := hud._panel.get_global_rect()
		var vp := root.get_visible_rect()
		check(vp.encloses(bounds) and bounds.get_center().distance_to(vp.get_center()) < 1.0,"fit "+str(dims))
		click(hud._panel_slots[27].bg,MOUSE_BUTTON_RIGHT)
		check(hud.held_total() == 5,"split")
		click(hud._panel_slots[27].bg)
		check(hud.held_total() == 0 and inv.selected_count() == 9,"merge")
	key(KEY_ESCAPE)
	check(not hud.is_inventory_open(),"close")
	inv.set_creative(true)
	key(KEY_I)
	var ids := []
	for group in hud._groups:
		var rows: Array = hud._groups[group]
		check(rows.size() <= 27,"overflow "+group)
		for id in rows:
			check(not id in ids and hud._tile_tex(id) != null,"duplicate or missing icon "+str(id))
			ids.append(id)
	ids.sort()
	check(ids == Items.common_ids(),"catalog completeness")
	for id in Items.catalog_ids():
		if Items.royal(id):
			hud._browse(Items.item_name(id))
			check(id not in ids and id not in hud._results,"royal reward leaked into Creative")
	if not hud.has_method('_browse'):
		push_error('Missing Creative search')
		quit(1)
		return
	hud._browse('horse')
	for id in [624,640,641,642]: check(id in hud._visible_ids(), 'horse search ' + str(id))
	hud._browse('boat')
	check(643 in hud._visible_ids(), 'boat search')
	hud._browse('')
	click(hud._next_page)
	check(hud._page==1,'second catalog page')
	click(hud._panel_slots[0].bg)
	check(inv.selected_id()==hud._results[27],'pick second page')
	hud._search.text='hanging lantern'
	hud._browse(hud._search.text)
	check(hud._visible_ids()==[735],'search hanging lantern')
	click(hud._panel_slots[0].bg)
	check(inv.selected_id()==735,'pick filtered result')
	hud._browse('zz-missing')
	click(hud._panel_slots[0].bg)
	check(inv.selected_id()==735,'empty result preserved hotbar')
	for section in range(1,5):
		hud._collection.select(section)
		hud._collection.item_selected.emit(section)
		check(hud._results.size()==(90 if section==4 else 100),'collection '+str(section))
		hud._set_page(3)
		click(hud._panel_slots[0].bg)
		check(inv.selected_id()==781+section*100,'page four '+str(section))
	for dims in [Vector2i(577,360),Vector2i(1280,720),Vector2i(1920,1080)]:
		root.size = dims
		for i in 3: await process_frame
		click(hud._tabs.Shapes)
		var eaves: int = hud._visible_ids().find(721)
		check(eaves >= 0 and eaves < 27, "Slate Eaves in Shapes")
		if eaves >= 0 and eaves < 27:
			click(hud._panel_slots[eaves].bg)
			check(inv.selected_id() == 721, "pick Slate Eaves at "+str(dims))
		click(hud._tabs.Fittings)
		check(hud._category == "Fittings", "open fittings at "+str(dims))
		check(hud._groups.Fittings.size() == 25, "fittings count")
		click(hud._panel_slots[24].bg)
		check(inv.selected_id() == 735, "pick Hanging Lantern at "+str(dims))
		for i in 24:
			click(hud._panel_slots[i].bg)
			check(inv.selected_id() == 508+i, "fitting selection "+str(i))
		click(hud._tabs.Trades)
		check(hud._category == "Trades", "trades tab "+str(dims))
		check(hud._groups.Trades.size() == 26, "trades count")
		for i in 24:
			click(hud._panel_slots[i].bg)
			check(inv.selected_id() == 532+i, "trade selection "+str(i))
		click(hud._panel_slots[24].bg)
		check(inv.selected_id() == 637, "Bloomery selection")
		click(hud._panel_slots[25].bg)
		check(inv.selected_id() == 639, "Minecart selection")
		click(hud._tabs.Gear)
		check(hud._category == "Gear" and hud._groups.Gear.size() == 27, "gear tab")
		check(hud._groups.Gear.slice(24) == [640,641,642], "Gear travel items")
		for i in 24:
			click(hud._panel_slots[i].bg)
			check(inv.selected_id() == 562+i, "gear selection "+str(i))
		click(hud._tabs.Castle)
		check(hud._category == "Castle" and hud._groups.Castle.size() == 24, "castle tab")
		for i in 24:
			click(hud._panel_slots[i].bg)
			check(inv.selected_id() == 586+i, "castle selection "+str(i))
		click(hud._tabs.Village)
		check(hud._category == "Village" and hud._groups.Village.size() == 25, "village tab")
		check(hud._groups.Village.slice(24) == [643], "Village travel items")
		for i in 24:
			click(hud._panel_slots[i].bg)
			check(inv.selected_id() == 610+i, "village selection "+str(i))
		click(hud._tabs.Food)
		for i in 6:
			click(hud._panel_slots[hud._groups.Food.size()-6+i].bg)
			check(inv.selected_id() == 556+i, "food selection "+str(i))
		check(hud._category == "Food", "last tab at "+str(dims))
	click(hud._tabs.Tools)
	check(hud._category == "Tools","category")
	click(hud._panel_slots[0].bg)
	check(inv.selected_id() == hud._groups.Tools[0],"equip")
	var save := JSON.parse_string(JSON.stringify(inv.save_data())) as Dictionary
	inv.load_data(save)
	check(inv.selected_id() == hud._groups.Tools[0],"reload")
	click(hud._panel_slots[27].bg,MOUSE_BUTTON_RIGHT)
	check(inv.selected_id() == Blocks.Id.DIRT,"reset slot")
	key(KEY_3)
	click(hud._panel_slots[1].bg)
	check(inv.selected_index() == 2 and inv.selected_id() == hud._groups.Tools[1],"slot switch")
	key(KEY_I)
	inv.set_creative(false)
	inv.select_slot(0)
	check(inv.selected_id() == Blocks.Id.DIRT and inv.selected_count() == 9,"survival preserved")
	if not failed: print("UI_OK catalog=",ids.size()," sizes=3 bindings=",Bindings.ACTIONS.size())
	quit(int(failed))
