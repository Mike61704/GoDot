extends 'res://tests/writ_live.gd'
const Scale=preload('res://scripts/hud_scale.gd')
func run():
	root.size=Vector2i(577,360)
	await boot()
	await approach(base+Vector3(11,0,7),-2)
	for i in 55:
		await physics_frame
		if live.street.caption.visible and 'volunteer' in live.street.caption.text: break
	assert('volunteer' in live.street.caption.text)
	for size in [Vector2i(577,360),Vector2i(1280,720),Vector2i(1920,1080)]:
		root.size=size
		for i in 5: await process_frame
		if size.x==577: await capture('small_hail')
		var caption:Rect2=live.street.caption.get_global_rect()
		var hp:Rect2=live.hud.get_global_rect()
		var map=w.hud.get_node('MiniMap')
		print('VOICE_BOUNDS ',size,' ',caption,' hp=',hp,' map=',map.get_global_rect())
		var view:Vector2=live.street.caption.get_viewport_rect().size # touch stretches a logical viewport
		if hp.intersects(caption) or (map.visible and map.get_global_rect().intersects(caption)) or caption.position.y<Scale.status_top(view)-6:
			print('VOICE_HUD_COLLISION')
			quit(1)
			return
		assert(caption.end.y<view.y*.5)
	root.size=Vector2i(1280,720)
	var home=live.homes['(0, 0)/']
	assert(home.notices.size()==2)
	for sign in home.get_children():
		if sign is Label3D:
			assert(sign.text!='Cloth and fruit' and sign.get_aabb().size.x<3 and not sign.fixed_size)
	for board_node in home.notices:
		var at:Vector3=board_node.global_position
		var front:Vector3=board_node.global_basis.z
		assert(board_node.get_aabb().size.x<2 and board_node.find_children('*','Label3D').is_empty())
		assert(live.writs.nearby(live,at-front).is_empty())
		assert(live.writs.nearby(live,at+front*3).is_empty())
		await approach(at,front.z*2.15)
		for i in 4: await physics_frame
		assert('Read notice board' in live.label.text)
		var feet:Vector3=w.player.position-Vector3.UP*.85
		w._inv_loaded=false
		var loading:String=live.interact(feet,true)
		w._inv_loaded=true
		assert(not paused and 'Loading' in loading)
		live.alarms['(0, 0)/']=live.clock+4
		var refusal:String=live.interact(feet,true)
		live.alarms.erase('(0, 0)/')
		if paused or 'Guards alerted' not in refusal:
			print('VOICE_POST_REFUSAL_MISSING ',refusal)
			quit(1)
			return
		if front.z<0: await capture('watch_board')
		if w.player.touch_mode: await zone('interact')
		else: await pad(JOY_BUTTON_X)
		assert(paused and live.get_node('CharacterSheet').journal.source.node==board_node)
		if w.player.touch_mode: await zone('back')
		else: await pad(JOY_BUTTON_B)
		assert(not paused)
	w.queue_free()
	await process_frame
	await process_frame
	print('WRIT_SIGHT_OK')
	quit()
