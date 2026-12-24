extends 'res://tests/writ_hollow.gd'
## Keep a way back after death, failed crossings and withdrawal underground.

func run():
	root.size=Vector2i(1280,720)
	await boot()
	for kind in ['beacons','bowyers','sealbreak']: w._inventory.rewards['writ/royal/'+kind]=true
	w._inventory.mark_dirty()
	var q:=await open_job('toll',true)
	if q.is_empty(): return
	var upper:=S.pos(q.route[0])
	var lower:=S.pos(q.route[1])
	var c:=Vector3i(lower.floor())
	var sealed:=[]
	for side in [Vector3i.ZERO,Vector3i.RIGHT,Vector3i.LEFT,Vector3i.FORWARD,Vector3i.BACK]:
		var here:Vector3i=c+side
		if w.get_block_world(here.x,here.y,here.z)==B.AIR:
			sealed.append(here)
			w.edit_block(here.x,here.y,here.z,B.STONE)
	await visit(upper,1.6)
	for i in 30: await physics_frame
	var h=live.writs.field.hollows
	assert('Descend' in live.interact(w.player.position-Vector3.UP*.85,false))
	await use_action()
	assert(q.stage==0 and 'blocked' in live.message and w.player.position.y>upper.y)
	for here in sealed:
		assert(w.get_block_world(here.x,here.y,here.z)==B.STONE)
		w.edit_block(here.x,here.y,here.z,B.AIR)
	w._inventory.set_creative(true)
	await use_action()
	assert(q.stage==0)
	w._inventory.set_creative(false)
	for i in 45: await physics_frame
	set_meta('audio_probe',true)
	# The town clock has its own minute-long cooldown. It must not mute us.
	var town:int=Time.get_ticks_msec()+60000
	live.Audio.deadlines['village.bell']=town
	live.Audio.deadlines.erase('writ.hollow_bell')
	await arrive(q)
	assert(live.Audio.deadlines['village.bell']==town)
	if not live.Audio.deadlines.has('writ.hollow_bell'):
		print('HOLLOW_MUTED_BY_CLOCK')
		quit(1)
		return
	var first:float=live.Audio.deadlines['writ.hollow_bell']
	await use_action()
	assert(live.Audio.deadlines['writ.hollow_bell']==first and w.player.position.y<upper.y-10)
	remove_meta('audio_probe')
	# The recovery pack must still be more important than ringing the bell.
	var down:Vector3=w.player.position
	live.hurt_until=0
	live.damage(9999,'Hollow test')
	assert(q.stage==1 and w.player.position.distance_to(down)>10 and w._inventory.packs.size()==1)
	marker(q,upper,'Bell')
	await visit(upper,1.6)
	for i in 70: await physics_frame
	await use_action()
	var feet:Vector3=w.player.position-Vector3.UP*.85
	assert(feet.distance_to(lower)<2 and 'Recover belongings' in live.interact(feet,false))
	await use_action()
	assert(w._inventory.packs.is_empty() and q.stage==1)
	# Falling with the unsealed die cannot substitute for the walk back.
	await visit(h.stop(q),0)
	await use_action()
	await visit(S.pos(q.trail.back()),0)
	await use_action()
	assert(q.stage==3 and q.ward==1)
	live.hurt_until=0
	live.damage(9999,'Hollow test')
	if q.stage!=2 or q.target!=q.trail.back():
		print('HOLLOW_DEATH_SHORTCUT ',q.stage,' ',q.target)
		quit(1)
		return
	assert(q.ward==1 and w._inventory.packs.size()==1)
	assert(live.save_store.read(live.path).writs[q.id].stage==2)
	await visit(upper,1.6)
	for i in 70: await physics_frame
	await use_action()
	assert(q.stage==2 and w.player.position.distance_to(lower)<2)
	marker(q,S.pos(q.trail.back()),'Press')
	assert('withdrawn' in live.writs.abandon(live,q))
	assert(not h.caves.has(q.id) and not live.writs.paid(live,q.id))
	await reboot()
	for i in 25: await physics_frame
	var pins:=[]
	live.writs.markers(live,pins)
	if not pins.any(func(pin): return pin.id.begins_with('bell/') and pin.pos==Vector2(lower.x,lower.z)):
		print('HOLLOW_NO_RETURN_MARKER ',pins)
		quit(1)
		return
	await use_action()
	assert(w.player.position.distance_to(upper)<2 and not live.writs.paid(live,q.id))
	await stop_world()
	print('WRIT_BELL_OK blocked creative audio cooldown death recovery withdrawal reload return')
	quit()
