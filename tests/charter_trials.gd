extends 'res://tests/writ_ledger.gd'
## Field seam: the charter desk owns allocation; use the actual world, inputs,
## mana, saves, quest tracker and LivingWorld.hit from here on.


func assign(kind:String,tier:int) -> Dictionary:
	live.mage_hall.tick(live,base+live.mage_hall.LOT)
	var guild:Vector3=live.mage_hall.center(live)
	assert(guild!=Vector3.ZERO)
	var q:Dictionary={kind=kind,tier=tier,town=TOWN,stage=0,origin=S.pack(guild),channel='guild',issuer_key=TOWN+'guild/archmage',issuer='Archmage',cycle=live.writs.week(w._day)}
	q.id=live.writs.Charters.receipt(q)
	var field=live.writs.field
	if not field.END.has('trial') or not field.prepare(live,q,'trial'):
		print('TRIAL_MISSING ',kind)
		quit(1)
		return {}
	assert(live.writs.valid(q))
	# An examiner must not unleash the trial in the market or keep.
	for point in q.route:
		var local:=S.pos(point)-base
		assert(not Rect2(-45,-67,94,110).has_point(Vector2(local.x,local.z)),str([kind,local]))
	live.writs.active(live)[q.id]=q
	field.next_scan=0
	return q

func spellbook(buttons:Array):
	if w.player.touch_mode: await zone('grimoire')
	else: await press(Bindings.key('grimoire'))
	assert(paused and live.has_node('Grimoire'))
	for button in buttons:
		var card:Control=live.get_node('Grimoire').card
		if w.player.touch_mode and button=='Close': await zone('back')
		elif w.player.touch_mode: await tap(card.get_node(button))
		else: await click(card.get_node(button))
	await process_frame
	assert(not paused)

func proof(tag:String,dz:float,pitch:float):
	if DisplayServer.get_name()=='headless': return
	var start:Vector3=w.player.position
	var look:float=w.player.view_pitch
	w.player.position+=Vector3.BACK*dz
	w.player.view_pitch=pitch
	for i in 45: await physics_frame
	if tag!='lit': live.until=0
	await capture(tag)
	w.player.position=start
	w.player.velocity=Vector3.ZERO
	w.player.view_pitch=look
	for i in 2: await physics_frame

func first_light():
	var q:=assign('trial0a',0)
	if q.is_empty(): return
	var field=live.writs.field
	var prism:=S.pos(q.route[0])
	assert(prism.distance_to(S.pos(q.origin))>30 and live.writs.destination(q,live)==prism)
	assert('Flame Fan' in field.objective(q,live) and 'Grimoire' in field.clue(q))
	await reach(prism,1.3,'Flame Fan')
	live.state.conjuration={joined=true,level=1}
	await press(Bindings.key('fire'))
	assert(q.stage==0 and 'Learn' in live.message)
	await spellbook(['Elements','Learn','Close'])
	assert(live.arcana.rank(live,'fire')==1)
	await proof('prism',.85,-.35)
	live.regen_delay=3
	live.mana=23
	await press(Bindings.key('fire'))
	assert(q.stage==0 and live.mana<24)
	live.mana=24
	w.player.view_yaw=PI
	await physics_frame
	await process_frame
	await press(Bindings.key('fire'))
	assert('Face the prism' in live.message)
	assert(q.stage==0 and live.mana==0)
	live.arcana.tick(live,5)
	live.mana=24
	await approach(prism,1.3)
	await spellbook(['Elements','Cast'])
	assert(q.stage==1 and live.mana==0 and field.valid(q,'trial'))
	await press(Bindings.key('fire'))
	assert(q.stage==1)
	var saved=live.save_store.read(live.path).writs[q.id]
	assert(saved.stage==1 and field.valid(saved,'trial'))
	print('TRIAL_FIRST_LIGHT ',prism,' ',live.message)
	# Read from disk, not the original Dictionary. In this isolated field
	# fixture the desk's catalog is not installed in Writs.resume yet.
	live.writs.active(live)[q.id]=saved
	q=saved
	await proof('spark',.95,-.25)
	await catch_spark(q)
	assert(q.stage==2 and q.target==q.route[1])
	var lamp:=S.pos(q.target)
	await reach(lamp,1.1,'Focus')
	await use_action()
	await approach(lamp,-1.1)
	assert('broken' in live.message and q.stage==2)
	await use_action()
	assert(field.scenes[q.id].has_meta('focus'))
	live.hurt_until=0
	live.damage(1,'Interruption')
	await physics_frame
	await physics_frame
	assert(q.stage==2 and not field.scenes[q.id].has_meta('focus'))
	await focus(q)
	assert(q.stage==3)
	var lamp_scene:Node3D=field.scenes[q.id]
	for child in lamp_scene.get_children():
		assert(not child is OmniLight3D,'The watch lamp is already burning before the wick is lit')
	await proof('lamp',-.95,-.38)
	var path:String=live.path
	live.path=''
	await use_action()
	live.path=path
	assert(q.stage==3 and field.pending(q) and not live.has_node('TrialAfterglow'))
	await use_action()
	assert(live.has_node('TrialAfterglow'))
	await proof('lit',-.95,-.38)
	assert(q.stage==4 and not field.pending(q) and not field.scenes.has(q.id))
	assert(field.valid(q,'trial') and live.writs.destination(q,live)==S.pos(q.origin))
	await reach(S.pos(q.target),0,'Archmage')
	print('TRIAL_RETURN ',q.id,' ',q.target)
	return true

func prompt() -> String:
	return live.writs.field.hint(live,w.player.position-Vector3.UP*.85,false)

func catch_spark(q:Dictionary):
	var old:int=q.stage
	for phase in ['Wait','Catch now']:
		for i in 240:
			if phase in prompt(): break
			await physics_frame
		assert(phase in prompt(),prompt())
		await use_action()
		assert(q.stage==old+(1 if phase=='Catch now' else 0))

func focus(q:Dictionary):
	var old:int=q.stage
	await use_action()
	for i in 220:
		if q.stage!=old: break
		await physics_frame
	assert(q.stage==old+1)

func run():
	root.size=Vector2i(1280,720)
	await boot()
	if not await first_light():
		quit(1)
		return
	await stop_world()
	print('CHARTER_TRIALS_OK')
	quit()
