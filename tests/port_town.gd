extends 'res://tests/estate_live.gd'
# A natural beach. No generated blocks are overwritten to create the port.
const BEACH:=Vector3(334.5,89,200.5)
func run():
	root.size=Vector2i(1280,720)
	w=load('res://scenes/world.tscn').instantiate()
	w.world_seed=1337
	w.save_root=folder
	w.load_radius=0
	w.spawn_valid=true
	w.spawn_point=BEACH+Vector3.UP*.86
	w.mesh_radius_blocks=86
	root.add_child(w)
	current_scene=w
	w._time=.5
	w._cycle_on=false
	live=w._living
	for frame in 1100:
		await physics_frame
		if w._inv_loaded and not w.player_held_by_stream and w._col_q.is_empty() and w._col_inflight.is_empty() and w._col_ready.is_empty(): break
	for frame in 65: await physics_frame
	var ports=live.get('ports')
	if ports==null or ports.active.is_empty():
		print('PORT_MISSING player=',w.player.position,' cols=',w._cols.size())
		quit(1)
		return
	var port=ports.active[Vector2i(1,0)]
	assert(port.vendors.size()==2 and port.houses.doors.size()>=2)
	assert(port.base==BEACH)
	assert(live.wayfinder.book.places.has(port.key))
	print('PORT_FOUND ',port.title,' ',port.base)
	await visit(port)
	quit()

