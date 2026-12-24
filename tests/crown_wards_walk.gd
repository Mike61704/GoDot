extends 'res://tests/crown_wards_view.gd'
const Wards = preload('res://scripts/crown_wards.gd')
const FOOT := .85

func run():
	for cell in [Vector2i.ZERO,MARCH,CITY]:
		visit(cell)
		terrain(-59,64,-66,66 if cell==CITY else 12)
		await physics_frame
		await physics_frame
		var climbed:=0
		var targets:=Wards.lots(live,key)
		for row in Wards.Terraces.plan(plan):
			for house in row:
				if house.tenant.is_empty() or house.tenant==Wards.Terraces.RUIN: continue
				if live.homes[key].nearby(base+house.door).is_empty(): continue
				targets.append({door=base+house.door,bed=base+house.c+Vector3(-house.r+3,0,-house.front),size=house.size,title=house.title})
		for lot in targets:
			await traverse(lot)
			climbed += lot.size
		var treads:=0
		var district=live.homes[key].get_node('CrownWards')
		for part in district.get_children():
			if part is MeshInstance3D and part.mesh==Wards.House.Kit.stair_mesh(true):
				treads+=1
				assert(part.find_children('*','CollisionShape3D',true,false).size()==2)
		assert(treads==8*climbed,'Missing or extra double-width treads')
		assert(climbed>=3,'No accessible townhouses')
		w.free()
	print('CROWN_WARDS_WALK_OK')
	quit()

func traverse(lot:Dictionary):
	var infill:bool='/yard/' in lot.get('id','')
	var f:=1 if lot.door.z<base.z-34 or (infill and lot.door.z<base.z) else -1
	var r:int=2 if infill else lot.size+3
	var center:Vector3 = lot.door-Vector3.BACK*f*r
	var step:Vector3 = lot.door+Vector3.BACK*f*1.25
	var start:=Vector3(base.x+signf(lot.door.x-base.x)*(6 if plan.get('city',false) else 27),base.y,lot.door.z+2*f)
	var entry:=Vector3(base.x if plan.get('city',false) else base.x+signf(lot.door.x-base.x)*20,base.y,base.z+(-48*f if plan.get('city',false) else -34))
	if infill:
		entry=Vector3(lot.door.x,base.y,base.z if not plan.get('city',false) else lot.door.z+4*f)
		start=entry
	w.player.position=entry+Vector3.UP*.86
	w.player.velocity=Vector3.ZERO
	await walk(Vector3(start.x,entry.y,entry.z))
	await walk(start)
	await walk(Vector3(lot.door.x,step.y,start.z))
	await walk(step)
	var query:=PhysicsRayQueryParameters3D.create(step+Vector3.UP*1.5,center+Vector3.UP*1.5)
	query.exclude=[w.player.get_rid()]
	var space=w.get_world_3d().direct_space_state
	assert(not space.intersect_ray(query).is_empty(),'open despite closed leaf')
	assert('Close' in live.interact(step,true))
	for i in 22:
		await physics_frame
		live.homes[key].tick(1./60,.42,step)
	assert(space.intersect_ray(query).is_empty(),'shut despite open leaf')
	await walk(center)
	await walk(lot.bed)
	await walk(center)
	var route:=[]
	for i in lot.size:
		var p:Vector3=center+Vector3.UP*4*i
		route.append(p+Vector3(0,0,(2.65+i)*f))
		route.append(p+Vector3(r-1.5,0,(2.65+i)*f))
		route.append(p+Vector3(r-1.5,4,-3*f))
		route.append(p+Vector3(0,4,-3*f))
		route.append(p+Vector3(0,4,0))
	for p in route: await walk(p)
	route.reverse()
	for p in route: await walk(p)
	await walk(center)
	await walk(step)
	print('CROWN_WALK ',lot.title,' floors=',lot.size+1,' walked out at ',w.player.position)

func walk(target:Vector3):
	for frame in 720:
		await physics_frame
		var p:Vector3=w.player.position
		var d:=Vector2(target.x-p.x,p.z-target.z)
		if d.length()<=.10 and absf(p.y-FOOT-target.y)<.09: return
		w.player.move_and_turn(1./60,d.normalized() if d.length()>.10 else Vector2.ZERO,0,0,false)
	for i in w.player.get_slide_collision_count():
		var hit=w.player.get_slide_collision(i)
		print('COLLISION ',hit.get_collider().get_path(),' normal=',hit.get_normal(),' at=',hit.get_position()-base)
	var probe:=PhysicsShapeQueryParameters3D.new()
	probe.shape=w.player.get_node('CollisionShape3D').shape
	probe.transform=w.player.global_transform.translated(Vector3.UP*.55)
	probe.exclude=[w.player.get_rid()]
	for h in w.get_world_3d().direct_space_state.intersect_shape(probe): print('OBSTACLE ',h.collider.get_path())
	push_error('Blocked at %s toward %s'%[w.player.position,target])
	quit(1)
	await tree_changed