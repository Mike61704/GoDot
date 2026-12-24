extends 'res://tests/writ_hollow.gd'
## Synthetic legacy-header region with the original bell site occupied by a
## saved build. Exercise disk boot, no vault plan, actual bell and eviction.
const CELL=Vector2i.ZERO
const EDIT=Vector3i(78,95,164)

func run():
	root.size=Vector2i(1280,720)
	var path:=RegionIO.region_path(folder,1337,0,0)
	var rd:=WorldGen.generate_region(1337,0,0)
	rd.sites53=false
	rd.mine_generated=false
	rd.blocks[(EDIT.z<<16)+(EDIT.x<<8)+EDIT.y]=B.PLANKS
	rd.heightmap[EDIT.x+(EDIT.z<<8)]=EDIT.y
	var before:=hash(rd.blocks)
	assert(RegionIO.save_region(path,rd)==OK)
	await boot()
	assert(not w.regions[CELL].sites53 and w.get_block_world(EDIT.x,EDIT.y,EDIT.z)==B.PLANKS)
	for kind in ['beacons','bowyers','sealbreak']: w._inventory.rewards['writ/royal/'+kind]=true
	w._inventory.mark_dirty()
	var q:=await open_job('toll',true)
	if q.is_empty(): return
	var top:=S.pos(q.route[0])
	assert(Vector3i(top.floor())!=EDIT)
	print('HOLLOW_OLD ',q.route,' saved edit ',EDIT)
	await arrive(q)
	var service=live.writs.field.hollows
	var end:=S.pos(q.trail.back())
	await visit(end,0)
	await use_action()
	assert(q.stage==1 and q.ward==0)
	var amber:Vector3=service.stop(q)
	await visit(amber,0)
	var old:String=live.path
	live.path=''
	await use_action()
	live.path=old
	assert(q.stage==1 and q.ward==0)
	await use_action()
	assert(q.stage==2 and q.ward==1 and service.caves[q.id].echo.faults.is_empty())
	await visit(end,0)
	await use_action()
	assert(q.stage==3 and not service.caves[q.id].echo.faults.is_empty())
	var room:Node3D=service.caves[q.id].root
	# Every blue chevron should point into the next walkable cell, even on a bend.
	var arrows:=0
	for i in range(3,q.trail.size()-2,3):
		var here:=S.pos(q.trail[i])
		var next:=S.pos(q.trail[i-1])-here
		for mark in room.get_children():
			if mark.position!=here: continue
			if mark.basis.z.dot(next)<.99:
				print('HOLLOW_WRONG_TURN ',i,' at ',here,' points ',mark.basis.z,' not ',next)
				quit(1)
				return
			arrows+=1
			break
	assert(arrows>8)
	# The unprotected return has shorter warnings and hits harder. A real
	# capsule jump must clear the same release that hurts a grounded player.
	var fault:Dictionary=service.caves[q.id].echo.faults[0]
	live.state.hunger=55.0
	set_meta('audio_probe',true)
	for cue in ['magic.cast_start','magic.ember']: live.Audio.deadlines.erase(cue)
	await visit(fault.at,0)
	assert(fault.warning.visible and fault.hit>live.clock and fault.hit-live.clock<=1.05)
	assert(live.Audio.deadlines.has('magic.cast_start') and not live.Audio.deadlines.has('magic.ember'))
	var hp:int=live.health
	while fault.hit-live.clock>.21: await physics_frame
	w.player.move_and_turn(1.0/60,Vector2.ZERO,0,0,true)
	while fault.hit>0: await physics_frame
	assert(w.player.position.y-fault.at.y>1.53 and live.health==hp)
	assert(live.Audio.deadlines.has('magic.ember') and not fault.warning.visible)
	remove_meta('audio_probe')
	for i in 360:
		if live.health!=hp: break
		await physics_frame
	print('HOLLOW_JUMP_OK then grounded ',hp,' -> ',live.health)
	assert(live.health==hp-7)
	var bottom:=S.pos(q.route[1])
	# Evict the whole region before another frame. No caller has permission
	# to treat disposed nodes as extraction or rebuild over the saved edit.
	w._anchor=Vector2i(8,8)
	w._unload_far()
	assert(not w.regions.has(CELL))
	live.writs.field.next_scan=0
	live.writs.field.tick(live,end,0)
	assert(room.is_queued_for_deletion() and service.empty() and q.stage==3)
	assert(live.writs.field.hint(live,bottom,true)=='')
	w._anchor=CELL
	var disk:Dictionary=w._load_valid_region(path,CELL)
	assert(hash(disk.blocks)==before)
	w._register_region(CELL,disk,'disk')
	await reboot()
	q=live.state.writs[q.id]
	assert(q.stage==3 and q.ward==1 and live.writs.destination(q,live)==bottom)
	await visit(bottom,0)
	await use_action()
	assert(q.stage==4 and w.player.position.distance_to(top)<2)
	assert(hash(w.regions[CELL].blocks)==before)
	await stop_world()
	print('WRIT_HOLLOW_OLD_OK')
	quit()
