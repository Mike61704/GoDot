extends 'res://tests/writ_signals.gd'

func run():
	root.size=Vector2i(1280,720)
	await boot()
	await reach(board,2.1,'notice board')
	var src:Dictionary=live.writs.nearby(live,w.player.position-Vector3.UP*.85)
	var quest:Dictionary=live.writs.offers(live,src,3)[0]
	assert(quest.field=='signal' and 'Accepted' in live.writs.accept(live,src,quest))
	var q:Dictionary=live.state.writs[quest.id]
	await reach(S.pos(q.route[0]),1.4,'signal')
	await use_action()
	for side in q.code: await pull(q,side)
	assert(q.stage==2)
	var foes:Array=live.actors.values().filter(func(a): return a.get('writ')==quest.id)
	assert(foes.size()==2)
	assert(foes.any(func(a): return a.kind=='bell_revenant') and foes.any(func(a): return a.kind=='wicker_wisp'))
	preload('res://scripts/audio_mixer.gd').setup()
	set_meta('audio_probe',true)
	assert(not live.score.featured)
	for i in 160:
		if live.score.featured: break
		await physics_frame
	assert(live.score.phrase=='legendary' and live.score.featured.playing,'Missing encounter music on engagement')
	remove_meta('audio_probe')
	for a in foes: live.player_hit(a,999)
	if q.stage!=2 or q.get('wave')!=2:
		print('WAVE_FAIL legendary resolved after one wave')
		quit(1)
		return
	assert(q.slain==[false,false] and live.writs.valid(q))
	assert('2/2' in live.writs.objective(q,live))
	assert(live.try_save() and w._save_player())
	await reboot()
	q=live.state.writs[quest.id]
	assert(q.wave==2 and q.stage==2)
	await visit(S.pos(q.route[1]),1.8)
	for i in 180:
		foes=live.actors.values().filter(func(a): return a.get('writ')==quest.id)
		if foes.size()==2: break
		await physics_frame
	assert(foes.size()==2)
	for a in foes: live.player_hit(a,999)
	assert(q.stage==3 and live.writs.valid(q))
	await reach(S.pos(q.route[1]),1.3,'reply')
	await use_action()
	assert(q.stage==4 and live.writs.valid(q) and 'KIT ALIVE' not in live.message)
	var entry:Dictionary=live.writs.BOOK[q.kind]
	await reach(board,2.1,'notice board')
	src=live.writs.nearby(live,w.player.position-Vector3.UP*.85)
	set_meta('audio_probe',true)
	assert('Still needed' in live.writs.deliver(live,src,q) and not live.score.featured)
	for need in entry.needs: w._inventory.add(need[0],need[1])
	# Another board has already awarded us this blade.
	w._inventory.add(entry.item,1)
	assert(w._inventory.wear('weapon',entry.item))
	await turn_in(q)
	assert(live.score.phrase=='complete' and live.score.featured.playing)
	remove_meta('audio_probe')
	await reboot()
	assert(w._inventory.equipped.weapon==entry.item)
	assert(w._inventory.count_of(entry.item)==1 and live.writs.paid(live,quest.id) and not live.score.featured)
	await stop_world()
	print('CHARTER_WAVES_OK')
	quit()
