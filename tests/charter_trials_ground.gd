extends 'res://tests/charter_trials.gd'
## The device is not a terrain edit. A player build wins, even on the rune
## square. Journal, field and magic events must move together.
func run():
	await boot()
	var q:=assign('trial3b',3)
	if q.is_empty(): return
	var field=live.writs.field
	live.state.conjuration={joined=true,level=1}
	assert(live.arcana.learn(live,'ward'))
	var first:=S.pos(q.target)
	await reach(first,1.1,'Sanctuary')
	w.player.position+=Vector3.RIGHT*6
	assert(live.arcana.cast(live,'ward'))
	assert(q.stage==0)
	live.arcana.tick(live,18)
	await approach(first,1.1)
	var wall:=Vector3i(first.floor())+Vector3i.UP
	w.edit_block(wall.x,wall.y,wall.z,B.STONE)
	assert(prompt()=='' and live.arcana.cast(live,'ward'))
	assert(q.stage==0,'Sanctuary cannot consecrate a buried prism')
	w.edit_block(wall.x,wall.y,wall.z,B.AIR)
	live.arcana.tick(live,18)
	w._inventory.set_creative(true)
	assert('Survival' in prompt() and live.arcana.cast(live,'ward') and q.stage==0)
	w._inventory.set_creative(false)
	live.arcana.tick(live,18)
	await press(Bindings.key('ward'))
	assert(q.stage==1)
	var arena:=S.pos(q.target)
	await reach(arena,1.1,'south')
	await use_action()
	assert(q.beat==1)
	var previous:Array=q.route[0].duplicate()
	var blocked:=Vector3i(arena.floor())+Vector3i.RIGHT
	w.edit_block(blocked.x,blocked.y,blocked.z,B.STONE)
	live.clock+=1.5
	field.sync(live,q,w.player.position-Vector3.UP*.85)
	assert(q.route[0]==previous and S.pos(q.target)!=arena and q.target==q.route[1])
	assert(q.beat==1 and q.stage==1 and field.valid(q,'trial'))
	assert(w.get_block_world(blocked.x,blocked.y,blocked.z)==B.STONE)
	assert(live.save_store.read(live.path).writs[q.id].target==q.target)
	var replacement:=S.pos(q.target)
	await reach(replacement,1.2,'east')
	for key in ['beat','tier','target','stage','slain','route']:
		var malformed:Dictionary=q.duplicate(true)
		match key:
			'beat': malformed.beat=1.25
			'tier': malformed.tier=0
			'target': malformed.target=previous
			'stage': malformed.stage=3
			'slain': malformed.slain=[true,false]
			'route': malformed.route[0]=malformed.route[1]
		assert(not field.valid(malformed,'trial'),key)
	for bad in ['3',true,3.5,null,INF]:
		var malformed:Dictionary=q.duplicate(true)
		malformed.tier=bad
		assert(not field.valid(malformed,'trial'))
	field.sync(live,q,replacement+Vector3.RIGHT*70)
	assert(not field.scenes.has(q.id))
	field.sync(live,q,replacement)
	assert(field.scenes.has(q.id) and q.beat==1)
	field.clear(live,q.id)
	assert(not field.scenes.has(q.id))
	# JSON decimals on a perfectly good guild desk can lose precision in a
	# Vector3 round trip. The final pin must still match the saved origin.
	q.stage=3
	q.beat=0
	q.slain=[true,true]
	q.target=q.route[0].duplicate()
	q.origin[2]+=.3
	assert(field.valid(q,'trial'))
	field.advance(live,q,S.pos(q.origin),'Return')
	assert(field.valid(q,'trial') and q.target==q.origin)
	await stop_world()
	print('CHARTER_TRIALS_GROUND_OK ',arena,' -> ',replacement)
	quit()
