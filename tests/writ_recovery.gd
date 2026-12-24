extends 'res://tests/writ_live.gd'

func run():
	assert(await interrupted(false))
	folder+='_creative'
	assert(await interrupted(true))
	print('WRIT_RECOVERY_OK stale reach / refusal / interrupted payment / replay / rotation / Creative resume / damaged primary')
	quit()

func interrupted(switch_mode:bool):
	await boot()
	var service=live.writs
	for seed_value in [1337,4747,9,-1]:
		var deck:=[]
		for i in service.LOCAL.size():
			var day:int=i*7+1
			var choice:String=service.local_kind(seed_value,Vector2i.ZERO,day)
			assert(choice not in deck and service.local_kind(seed_value,Vector2i.ZERO,day+6)==choice)
			for cell in [Vector2i.RIGHT,Vector2i.LEFT,Vector2i.UP,Vector2i.DOWN]:
				assert(service.local_kind(seed_value,cell,day)!=choice)
			deck.append(choice)
	await approach(board,2.1)
	await press(Bindings.key('interact'))
	var sheet=live.get_node('CharacterSheet')
	var src:Dictionary=sheet.journal.source
	var inv=w._inventory
	var path:String=live.path
	live.path=''
	await click(sheet.card.get_node('Accept'))
	assert(service.active(live).is_empty() and 'Could not save' in sheet.journal.note)
	live.path=path
	w.player.position+=Vector3.RIGHT*8
	await click(sheet.card.get_node('Accept'))
	assert(service.active(live).is_empty())
	w.player.position-=Vector3.RIGHT*8
	await click(sheet.card.get_node('Accept'))
	var q:Dictionary=service.active(live).values()[0]
	var job:Dictionary=service.BOOK[q.kind]
	if q.kind=='kiln':
		assert(not sheet.card.has_node('Deliver'))
		await press(KEY_ESCAPE)
		await approach(live.actors[q.contact].node.position,-1.5)
		await press(Bindings.key('interact'))
		assert(q.stage==1)
		await approach(board,2.1)
		await press(Bindings.key('interact'))
		sheet=live.get_node('CharacterSheet')
	for row in job.needs: inv.add(row[0],row[1])
	var goods=inv.snapshot_slots()
	var gold:int=inv.gold
	var xp:int=live.xp
	inv.set_creative(true)
	await click(sheet.card.get_node('Deliver'))
	assert(inv.snapshot_slots()==goods and inv.gold==gold and live.xp==xp)
	inv.set_creative(false)
	assert(w._save_player())
	var file:String=inv._path()
	var checkpoint=FileAccess.get_file_as_bytes(file)
	assert(DirAccess.make_dir_absolute(file+'.tmp')==OK)
	await click(sheet.card.get_node('Deliver'))
	assert(inv.gold==gold and inv.snapshot_slots()==goods and live.xp==xp,'Failed player checkpoint must roll back payment and materials')
	assert(FileAccess.get_file_as_bytes(file)==checkpoint and not service.paid(live,q.id))
	assert(DirAccess.remove_absolute(file+'.tmp')==OK)
	# Interrupt after player_save has committed, before living.json can record XP.
	live.path=''
	await click(sheet.card.get_node('Deliver'))
	assert(inv.gold==gold+job.gold and live.xp==xp+job.xp and sheet.journal.note.contains('pending'))
	assert(sheet.journal.receipt.is_empty(),'Do not show settled dialogue for pending XP')
	assert(live.save_store.read(path).writs.has(q.id))
	assert(JSON.parse_string(FileAccess.get_file_as_string(file)).inventory.rewards.has('writ/'+q.id))
	if switch_mode:
		inv.set_creative(true)
		assert(w._save_player())
	# Simulate next boot without letting shutdown flush the pending living save.
	live.path=path+'.other'
	await press(KEY_ESCAPE)
	w.queue_free()
	await process_frame
	await process_frame
	await boot()
	if switch_mode:
		var probe:=folder.path_join('interrupted.json')
		var pos:=Vector3(33,42,55)
		w._inventory._slots[0]={id=103,count=1,inscription={maker='Oak'}}
		assert(w._inventory.save_to_disk(probe+'.prev',pos))
		var broken:=FileAccess.open(probe,FileAccess.WRITE)
		broken.store_string('{"inventory":')
		broken.close()
		var restored:=PlayerInventory.new()
		var loaded:=restored.load_from_disk(probe)
		var anchored:bool=PlayerInventory.read_saved_transform(probe).get('pos')==pos
		print('WRIT_RESTORE loaded=',loaded,' anchored=',anchored,' xp=',live.xp,' expected=',xp+job.xp)
		assert(loaded and anchored,'Truncated primary hid the parked player checkpoint')
		assert(restored.save_to_disk(probe,pos) and restored.load_from_disk(probe))
		assert(restored._slots[0].inscription.maker=='Oak' and restored.rewards.has('writ/'+q.id))
		restored.free()
	assert(live.xp==xp+job.xp and w._inventory.gold==gold+job.gold)
	assert(live.state.writs.is_empty() and live.state.writ_done.has(q.id))
	await approach(board,2.1)
	await press(Bindings.key('interact'))
	sheet=live.get_node('CharacterSheet')
	# The board still has other contracts. Refuse the specific recovered ID,
	# not the entire week's work. Use the new service and the remounted board.
	var restored_source:Dictionary=sheet.journal.source
	var available:Array=live.writs.offers(live,restored_source)
	assert(live.writs.paid(live,q.id) and live.writs.offer(live,restored_source).is_empty())
	assert(not available.is_empty() and not sheet.card.has_node('Deliver'))
	for posting in available: assert(posting.id!=q.id)
	assert('no longer available' in live.writs.accept(live,restored_source,q))
	assert('Already settled' in live.writs.deliver(live,restored_source,q))
	assert(live.state.writs.is_empty() and live.xp==xp+job.xp and w._inventory.gold==gold+job.gold)
	await click(sheet.card.get_node('Accept'))
	assert(live.state.writs.size()==1 and live.state.writs.has(available[0].id))
	await press(KEY_ESCAPE)
	w.queue_free()
	await process_frame
	await process_frame
	await boot()
	assert(live.xp==xp+job.xp and w._inventory.gold==gold+job.gold)
	w.queue_free()
	await process_frame
	await process_frame
	return true
