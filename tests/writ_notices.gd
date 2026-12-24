extends 'res://tests/writ_ledger.gd'
## Short supply appeals are the quiet weeks. Prove exact quantities and then
## follow the families' later notices in this town, not a neighbouring one.
func notice(kind:String):
	for i in live.writs.LOCAL.size():
		w._day=1+7*i
		if live.writs.local_kind(campaign_seed,Vector2i.ZERO,w._day)==kind: break
	await reach(board,2.1,'notice board')
	await use_action()
	var sheet=live.get_node('CharacterSheet')
	assert(live.writs.offer(live,sheet.journal.source).kind==kind)
	check_layout(sheet.card)
	return sheet

func run():
	root.size=Vector2i(1280,720)
	await boot()
	var pot:=await open_job('kiln')
	await reach(live.actors[pot.contact].node.position,-1.5,'firing mark')
	await use_action()
	for need in live.writs.BOOK.kiln.needs: w._inventory.add(need[0],need[1])
	await reach(board,2.1,'notice board')
	await turn_in(pot)
	var inv:PlayerInventory=w._inventory
	for kind in ['winter','pilgrims','ferry','glass','garden']:
		var sheet=await notice(kind)
		var src:Dictionary=sheet.journal.source
		var q:Dictionary=live.writs.offer(live,src)
		await click(sheet.card.get_node('Accept'))
		var entry:Dictionary=live.writs.BOOK[kind]
		var gold:int=inv.gold
		for need in entry.needs:
			inv.remove(need[0],inv.count_of(need[0]))
			inv.add(need[0],need[1])
		var last:Array=entry.needs.back()
		inv.remove(last[0],1)
		var slots:=inv.snapshot_slots()
		await click(sheet.card.get_node('Deliver'))
		assert(inv.gold==gold and inv.snapshot_slots()==slots)
		inv.add(last[0],1)
		await click(sheet.card.get_node('Deliver'))
		assert(inv.gold==gold+entry.gold and 'Already' in live.writs.deliver(live,src,q))
		for need in entry.needs: assert(inv.count_of(need[0])==0)
		await press(KEY_ESCAPE)
	await reboot()
	assert(live.state.writ_done.size()==6)
	for kind in ['wake','bowl','vigil']:
		var sheet=await notice(kind)
		var q:Dictionary=live.writs.offer(live,sheet.journal.source)
		if not q.has('thread'):
			print('NOTICE_NO_MEMORY ',kind)
			quit(1)
			return
		assert(not sheet.card.get_children().any(func(c): return c is Label and c.text==live.writs.BOOK[kind].story))
		if kind=='vigil': await capture('letter')
		await press(KEY_ESCAPE)
	var linked:=await open_job('wake')
	await reboot()
	assert(live.state.writs[linked.id].thread==linked.thread)
	var q:Dictionary=live.state.writs[linked.id]
	await reach(S.pos(q.route[0]),1.3,'signal')
	await use_action()
	for side in q.code:
		await reach(S.pos(q.route[1])+Vector3.RIGHT*side,1,'Pull')
		await use_action()
	await reach(board,2.1,'notice board')
	await turn_in(q)
	await reboot()
	assert(live.state.writ_threads[linked.id]=='wake')
	var letter:Dictionary=live.writs.Letters.read_letter(live,'wake',linked.id)
	assert('second ribbon' in letter.ending)
	var distant:Dictionary={town='(1, 0)/',kind='wake'}
	live.writs.Letters.address(live,distant)
	assert(not distant.has('thread'))
	await stop_world()
	print('WRIT_NOTICES_OK')
	quit()
