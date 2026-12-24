extends 'res://tests/charter_trials.gd'
## The credited pair must outlive neither the scene nor its owning contract.
const Foes=preload('res://scripts/writ_foes.gd')

func run():
	root.size=Vector2i(1280,720)
	await boot()
	var q:=assign('trial3a',3)
	if q.is_empty(): return
	var other:=assign('trial0a',0)
	var field=live.writs.field
	for a in q.route:
		for b in other.route: assert(S.pos(a).distance_to(S.pos(b))>=6)
	assert(q.slain==[false,false])
	live.state.conjuration={joined=true,level=1}
	for key in ['armor','fire','frost']: assert(live.arcana.learn(live,key))
	var start:=S.pos(q.target)
	await reach(start,1.1,'Bound Armor')
	await press(Bindings.key('armor'))
	assert(q.stage==1 and q.target==q.route[1])
	var arena:=S.pos(q.target)
	await reach(arena,1.1,'west')
	await proof('weave',1.4,-.52)
	await press(Bindings.key('fire'))
	assert(q.stage==1 and q.beat==0 and other.stage==0)
	live.arcana.tick(live,5)
	live.mana=100
	await face_west(arena)
	await press(Bindings.key('fire'))
	assert(q.beat==1 and q.stage==1 and other.stage==0)
	var saved=live.save_store.read(live.path).writs[q.id]
	assert(saved.beat==1 and field.valid(saved,'trial'))
	await cross_tiles(arena)
	await press(Bindings.key('frost'))
	assert(q.stage==2 and field.valid(q,'trial'))
	var one:Dictionary=live.actors[Foes.key(q.id,0)]
	var two:Dictionary=live.actors[Foes.key(q.id,1)]
	assert(one.attack>live.clock and two.stagger_until>live.clock)
	assert(one.no_reward and two.no_reward)
	print('TRIAL_DANGER ',one.kind,' ',two.kind,' ',arena)
	assert(one.kind=='bell_revenant' and two.kind=='wicker_wisp')
	live.Life.guard_hit(live,one,999)
	assert(q.slain==[false,false] and one.hp>0)
	live.player_hit(one,999)
	assert(q.slain==[true,false] and q.stage==2)
	var gold:int=w._inventory.gold
	live.hurt_until=0
	live.damage(999,'Trial')
	assert(live.health==live.max_health and w.player.position.distance_to(arena)>5)
	saved=live.save_store.read(live.path).writs[q.id]
	assert(saved.slain==[true,false] and field.valid(saved,'trial'))
	field.clear(live,q.id)
	assert(not live.actors.has(two.key))
	await reboot()
	field=live.writs.field

	q=live.writs.active(live)[saved.id]
	assert(q.stage==2 and q.slain==[true,false])
	await reach(arena,1.1,'Recover belongings')
	await use_action()
	await reach(arena,1.1,'1 / 2')
	assert(not live.actors.has(one.key) and live.actors.has(two.key))
	live.player_hit(two,999)
	assert(q.stage==2)
	var replacement:Dictionary=live.actors[two.key]
	live.player_hit(replacement,1)
	live.Life.guard_hit(live,replacement,999)
	assert(q.slain==[true,true] and q.stage==3 and q.target==q.route[0])
	assert(w._inventory.gold==gold and field.valid(q,'trial'))
	await reach(start,1.1,'Focus')
	await focus(q)
	assert(q.stage==4 and not field.pending(q) and S.pos(q.target)==S.pos(q.origin))
	assert(not field.scenes.has(q.id))
	await reach(S.pos(q.origin),0,'Archmage')
	var source:Dictionary=live.writs.Issuers.guild(live)
	var inv:PlayerInventory=w._inventory
	assert(not inv.has(665,1))
	assert(live.writs.deliver(live,source,q).begins_with('Received'))
	assert(inv.has(665,1) and inv.gold==gold+live.writs.BOOK[q.kind].gold)
	assert(live.writs.deliver(live,source,q).begins_with('Already'))
	await reboot()
	assert(w._inventory.has(665,1) and live.writs.paid(live,q.id) and not live.writs.active(live).has(q.id))
	await stop_world()
	print('CHARTER_TRIALS_LATE_OK')
	quit()

func cross_tiles(at:Vector3):
	var player=w.player
	player.set_physics_process(false)
	for i in 72:
		await physics_frame
		if player.position.x>=at.x+1.0: break
		player.move_and_turn(1.0/60,Vector2.RIGHT,0,-.32,false)
	player.set_physics_process(true)
	for i in 3: await physics_frame
	print('TRIAL_CROSS ',player.position-at)
	assert(player.is_on_floor() and (player.position-at-Vector3.UP*.85).distance_to(Vector3.RIGHT)<.65)

func face_west(at:Vector3):
	w.player.position=at+Vector3.LEFT*1.2+Vector3.UP*.86
	w.player.velocity=Vector3.ZERO
	w.player.view_yaw=-PI*.5
	w.player.view_pitch=-.3
	for i in 3: await physics_frame
