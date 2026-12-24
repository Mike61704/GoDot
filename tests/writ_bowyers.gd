extends 'res://tests/writ_family.gd'

func run():
	root.size=Vector2i(1280,720)
	await boot()
	# Complete the starter through both issuers, with a supplied delivery.
	var beacons:=await open_job('beacons',true)
	await visit(board,2.1)
	await press(Bindings.key('interact'))
	await press(KEY_ESCAPE)
	for need in live.writs.BOOK.beacons.needs: w._inventory.add(need[0],need[1])
	await turn_in(beacons)
	var q:=await open_job('bowyers',true)
	if q.is_empty(): return
	var aid:Vector3=live.writs.point(q.route[0])
	var camp:Vector3=live.writs.point(q.route[1])
	w._inventory.select_slot(4)
	await visit(aid+Vector3.RIGHT*.72,2.45)
	for i in 180:
		if live.until<=live.clock: break
		await physics_frame
	await capture('scout')
	await press(Bindings.key('interact'))
	assert(q.stage==1)
	set_meta('audio_probe',true)
	var warnings:=[]
	live.field.child_entered_tree.connect(func(n):
		if n is AudioStreamPlayer3D and n.stream.resource_path.ends_with('/combat.warning.ogg'): warnings.append(live.clock))
	var approach_cell:int=mini(q.trail.size()-1,14)
	var outlook:Vector3=live.writs.point(q.trail[approach_cell])
	print('FIELD_OUTLOOK ',outlook,' camp ',camp,' distance ',outlook.distance_to(camp))
	await visit(outlook,0)
	await fight(q,2)
	for i in 80: await physics_frame
	for a in foes(q):
		print('FIELD_GUARD ',a.node.position,' home ',a.home)
		assert(a.node.position.distance_to(a.home)<.1,'Captors abandoned their prisoners early')
	for i in range(approach_cell-1,6,-1):
		await step_to(live.writs.point(q.trail[i]))
		if live.message.begins_with('Mira:'): break
	for i in 24:
		if 'captors' in live.message and 'Scout' not in live.message: break
		await physics_frame
	assert('captors' in live.message and 'Scout' not in live.message)
	remove_meta('audio_probe')
	if warnings.size()!=1:
		print('VOICE_CAMP_WARNING_MISSING ',warnings)
		quit(1)
		return
	for a in foes(q): assert(a.node.position==a.home and a.stagger_until>live.clock)
	var aim:Vector3=camp+Vector3.UP-w.player.get_node('Camera3D').global_position
	w.player.view_pitch=asin(aim.normalized().y)
	w.player.view_yaw=atan2(-aim.x,-aim.z)
	await capture('captors')
	var old:Dictionary=foes(q)[0]
	var release:float=old.stagger_until
	live.player_hit(old,1,205)
	var held:bool=old.stagger_until>=release
	print('FIELD_HOLD ',held)
	await press(Bindings.key('character'))
	var sheet=live.get_node('CharacterSheet')
	await click(sheet.card.get_node('Journal'))
	if not sheet.card.has_node('Abandon'):
		print('FIELD_MISSING journal abandon')
		quit(1)
		return
	await click(sheet.card.get_node('Abandon'))
	assert(live.state.writs.has(q.id))
	var path:String=live.path
	live.path=''
	await click(sheet.card.get_node('Confirm'))
	live.path=path
	assert(live.state.writs.has(q.id) and foes(q).size()==2)
	await click(sheet.card.get_node('Abandon'))
	await click(sheet.card.get_node('Confirm'))
	assert(not live.state.writs.has(q.id) and foes(q).is_empty() and not live.writs.field.scenes.has(q.id))
	assert(live.wayfinder.tracked(live)=='')
	await press(KEY_ESCAPE)
	await reboot()
	assert(not live.state.writs.has(q.id) and not live.writs.paid(live,q.id))
	q=await open_job('bowyers',true)
	aid=live.writs.point(q.route[0])
	camp=live.writs.point(q.route[1])
	await visit(aid,1.7)
	assert(live.writs.field.scenes.has(q.id),'Missing scout after reaccepting the order')
	await press(Bindings.key('interact'))
	assert(q.stage==1)
	await visit(outlook,0)
	await fight(q,2)
	live.hit(old,999,true)
	assert(q.stage==1 and foes(q).size()==2 and not q.slain.has(true))
	var sentry:Dictionary=foes(q)[1]
	assert(sentry.has('on_watch'))
	live.hit(sentry,999,false)
	assert(sentry.hp==1 and not q.slain.has(true))
	live.player_hit(sentry,1,205)
	for i in 30:
		await physics_frame
		if foes(q)[0].get('camp_alert',false): break
	var last:Dictionary=foes(q)[0]
	print('FIELD_RANGED ',last.get('camp_alert',false),' ',live.message)
	assert(last.get('camp_alert',false) and not last.has('on_watch'))
	assert('Camp alerted' in live.message or 'last blade' in live.message)
	assert(held and last.stagger_until>live.clock and last.node.position==last.home)
	await visit(camp,1.2)
	await fight(q,1)
	live.hit(old,999,true)
	await press(Bindings.key('interact'))
	assert(q.stage==1 and foes(q).size()==1)
	for foe in foes(q): live.player_hit(foe,999)
	assert(q.stage==2)
	await press(Bindings.key('interact'))
	assert(q.stage==3)
	await reboot()
	q=live.state.writs[q.id]
	assert(q.stage==3)
	await visit(camp,3.2)
	w.player.view_pitch=.055
	w._inventory.select_slot(4)
	for i in 310:
		if live.until<=live.clock: break
		await physics_frame
	assert(foes(q).is_empty())
	await capture('siblings')
	await press(Bindings.key('interact'))
	assert(q.stage==3,'Must approach the right sibling')
	await visit(camp+Vector3.RIGHT,1.2)
	await press(Bindings.key('interact'))
	assert(q.stage==4)
	await escort(q)
	await reboot()
	assert(live.writs.paid(live,'royal/bowyers'))
	assert(w._inventory.count_of(660)==1 and w._inventory.count_of(661)==1)
	# Draw the actual reward after loading, not a substituted weapon fixture.
	var inv:PlayerInventory=w._inventory
	assert(inv.first_empty_slot()==-1 and inv.selected_id()==202)
	var slots:=inv.snapshot_slots()
	slots[inv.selected_index()].runes={inscription=['Giles']}
	inv.restore_slots(slots)
	await press(Bindings.key('character'))
	sheet=live.get_node('CharacterSheet')
	await click(sheet.card.get_node('Slot_weapon'))
	var list:ItemList=sheet.card.get_node('Pack')
	for i in list.item_count:
		if list.get_item_metadata(i)==661: list.select(i)
	list.grab_focus()
	await press(KEY_ENTER)
	await process_frame
	assert(inv.equipped.weapon==661 and inv.active_item()==202)
	if not sheet.card.has_node('Draw'):
		print('RELIC_DRAW_MISSING full hotbar still holding ',inv.active_item())
		quit(1)
		return
	await capture('relic_draw')
	await pad(JOY_BUTTON_A)
	assert(inv.active_item()==661 and inv.snapshot_slots().has(slots[inv.selected_index()]))
	await press(KEY_ESCAPE)
	assert(w._save_player())
	await reboot()
	for i in 6: await physics_frame
	assert(w._inventory.active_item()==661 and w._arm_view._held_id==661 and w._swing.style=='axe')
	assert(w._inventory.snapshot_slots().has(slots[w._inventory.selected_index()]) and w._inventory.count_of(202)==1)
	await stop_world()
	print('WRIT_BOWYERS_OK')
	quit()
