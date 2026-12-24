extends 'res://tests/charter_beasts.gd'
## Drive the real signal ambush from the field scan. The issuer owns tier;
## supply it here as a fixture, without changing the 5.17 royal campaign.

func actor(i:int) -> Dictionary:
	return live.actors.get(Foes.key(q.id,i),{})

func field_pair():
	var site:=S.pos(q.target)
	w.player.position=site+Vector3(0,.85,2)
	live.writs.field.sync(live,q,site)
	var bell:=actor(0)
	var wisp:=actor(1)
	assert(bell.kind=='bell_revenant' and wisp.kind=='wicker_wisp')
	print('CHARTER_AMBUSH ',site,' ',bell.home,' + ',wisp.home)
	if DisplayServer.get_name()!='headless':
		var prior:Vector3=w.player.position
		w.player.position=site+Vector3(2.35,.90,6.8)
		for i in 360:
			if w.boot_fill_done: break
			await physics_frame
		w.player.get_node('Camera3D').look_at(site+Vector3(2.35,1.05,0))
		await capture('beast_meadow')
		w.player.position=prior
	var hp:int=live.health
	var warnings:={}
	for frame in 450:
		live._physics_process(1.0/60)
		for a in [bell,wisp]:
			if a.has('tell') and not a.tell.released: warnings[a.kind]=true
		if frame<172: assert(live.health==hp)
		assert(not (bell.has('tell') and wisp.has('tell')))
		if warnings.size()==2 and live.health<hp: break
	print('CHARTER_LIVE ',warnings,' hp=',hp,' -> ',live.health)
	assert(warnings.size()==2 and live.health<hp)
	live.writs.field.sync(live,q,site+Vector3.RIGHT*40)
	assert(actor(0).is_empty() and actor(1).is_empty())
	assert(q.slain==[false,false] and not bell.has('tell') and not wisp.has('tell'))
	await process_frame
	live.writs.field.sync(live,q,site)
	assert(actor(0).hp==actor(0).max_hp and actor(1).hp==actor(1).max_hp)
	return true

func settle_fight():
	var xp:int=live.xp
	var gold:int=w._inventory.gold
	var packs:int=w._inventory.packs.size()
	var bell:=actor(0)
	var site:=S.pos(q.target)
	reset_probe()
	w._inventory.set_creative(true)
	live.player_hit(bell,999,204)
	w._inventory.set_creative(false)
	assert(bell.hp==bell.max_hp and not bell.has('guard_assist'))
	live.Life.guard_hit(live,bell,999)
	assert(bell.hp==1 and q.slain==[false,false])
	assert(cues.has('dark_knight.hurt.ogg'))
	live.player_hit(bell,1,204)
	assert(actor(0).is_empty() and q.slain==[true,false] and q.stage==2)
	assert(cues.get('dark_knight.death.ogg')==1)
	assert(live.xp==xp and w._inventory.gold==gold and w._inventory.packs.size()==packs)
	assert(not live.state.has('dead/'+bell.key))
	assert(live.try_save() and w._save_player())
	await reboot()
	live.set_physics_process(false)
	live.field.child_entered_tree.connect(record)
	q=live.writs.active(live)[q.id]
	assert(q.stage==2 and q.slain==[true,false] and q.tier==3)
	live.writs.field.sync(live,q,site)
	assert(actor(0).is_empty() and actor(1).kind=='wicker_wisp')
	var wisp:=actor(1)
	w.player.set_physics_process(false)
	w.player.position=wisp.home+Vector3(0,.84,2.1)
	reset_probe()
	# Draw blood with the active blade. A subsequent allied kill counts once,
	# even when it interrupts a cast. No individual monster pays out.
	w._inventory.select_slot(4)
	var cam:Camera3D=w.player.get_node('Camera3D')
	cam.look_at(live.body_bounds(wisp).get_center())
	assert(live.strike(cam,4,true) and wisp.guard_assist)
	assert(windup(wisp))
	var warning=wisp.tell
	live.Life.guard_hit(live,wisp,1)
	assert(cues.has('ghost.hurt.ogg'))
	live.Life.guard_hit(live,wisp,999)
	assert(warning.is_queued_for_deletion() and not wisp.has('tell'))
	assert(cues.get('ghost.death.ogg')==1 and not cues.has('magic.grove.ogg'))
	assert(q.stage==3 and q.slain==[true,true] and actor(1).is_empty())
	live.player_hit(wisp,999,204)
	assert(live.xp==xp and w._inventory.gold==gold and w._inventory.packs.size()==packs)
	await create_timer(.55).timeout
	assert(absf(wisp.node.rotation.z)>1.4)
	print('CHARTER_DEATH ',q.slain,' xp=',live.xp,' gold=',gold,' ',cues)
	w.player.position=site+Vector3(0,.85,1.5)
	live.writs.field.hint(live,site,true)
	assert(q.stage==4)
	var key:=TOWN+'court/king'
	var source:={key=key,town=TOWN,node=live.actors[key].node,royal=true}
	w.player.position=source.node.position+Vector3(0,.85,-1.75)
	var receipt:String=live.writs.deliver(live,source,q)
	print('CHARTER_RECEIPT ',receipt)
	assert(w._inventory.gold==gold+live.writs.BOOK.fires.gold and live.xp!=xp)
	assert('Already' in live.writs.deliver(live,source,q))
	assert(w._inventory.gold==gold+live.writs.BOOK.fires.gold)
	return true

func run():
	assert(await setup_field())
	q.tier=3
	assert(live.writs.field.prepare(live,q,'signal'))
	q.beat=q.code.size()
	q.target=q.route[1].duplicate()
	assert(live.writs.valid(q))
	assert(await field_pair())
	set_meta('audio_probe',true)
	live.field.child_entered_tree.connect(record)
	assert(await settle_fight())
	remove_meta('audio_probe')
	assert(live.writs.paid(live,q.id))
	await create_timer(.6).timeout
	await stop_world()
	print('CHARTER_BEASTS_FIELD_OK')
	quit()
