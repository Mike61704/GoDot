extends 'res://tests/writ_assize.gd'
## One continuous campaign on a disposable world. No seeded receipts, objective
## writes or simulated quest events. Fast travel to prompts, supplied materials,
## no random cave patrols, accelerated lethal hits. Focused tests cover walking.
func accept_order(kind:String) -> Dictionary:
	await reach(king,-1.75,'Talk to King')
	var q:=await open_job(kind,true)
	assert(q.id=='royal/'+kind and live.writs.active(live).size()==1)
	return q

func settle_order(q:Dictionary):
	await reach(king,-1.75,'Talk to King')
	await turn_in(q)
	print('COURT_PAID ',q.id,' gold=',w._inventory.gold,' rank=',live.level)
	assert(live.state.writ_done.has(q.id) and w._inventory.rewards.has('writ/'+q.id))

func battle(q:Dictionary):
	var actors:Array=[]
	for i in 60:
		actors=live.actors.values().filter(func(a): return a.get('writ')==q.id)
		if actors.size()==2: break
		await physics_frame
	assert(actors.size()==2)
	for a in actors: live.player_hit(a,9999)

func guide(q:Dictionary,back:bool):
	var last:int=q.trail.size()-1
	for i in range(1,last+1):
		var p:=S.pos(q.trail[last-i if back else i])
		await approach(p,0)
		for j in 70:
			if q.cursor>=i: break
			await physics_frame
		assert(q.cursor>=i,'Stuck on '+str(i)+' '+live.message)

func rescue():
	var q:=await accept_order('bowyers')
	var scout:=S.pos(q.route[0])
	var camp:=S.pos(q.route[1])
	await reach(scout,1.6,'scout')
	await use_action()
	await approach(camp,1.2)
	await battle(q)
	await reach(camp+Vector3.LEFT,1.1,'Mira')
	await use_action()
	await reach(camp+Vector3.RIGHT,1.1,'Ket')
	await use_action()
	assert(q.stage==4)
	await guide(q,false)
	await reach(scout,1.1,'all-clear')
	await use_action()
	await settle_order(q)

func below_hill(kind:String) -> Array:
	var q:=await accept_order(kind)
	live.cave_encounters.ready=INF
	var h=live.writs.field.hollows
	await reach(S.pos(q.route[0]),1.3,'Descend')
	await use_action()
	if kind=='toll':
		await reach(h.stop(q,1),0,'Bind blue')
		await use_action()
	else:
		await reach(h.stop(q,1),0,'far latch')
		await use_action()
		await reach(h.stop(q),0,'near latch')
		await use_action()
	await reach(S.pos(q.trail.back()),0,'die' if kind=='toll' else 'Free Kit')
	await use_action()
	assert(q.stage==3)
	if kind=='witness': await guide(q,true)
	await reach(S.pos(q.route[1]),0,'Return' if kind=='toll' else 'Bring Kit')
	await use_action()
	assert(q.stage==4)
	await settle_order(q)
	return q.route

func answer():
	var q:=await accept_order('fires')
	await reach(S.pos(q.route[0]),1.4,'signal')
	await use_action()
	for side in q.code:
		await reach(S.pos(q.route[1])+Vector3.RIGHT*side,1,'Pull')
		await use_action()
	await battle(q)
	await reach(S.pos(q.route[1]),1,'reply')
	await use_action()
	await settle_order(q)

func run():
	root.size=Vector2i(1280,720)
	await boot()
	assert(w._inventory.rewards.is_empty())
	var first:=await accept_order('beacons')
	await reach(board,2.1,'notice board')
	await use_action()
	await press(KEY_ESCAPE)
	for need in live.writs.BOOK.beacons.needs: w._inventory.add(need[0],need[1])
	await settle_order(first)
	await rescue()
	var vault:=await accept_order('sealbreak')
	await clear_vault(vault)
	await settle_order(vault)
	var die:=await below_hill('toll')
	for id in [660,661,662,663]: assert(w._inventory.count_of(id)==1)
	await reboot()
	var account:=await ledger()
	assert(live.writs.paid(live,account.id))
	await answer()
	var prison:=await below_hill('witness')
	assert(die[0]!=prison[0] and die[1]!=prison[1])
	var final:=await accept_order('assize')
	assert(final.vault!=vault.vault and final.tier==5)
	await clear_vault(final)
	await judgment(final,'Service')
	await press(Bindings.key('character'))
	var sheet=live.get_node('CharacterSheet')
	await click(sheet.card.get_node('Journal'))
	await click(sheet.card.get_node('Chronicle'))
	for i in live.writs.ROYAL.size():
		var name:String=live.writs.ROYAL[-1-i]
		check_layout(sheet.card)
		assert(sheet.card.get_children().any(func(c): return c is Label and c.text==live.writs.BOOK[name].ending))
		assert(not sheet.card.has_node('Deliver'))
		await click(sheet.card.get_node('Next'))
	await press(KEY_ESCAPE)
	assert(live.writs.ROYAL.size()>=8 and live.state.writ_done.size()==live.writs.ROYAL.size())
	for chapter in live.writs.ROYAL:
		assert(live.state.writ_done['royal/'+chapter]==chapter and w._inventory.rewards.has('writ/royal/'+chapter))
	print('COURT_CLOSED ',live.state.writ_done,' verdict=',live.state.verdict,' level=',live.level)
	await stop_world()
	print('WRIT_COURT_OK')
	quit()
