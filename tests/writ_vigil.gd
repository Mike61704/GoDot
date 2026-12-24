extends 'res://tests/writ_ledger.gd'

func place(id:int,at:Vector3):
	var inv:PlayerInventory=w._inventory
	var slots:=inv.snapshot_slots()
	for i in slots.size():
		if slots[i].get('id')!=id: continue
		var tmp:=slots[0]
		slots[0]=slots[i]
		slots[i]=tmp
		break
	inv.restore_slots(slots)
	inv.select_slot(0)
	assert(inv.selected_id()==id)
	var before:=inv.count_of(id)
	var camera:Camera3D=w.player.get_node('Camera3D')
	var toward:Vector3=at-camera.global_position
	w.player.view_pitch=asin(toward.normalized().y)
	w.player.view_yaw=atan2(-toward.x,-toward.z)
	for i in 5: await physics_frame
	if w.player.touch_mode: await zone('use')
	else:
		for down in [true,false]:
			var event:=InputEventMouseButton.new()
			event.button_index=MOUSE_BUTTON_RIGHT
			event.pressed=down
			root.push_input(event,true)
			await process_frame
	for i in 4: await physics_frame
	assert(inv.count_of(id)==before-1)

func run():
	root.size=Vector2i(1280,720)
	await boot()
	var q:=await open_job('vigil')
	if q.is_empty(): return
	var grove:=S.pos(q.route[0])
	var peg:=S.pos(q.route[1])
	w._inventory.add(B.SAPLING,1)
	w._inventory.add(116,1)
	await reach(grove,1.68,'sapling')
	await use_action()
	assert(q.stage==0)
	await place(B.SAPLING,grove)
	assert(q.stage==0)
	await capture('sapling')
	# A player can return after the young tree has become solid. Do not
	# require them to chop it down just to name it.
	await approach(grove,4.5)
	w._tick_garden(10000.0)
	var trunk:=Vector3i(grove.floor())
	assert(w.get_block_world(trunk.x,trunk.y,trunk.z)==B.LOG)
	await reach(grove,1.68,'Name the tree')
	await use_action()
	marker(q,peg,'Torch')
	assert(q.stage==1)
	await reach(peg,1.68,'torch')
	await place(116,peg)
	assert(w._torch_cells.has(Vector3i(peg.floor())))
	assert(w._save_player() and live.try_save())
	await reboot()
	q=live.state.writs[q.id]
	assert(q.stage==1 and w._torch_cells.has(Vector3i(peg.floor())))
	await reach(peg,1.68,'dedicate')
	w.player.view_pitch=-.55
	await capture('vigil')
	await use_action()
	assert(q.stage==2)
	await reach(board,2.1,'notice board')
	await turn_in(q)
	var bait:=await open_job('tithe')
	await reach(S.pos(bait.route[0]),1.3,'decoy')
	await use_action()
	var flag:=S.pos(bait.route[1])
	await reach(flag,1.3,'bait')
	await use_action()
	var enemies:Array=live.actors.values().filter(func(a): return a.get('writ')==bait.id)
	assert(enemies.size()==2 and bait.stage==2)
	live.player_hit(enemies[1],999)
	assert(bait.stage==2 and bait.slain.count(true)==1)
	var survivor:int=enemies[0].slot
	await reboot()
	bait=live.state.writs[bait.id]
	await reach(flag,1.3,'ambush')
	# Distant props stream at 65 m; actors enter on the next near scan.
	# A player arriving from the board can see the flag before that scan.
	var start:float=live.clock
	for i in 45:
		enemies=live.actors.values().filter(func(a): return a.get('writ')==bait.id)
		if not enemies.is_empty(): break
		await physics_frame
	print('TITHE_RETURN seconds=',live.clock-start,' actors=',enemies.size(),' slain=',bait.slain)
	assert(enemies.size()==1 and enemies[0].slot==survivor and bait.stage==2)
	live.player_hit(enemies[0],999)
	await use_action()
	assert(bait.stage==4)
	await reach(board,2.1,'notice board')
	await turn_in(bait)
	await stop_world()
	print('WRIT_VIGIL_OK')
	quit()
