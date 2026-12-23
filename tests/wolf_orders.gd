extends 'res://tests/party_sheet_live.gd'
## Commands should never require taking off a weapon or spending a second bone.
func run():
	if DisplayServer.get_name()=='headless': root.size=Vector2i(577,360)
	var w=load('res://scenes/world.tscn').instantiate()
	w.world_seed=1337
	w.save_root='user://orders_'+str(Time.get_ticks_usec())
	w.load_radius=0
	root.add_child(w)
	for i in 360:
		await physics_frame
		if w._living.initialized and w.player.is_on_floor(): break
	var live=w._living
	var inv=w._inventory
	inv.set_creative(false)
	inv.add(205)
	assert(inv.wear('weapon',205))
	inv._slots[8]={}
	inv.select_slot(8)
	if inv.count_of(312)>0: inv.remove(312,inv.count_of(312))
	assert(inv.active_item()==205 and inv.count_of(312)==0)
	live.state.wolf_friend={source='test',level=2}
	await physics_frame
	await physics_frame
	await press(Bindings.key('character'))
	var card=live.get_node('CharacterSheet').card
	await tap(card.get_node('Companions'))
	if not card.has_node('Order_Guard'):
		print('WOLF_ORDERS_FAIL no direct choice with bow equipped')
		quit(1)
		return
	for mode in ['Guard','Stay','Follow']:
		var button=card.get_node('Order_'+mode)
		assert(not button.disabled)
		await tap(button)
		assert(paused and live.state.wolf_friend.order==mode)
		var disk=JSON.parse_string(FileAccess.get_file_as_string(live.path))
		assert(disk.wolf_friend.order==mode and inv.active_item()==205 and inv.count_of(312)==0)
		assert(live.wolf_friend.profile(live).points==1)
	if DisplayServer.get_name()!='headless':
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png('user://orders.png')==OK)
	await press(KEY_ESCAPE)
	assert(not paused and w.player.captured())
	await create_timer(.65).timeout
	w.queue_free()
	await process_frame
	await process_frame
	print('WOLF_ORDERS_OK')
	quit(0)
