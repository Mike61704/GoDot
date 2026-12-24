extends 'res://tests/writ_descent.gd'
## The prison lock is not the forger's ward. It has a far latch and a near one.
func run():
	root.size=Vector2i(1280,720)
	await boot()
	for name in ['beacons','bowyers','sealbreak','toll','ledger','fires']: w._inventory.rewards['writ/royal/'+name]=true
	w._inventory.mark_dirty()
	var q:=await open_job('witness',true)
	if q.is_empty(): return
	live.cave_encounters.ready=INF
	var bell:=S.pos(q.route[0])
	await visit(bell,1.5)
	for i in 80:
		if 'Descend' in live.interact(w.player.position-Vector3.UP*.85,false): break
		await physics_frame
	await use_action()
	assert(q.stage==1)
	print('WITNESS_ENTRY ',q.route,' length ',q.trail.size())
	var last:int=q.trail.size()-1
	var index:int=q.trail.size()/3
	marker(q,S.pos(q.trail[index+6]),'Far latch')
	for i in range(2,index): await safe_step(q,i)
	await use_action()
	assert(q.stage==1 and q.latch==0 and 'far' in live.message)
	for i in range(index,index+6): await safe_step(q,i)
	await use_action()
	assert(q.stage==1 and q.latch==1)
	q=await checkpoint(q)
	assert(q.latch==1)
	marker(q,S.pos(q.trail[index]),'Near latch')
	for i in range(index+4,index,-1): await safe_step(q,i)
	await use_action()
	assert(q.stage==2 and q.latch==2 and q.ward==0)
	marker(q,S.pos(q.trail.back()),'Kit')
	for i in range(index+2,last-1): await safe_step(q,i)
	await look(S.pos(q.trail.back()),-.26)
	await capture('kit')
	await use_action()
	assert(q.stage==3 and q.cursor==0)
	var probe:=q.duplicate(true)
	probe.stage=4
	assert(not live.writs.valid(probe))
	for i in range(1,last+1):
		await safe_step(q,last-i)
		for j in 70:
			if q.cursor>=i: break
			await physics_frame
		assert(q.cursor>=i)
	await use_action()
	assert(q.stage==4 and 'Kit' in live.message)
	marker(q,king,'King')
	await approach(king,-1.75)
	for i in 100:
		if 'King' in live.interact(w.player.position-Vector3.UP*.85,false): break
		await physics_frame
	await turn_in(q)
	await reboot()
	assert(live.writs.paid(live,q.id) and live.state.writs.is_empty())
	await stop_world()
	print('WRIT_WITNESS_OK steps=',walked)
	quit()