func visit(port):
	var pier=port.houses
	var player=w.player
	player.set_physics_process(false)
	var yaw:float=pier.rotation.y
	player.rotation.y=yaw
	player.view_yaw=yaw
	w._inventory.draw_equipped()
	player.camera().look_at(pier.to_global(Vector3(0,1.7,-10)))
	await capture('quay')
	for i in 420:
		await physics_frame
		if pier.to_local(player.position).z<=-11:break
		player.move_and_turn(1.0/60,Vector2(0,1),yaw,-.12)
	print('PORT_WALK ',pier.to_local(player.position))
	assert(pier.to_local(player.position).z<=-11 and player.is_on_floor())
	var narrow:Vector3=pier.to_global(Vector3(3.14,-.32,-4.55))
	var boat=live.rowboat
	var perpendicular:=yaw+PI*.5
	assert(boat._clear(narrow,perpendicular))
	var guarded:=true
	for seller in port.vendors:
		var node:Node3D=seller.node
		player.position=node.global_position-node.global_basis.z-Vector3.UP*1.3
		player.camera().look_at(node.global_position+Vector3.UP*1.18)
		var below:String=live.ports.hint(live,false)
		print('PORT_BELOW ',seller.kind,' offer=',below)
		if not below.is_empty(): guarded=false
		player.position=node.global_position+node.global_basis.z*2.4+Vector3.UP*.86
		player.camera().look_at(node.global_position+Vector3.UP*1.25)
		await physics_frame
		var offer:String=live.interact(player.position-Vector3.UP*.85,false)
		print('PORT_TRADE ',offer)
		if seller.kind=='merchant': await capture('trader')
		assert('Trade' in offer)
		w._inventory.set_creative(false)
		w._inventory.gold=10000
		await press(Bindings.key('interact'))
		var panel=live.get_node('PierMarket')
		assert(paused and panel.active)
		var id:int=panel.selected
		var count:int=w._inventory.count_of(id)
		var tmp:String=w._inventory._path()+'.tmp'
		var before:Dictionary=w._inventory.shops[seller.key].duplicate(true)
		assert(DirAccess.make_dir_absolute(tmp)==OK)
		panel.transact()
		assert(DirAccess.remove_absolute(tmp)==OK)
		print('PORT_WRITE_FAILURE ',panel.feedback,' gold=',w._inventory.gold)
		if w._inventory.gold!=10000 or w._inventory.count_of(id)!=count or w._inventory.shops[seller.key]!=before or not 'save' in panel.feedback: guarded=false
		panel.transact()
		assert(w._inventory.gold<10000 and w._inventory.count_of(id)>count)
		var paid:int=w._inventory.gold
		assert(live.economy.trade(live,seller.key,seller.kind,id,false,1)=='')
		assert(w._inventory.gold>paid and w._inventory.count_of(id)==count)
		await press(KEY_ESCAPE)
	assert(guarded)
	player.position=pier.to_global(Vector3(.8,.86,-15.5))
	player.camera().look_at(port.berth+Vector3.UP*2.6)
	var fleet=live.sea_fleet
	var ship
	var wait:=0.0
	var start:=Vector3.INF
	for i in 1000:
		fleet.tick(live,player.position-Vector3.UP*.85,.1)
		if not ship:
			for other in fleet.ships:
				if other.get('berth')==port.berth:
					ship=other
					start=ship.start
					break
		if not ship: continue
		assert(ship.visible)
		if ship.position.distance_to(port.berth)<.3 and ship.power==0:
			if wait==0:
				print('PORT_MOORED ',ship.name,' from=',start,' berth=',ship.position)
				assert(start.distance_to(port.berth)>20 and not ship.foam.visible and ship.moorings.visible)
				await capture('moored')
			wait+=.1
		if wait>0 and ship.position.distance_to(port.berth)>12: break
	assert(wait>=7 and ship.power>0 and ship.position.distance_to(port.berth)>12)
	assert(not ship.moorings.visible)
	var departed:Vector3=ship.position
	# An obstruction just outside the charted route mustn't close the berth.
	var reef:=Vector3i((port.berth+port.heading*38).floor())
	w.edit_block(reef.x,95,reef.z,B.STONE)
	player.camera().look_at(port.berth+port.heading*30)
	var returned:=false
	for i in 600:
		fleet.tick(live,player.position-Vector3.UP*.85,.1)
		for other in fleet.ships:
			if other!=ship and other.berth==port.berth and other.dwell>0: returned=true
		if returned: break
	print('PORT_QUEUE second=',returned,' watched=',ship.visible,' travel=',ship.travel)
	var queue_ok:bool=returned and ship.visible and ship.obstructed
	w.edit_block(reef.x,95,reef.z,B.AIR)
	var at:Vector3=pier.to_global(Vector3(12.9,-.32,-12))
	assert(boat._clear(at,yaw))
	boat._spawn(at,yaw,true)
	boat._board(player,false)
	var pack:int=w._inventory.count_of(boat.ITEM)
	await press(Bindings.key('interact'))
	assert(not boat.mounted and not boat.hull and w._inventory.count_of(boat.ITEM)==pack+1)
	assert(absf(pier.to_local(player.position).y-.87)<.01)
	print('PORT_LAND ',pier.to_local(player.position))
	var ports=live.ports
	ports.tick(live,port.base+Vector3.UP*110,1)
	assert(ports.active.is_empty())
	# A recorded chest must prevent construction, even before its mesh mounts.
	var chest:Vector3=port.base+port.out*9
	live.decor.records['probe']=[507,chest.x,chest.y,chest.z,0]
	ports.tick(live,port.base,1)
	assert(ports.active.is_empty() and live.decor.records.probe[0]==507)
	live.decor.records.erase('probe')
	boat._spawn(narrow,perpendicular,true)
	ports.tick(live,player.position,1)
	print('PORT_CAUSEWAY restored=',not ports.active.is_empty())
	assert(ports.active.size()==1 and ports.active.values()[0].vendors[0].key==port.vendors[0].key)
	boat.hull.free()
	boat.hull=null
	# Full pack: leave the paid hull alongside instead of packing it.
	assert(w._inventory.remove(boat.ITEM))
	w._inventory.add(15,10000)
	boat._spawn(at,yaw,true)
	boat._board(player,false)
	await press(Bindings.key('interact'))
	assert(not boat.mounted and boat.hull and w._inventory.count_of(boat.ITEM)==pack)
	var landed:Vector3=player.position
	ports.tick(live,port.base+Vector3.UP*110,1)
	ports.tick(live,landed,1)
	var moored_ok:bool=not ports.active.is_empty()
	print('PORT_FULL_PACK remounted=',moored_ok)
	# Exercise the real startup hold with the far corner still streaming.
	ports.tick(live,port.base+Vector3.UP*110,1)
	live.set_physics_process(false)
	await physics_frame
	await physics_frame
	var corner:Vector3=port.base+port.out*19-port.heading*11
	var column:=Vector2i(floori(corner.x)>>4,floori(corner.z)>>4)
	var original:Dictionary=w._cols[column]
	w._cols.erase(column)
	w.player_held_by_stream=true
	w._resume_boat=true
	w._hold_pinned=false
	w._hold_tick()
	w._hold_tick()
	var held:bool=w.player_held_by_stream
	print('PORT_DELAY held=',held)
	w._cols[column]=original
	assert(moored_ok and held and queue_ok)
	for i in 60:
		await physics_frame
		if not w.player_held_by_stream: break
	assert(not w.player_held_by_stream and not ports.active.is_empty())
	live.set_physics_process(true)
	for i in 6: await physics_frame
	assert(player.is_on_floor() and player.position.distance_to(landed)<.1)
	assert(w._save_player() and live.try_save())
	w.flush_dirty()
	w.queue_free()
	await process_frame
	await process_frame
	w=load('res://scenes/world.tscn').instantiate()
	w.world_seed=1337
	w.save_root=folder
	w.load_radius=0
	w.mesh_radius_blocks=86
	root.add_child(w)
	current_scene=w
	live=w._living
	for i in 600:
		await physics_frame
		if not w.player_held_by_stream and not live.ports.active.is_empty(): break
	for i in 20: await physics_frame
	assert(w.player.is_on_floor() and w.player.position.distance_to(landed)<.1)
	assert(live.rowboat.hull and not live.rowboat.mounted and live.rowboat.hull.position.distance_to(at)<.01)
	assert(live.wayfinder.book.places.has(port.key))
	print('PORT_TOWN_OK dwell=',wait,' departed=',departed,' second_call=',returned,' reload=',w.player.position)
