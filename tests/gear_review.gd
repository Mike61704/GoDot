extends SceneTree
func _initialize(): run.call_deferred()
func click(node,twice:=false):
	var where = node.get_global_transform_with_canvas() * (Vector2(30,16) if twice else node.size*.5)
	var motion = InputEventMouseMotion.new()
	motion.position = where
	root.push_input(motion,true)
	for down in [true,false]:
		var e = InputEventMouseButton.new()
		e.position = where
		e.pressed = down
		e.double_click = twice and down
		e.button_index = MOUSE_BUTTON_LEFT
		root.push_input(e,true)
	await process_frame
	await process_frame

func press(key):
	for down in [true,false]:
		var e = InputEventKey.new()
		e.keycode = key
		e.pressed = down
		root.push_input(e,true)
func run():
	var w = load('res://scenes/world.tscn').instantiate()
	w.world_seed = 1337
	w.save_root = 'user://gear_test_'+str(Time.get_ticks_usec())
	w.load_radius = 0
	root.add_child(w)
	for i in 240:
		await physics_frame
		if w._living.initialized: break
	var live = w._living
	var inv = w._inventory
	inv.set_creative(false)
	for i in 3: live.gain_xp(live.threshold)
	live.gain_xp(75)
	inv.gold = 320
	for id in [254,255,256,257,202,568,585,634,635,636,574,262,204]:
		assert(inv.add(id)==1)
		if id not in [574,262,204]: assert(inv.wear(inv.gear_slot(id),id))
	press(KEY_C)
	await process_frame
	if not w.hud.has_method('_toggle_craft') or not w.hud._craft.is_open():
		print('FAIL C does not open crafting')
		quit(1)
		return
	press(KEY_E)
	await process_frame
	assert(w.hud.is_inventory_open() and not w.hud._craft.is_open())
	await click(w.hud._panel.get_node('CraftButton'))
	assert(w.hud._craft.is_open() and not w.hud.is_inventory_open())
	press(KEY_E)
	await process_frame
	await click(w.hud._panel.get_node('CharacterButton'))
	if not live.has_node('CharacterSheet'):
		print('FAIL inventory link does not open character sheet')
		quit(1)
		return
	assert(paused and w.player.inventory_open)
	var sheet = live.get_node('CharacterSheet')
	for dim in [Vector2i(577,360),Vector2i(1280,720),Vector2i(1920,1080)]:
		root.size = dim
		for i in 6: await process_frame
		await RenderingServer.frame_post_draw
		var img = root.get_texture().get_image()
		assert(img.save_png('res://artifacts/gear_%s.png'%dim.x)==OK)
		print('CAPTURE_OK res://artifacts/gear_%s.png'%dim.x)
	await click(sheet.card.get_node('Add_Strength'))
	assert(live.stats.Strength==1 and live.points()==8)
	var swords = inv.count_of(202)
	var helmets = inv.count_of(254)
	await click(sheet.card.get_node('Remove'))
	assert(not inv.equipped.has('weapon') and inv.count_of(202)==swords+1)
	await click(sheet.card.get_node('Slot_head'))
	assert(sheet.slot=='head')
	await click(sheet.card.get_node('Pack'),true)
	assert(inv.equipped.head==262 and inv.count_of(254)==helmets+1)
	print('GEAR_INPUT_OK')
	press(KEY_ESCAPE)
	await process_frame
	assert(not paused and w.player.captured())
	press(KEY_K)
	await process_frame
	assert(paused)
	press(KEY_K)
	await process_frame
	assert(not paused and w.player.captured())
	print('REOPEN_OK')
	quit()