extends 'res://tests/writ_ledger.gd'
## Load the actual assigned frontier region. Reposition for travel and inject
## lethal damage; this tests the assignment, seals, death and judgment, not DPS.
func stream_to(p:Vector3):
	var cell:=S.region(p)
	w.player.set_physics_process(false)
	w.player.velocity=Vector3.ZERO
	w.player.position=p+Vector3.UP*.85
	for i in 550:
		await physics_frame
		if not w.regions.get(cell) is Dictionary: continue
		live.populate(p)
		if not w.player_held_by_stream and live.vaults.plans.has(cell): return
	print('ASSIZE_STREAM_FAIL ',p)
	quit(1)

func clear_vault(q:Dictionary):
	var entry:=S.pos(q.route[0])
	var cell:=S.region(entry)
	print('ASSIZE_ROUTE ',q.id,' ',entry,' T',q.tier,' ',q.vault)
	await stream_to(entry)
	var service=live.writs.field.Vault
	for i in 120:
		if q.stage==1: break
		await physics_frame
	assert(q.stage==1 and entry==S.pos(q.route[0]))
	var chamber:Dictionary=service.chamber(live,q)
	assert(chamber.plan.tier==q.tier and chamber.key==q.vault)
	for i in 2:
		var point:Vector3=chamber.base+Vector3(chamber.plan.switches[i])
		await stream_to(point)
		marker(q,point,'Seal')
		for j in 3:
			if live.vaults.rune(live,q.vault+str(i))==live.vaults.answer(chamber.plan,i): break
			assert('Turn seal' in live.interact(point,false))
			await use_action()
	assert(live.vaults.solved(live,chamber))
	var boss:=S.pos(q.route[1])
	await stream_to(boss+Vector3.FORWARD*2.2)
	marker(q,boss,'Warden')
	var a:Dictionary=live.actors[q.vault+'warden']
	live.Life.guard_hit(live,a,9999)
	assert(q.stage==1)
	live.player_hit(a,9999)
	assert(q.stage==2)
	await physics_frame
	await physics_frame
	assert(chamber.cleared and live.vaults.plans.has(cell))
	marker(q,king,'King')
	await stream_to(king+Vector3.FORWARD*1.75)
	await reach(king,-1.75,'Talk to King')
	w.player.set_physics_process(true)

func judgment(q:Dictionary,verdict:String):
	await use_action()
	var sheet=live.get_node('CharacterSheet')
	var src:Dictionary=sheet.journal.source
	assert(not sheet.card.has_node('Deliver'))
	var inv:PlayerInventory=w._inventory
	var gold:=inv.gold
	assert('verdict' in live.writs.deliver(live,src,q))
	check_layout(sheet.card)
	await capture('judgment')
	await click(sheet.card.get_node(verdict))
	assert(q.verdict==verdict and inv.gold==gold)
	await press(KEY_ESCAPE)
	assert(w._save_player())
	await reboot()
	q=live.state.writs[q.id]
	assert(q.verdict==verdict)
	await reach(king,-1.75,'Talk to King')
	await use_action()
	sheet=live.get_node('CharacterSheet')
	await click(sheet.card.get_node('Deliver'))
	assert(live.state.verdict==verdict and w._inventory.gold==gold+live.writs.BOOK.assize.gold)
	check_layout(sheet.card)
	await capture('decree')
	await press(KEY_ESCAPE)
	await reboot()
	await reach(king,-1.75,'Talk to King')
	await use_action()
	sheet=live.get_node('CharacterSheet')
	assert(not sheet.card.has_node('Accept') and not sheet.card.has_node('Deliver'))
	assert('Already' in live.writs.deliver(live,sheet.journal.source,q))
	assert(live.state.verdict==verdict and w._inventory.gold==gold+live.writs.BOOK.assize.gold)
	check_layout(sheet.card)
	await capture('epilogue')
	await press(KEY_ESCAPE)
	var appeal:Dictionary={town=TOWN,kind='winter'}
	live.writs.Letters.address(live,appeal)
	assert(appeal.thread=='winter/'+verdict)

func run():
	root.size=Vector2i(1280,720)
	await boot()
	prior('witness')
	var q:=await open_job('assize',true)
	if q.is_empty(): return
	assert(q.tier==5 and S.region(S.pos(q.route[0]))!=Vector2i.ZERO)
	var original:String=q.vault
	assert('Reassigned' in live.writs.field.Vault.redirect(live,q))
	assert(q.tier==5 and q.vault!=original)
	await press(Bindings.key('map'))
	var map=w.hud.get_node('WorldMap')
	await tap(map.next_button)
	var chart=map.chart
	var mark:Vector2=chart.markers['writ/'+q.id].pos
	assert(chart.selected=='writ/'+q.id and 'Vault T5' in map.status.text)
	for point in [chart.player,mark]:
		assert(Rect2(Vector2.ZERO,chart.size).has_point(chart.size*.5+(point-chart.center)*chart.zoom))
	await capture('frontier')
	await press(KEY_ESCAPE)
	await clear_vault(q)
	await judgment(q,'Exile')
	await stop_world()
	print('WRIT_ASSIZE_OK')
	quit()
