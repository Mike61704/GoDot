extends 'res://tests/writ_ledger.gd'
## Follow the actual residents; no credit for walking past, a failed save or
## guessing at the board. Retain both statements after leaving the game.
func run():
	root.size=Vector2i(1280,720)
	await boot()
	var q:=await open_job('bowl')
	if q.is_empty(): return
	var first=live.actors[TOWN+'court/bard']
	marker(q,first.node.position,'Bard')
	await reach(first.node.position,-1.3,'wedding')
	var path:String=live.path
	live.path=''
	await use_action()
	live.path=path
	assert(q.stage==0)
	await use_action()
	assert(q.stage==1 and 'Bard' in live.message)
	var miss:String=live.message
	await reboot()
	q=live.state.writs[q.id]
	var second=live.actors[TOWN+'court/smith']
	marker(q,second.node.position,'Smith')
	await reach(second.node.position,-1.5,'wedding')
	await use_action()
	assert(q.stage==2 and 'Smith' in live.message)
	var other:String=live.message
	await reboot()
	q=live.state.writs[q.id]
	marker(q,board,'Board')
	await reach(board,2.1,'notice board')
	await use_action()
	var sheet=live.get_node('CharacterSheet')
	var src:Dictionary=sheet.journal.source
	assert(not sheet.card.has_node('Deliver') and 'first' in live.writs.deliver(live,src,q))
	var gold:int=w._inventory.gold
	var answer:=''
	for design in ['Rose','Reed','Star']:
		if design in miss or design in other:
			await tap(sheet.card.get_node(design))
			assert(q.stage==2 and w._inventory.gold==gold and not sheet.card.has_node('Deliver'))
		else:
			assert(answer=='')
			answer=design
	assert(answer!='')
	check_layout(sheet.card)
	await capture('potter')
	await tap(sheet.card.get_node(answer))
	assert(q.stage==3 and sheet.card.has_node('Deliver') and w._inventory.gold==gold)
	await press(KEY_ESCAPE)
	await reboot()
	q=live.state.writs[q.id]
	await turn_in(q)
	await stop_world()
	print('WRIT_BOWL_OK ',answer)
	quit()
