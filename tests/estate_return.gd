extends 'res://tests/estate_bed.gd'
# Place real props, then unload the town independently of the region.
var keys:Array[String]=[]
var hall:Dictionary
var cottage:Dictionary
var original:Array

func fittings(lot:Dictionary) -> Array:
	var village=live.homes[TOWN]
	var ward=village.get_node('CrownWards')
	var center:Vector3=lot.door-Vector3.BACK*signf(lot.door.z-lot.bed.z)*(2 if '/yard/' in lot.id else 5)
	var result=[]
	for child in ward.get_children():
		var offset:Vector3=child.global_position-center
		if absf(offset.x)>6 or absf(offset.z)>6.5: continue
		result.append([child.get_class(),child.transform,child.find_children('*','CollisionShape3D',true,false).size()])
	return result

func furnish(lot:Dictionary,items:Array):
	var inv=w._inventory
	var yard:bool='/yard/' in lot.id
	var center:Vector3=lot.door-Vector3.BACK*signf(lot.door.z-lot.bed.z)*(2 if yard else 5)
	w.player.position=lot.bed+Vector3.UP*.86
	w.player.velocity=Vector3.ZERO
	for i in 6: await physics_frame
	inv.set_creative(true)
	for id in items:
		var placed:=false
		for delta in [Vector3i(1,0,1),Vector3i(1,0,-1),Vector3i(2,0,2)]:
			var cell:Vector3i=Vector3i(center.floor())+delta
			if not live.decor.place(id,cell,Vector3.FORWARD,lot.bed): continue
			keys.append(str(cell))
			print('ESTATE_PLACE ',id,' ',cell)
			placed=true
			break
		assert(placed,'No usable position for '+str(id))
	inv.set_creative(false)

func intact() -> bool:
	var village=live.homes[TOWN]
	for i in 2:
		var lot:Dictionary=[hall,cottage][i]
		var parts:=fittings(lot)
		print('ESTATE_RETURN ',lot.title,' fittings=',parts.size(),' original=',original[i].size(),' door=',not village.nearby(lot.door).is_empty())
		if parts.is_empty() or parts!=original[i] or village.nearby(lot.door).is_empty(): return false
		if not village.get_meta('ward_beds').has(lot.id): return false
	for key in keys:
		if not live.decor.records.has(key): return false
	var inv=w._inventory
	return inv.storage[keys[0]][0].count==7 and inv.storage[keys[1]][0].count==3 and inv.kilns[keys[2]].output==301

func run():
	await boot()
	desk=live.actors[POST].node.position
	await approach(desk,-1.8)
	lots=live.estates.source.call(live,TOWN)
	hall=lots.front()
	cottage=lots.filter(func(l):return '/yard/' in l.id).front()
	var inv=w._inventory
	inv.gold=PRICE[hall.size]+PRICE[cottage.size]
	for lot in [hall,cottage]:
		assert(live.estates.buy(live,live.actors[POST],lot)=='')
		original.append(fittings(lot))
	await furnish(hall,[507,507,505])
	await furnish(cottage,[507])
	assert(keys.size()==4)
	inv.storage[keys[0]]=[{id=15,count=7}]
	inv.storage[keys[1]]=[{id=15,count=3}]
	inv.add(6,2)
	assert(preload('res://scripts/kiln.gd').start(live,keys[2],6,6)=='')
	assert(w._save_player() and live.try_save())
	assert(intact())
	live.set_physics_process(false)
	live.populate(base+Vector3.RIGHT*180)
	await process_frame
	assert(not live.homes.has(TOWN))
	live.populate(base)
	await physics_frame
	if not intact():
		print('ESTATE_RETURN_MISSING')
		quit(1)
		return
	live.set_physics_process(true)
	assert('Set home' in await bedside(hall))
	w.flush_dirty()
	w.queue_free()
	await process_frame
	await process_frame
	await boot()
	assert(intact())
	assert('Set home' in await bedside(hall))
	await press(Bindings.key('interact'))
	assert(Beds._saved(live)==hall.bed)
	for key in keys: assert(live.decor.pieces.has(key))
	print('ESTATE_RETURN_OK')
	quit()
