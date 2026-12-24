extends 'res://tests/crown_wards_walk.gd'
const City = preload('res://scripts/city55.gd')
## Natural signed cells, identical camera, lens and sun before/after.
const CASES = [[51708,CITY],[51708,Vector2i(-5,-4)],[51708,Vector2i(9,1)],[72039,Vector2i(-1,-2)]]

func run():
	root.size = Vector2i(1280,720)
	if DisplayServer.get_name()!='headless':
		cam = Camera3D.new()
		root.add_child(cam)
		cam.fov = 70
		var env := Environment.new()
		env.background_mode = Environment.BG_SKY
		env.sky = Sky.new()
		env.sky.sky_material = ProceduralSkyMaterial.new()
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color('d6e4ff')
		env.ambient_light_energy = .8
		cam.environment = env
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-41,22,0)
		sun.shadow_enabled = true
		root.add_child(sun)
	for sample in CASES:
		visit(sample[1],sample[0])
		terrain(-76,76,-76,76)
		await physics_frame
		var tag := 'capital-%d-%d-%d-'%[sample[0],sample[1].x,sample[1].y]
		if cam:
			await shot(tag+'plan',Vector3(9,102,-47),Vector3(0,0,0))
			await shot(tag+'market',Vector3(0,1.62,-18),Vector3(0,6,4))
			await shot(tag+'lane',Vector3(31,1.62,-2),Vector3(22,4,-17))
			await shot(tag+'court',Vector3(1,1.62,9),Vector3(11,6,23))
			await shot(tag+'skyline',Vector3(0,96,-14),Vector3(0,0,2))
			var survey := City.Shire.new(plan.district_seed)
			for p in survey.courts:
				var feature := 'exchange' if signi(p.x)==survey.guild else 'craft'
				var h := 3.6 if feature=='exchange' else 1.75
				await shot(tag+feature,Vector3(p.x+.6,1.62,p.y+5.25),Vector3(p.x,h,p.y))
			if not survey.canals.is_empty():
				await shot(tag+'canal',Vector3(19*survey.guild,1.62,-3),Vector3(21*survey.guild,2,-18))
		else:
			if not await _audit():
				quit(1)
				return
			if not await _circuit():
				quit(1)
				return
		w.free()
		await process_frame
	print('SHIRE_CITY_LIVE_OK ',OS.get_user_data_dir())
	quit()

func _circuit() -> bool:
	var workers := []
	for id:String in live.actors:
		if id.begins_with(key+'city/trade/'): workers.append(id)
	if workers.size()<4:
		print('FAIL no staffed guildhouses ',workers)
		return false
	assert(workers.size()==live.homes[key].get_meta('city_trades').size())
	var visited := {}
	w._time = .45
	for i in 520:
		live.clock+=.05
		for id in workers:
			var a:Dictionary=live.actors[id]
			live.resident(a,.05)
			if a.index==3: visited[id]=true
		live.homes[key].tick(.05,.45,base)
	for id in workers:
		var a:Dictionary=live.actors[id]
		if not visited.has(id):
			print('FAIL stalled ',id,' at ',a.node.position-base,' index=',a.index,' ',a.circuit)
			return false
	print('TRADES_RETURNED ',visited.size())
	return true

func _audit() -> bool:
	var district = live.homes[key]
	var posts := City.stations(plan)
	var sensor := PhysicsShapeQueryParameters3D.new()
	sensor.shape = w.player.get_node('CollisionShape3D').shape
	sensor.exclude = [w.player.get_rid()]
	var space = w.get_world_3d().direct_space_state
	for role in posts:
		for point:Vector3 in posts[role]:
			var end := 0 if role=='villager' else int(point.z)
			var delta := end-int(point.z)
			if role=='guard' and absf(point.x)>20: delta=-18
			for step in absi(delta)+1:
				var feet := base+point+Vector3.BACK*step*signi(delta)
				var p := Vector3i(feet.floor())
				assert(Blocks.is_solid(w.get_block_world(p.x,p.y-1,p.z)))
				sensor.transform.origin = feet+Vector3.UP*.88
				assert(space.intersect_shape(sensor).is_empty(),'Blocked %s at %s'%[role,feet-base])
	# A reachable exterior step at every generated household and workshop.
	for door in district.doors:
		var point:Vector3=door.point
		if absf(point.z)>48 or absf(point.x)>45: continue
		var start:=base+point-Vector3.BACK*1.85*signf(point.z)
		sensor.transform.origin=start+Vector3.UP*.88
		assert(space.intersect_shape(sensor).is_empty(),'Blocked step at '+str(point))
	var crest_seen := false
	for child in district.get_children():
		if child is MeshInstance3D and child.mesh==district.Gear.model(609) and child.position.z<4:
			var at:Vector3=child.global_position+Vector3.UP*1.35
			crest_seen=live.unobstructed(base+Vector3(0,1.62,-18),at)
	assert(crest_seen,'Gate crest lost behind the projecting gallery')
	assert(district.notices.size()==1)
	var board:Vector3 = district.notices[0].global_position
	w.player.position=board+Vector3(0,.86,4.5)
	w.player.velocity=Vector3.ZERO
	await walk(board+Vector3.BACK*1.85)
	assert(live.writs.nearby(live,w.player.position-Vector3.UP*FOOT).get('town')==key)
	assert(live.actors.has_all([key+'city/king0',key+'court/steward',key+'court/quartermaster']))
	assert(Wards.lots(live,key).filter(func(l):return '/yard/' in l.id).size()==2)
	for i in 4:
		var seller:Dictionary=live.actors[key+'city/merchant'+str(i)]
		for minute in [479,480,959,960]:
			w._time = minute/1440.0
			live.resident(seller,.05)
			assert(live.ShopShift.available(live,seller)==(minute in [480,959]))
	w._time=.45
	var watch:Dictionary = live.actors[key+'court/quartermaster']
	live.resident(watch,.05)
	w.player.position=base+Vector3(0,.86,-50)
	w.player.velocity=Vector3.ZERO
	await walk(base+Vector3(0,0,-7))
	await walk(base+Vector3(-2.7,0,-7))
	assert('Trade' in live.interact(w.player.position-Vector3.UP*FOOT,false))
	await walk(base+Vector3(0,0,-7))
	await walk(base+Vector3(0,0,11))
	await walk(base+Vector3(-2,0,11))
	assert('Quartermaster' in live.interact(w.player.position-Vector3.UP*FOOT,false))
	await walk(base+Vector3(0,0,11))
	await walk(base+Vector3(0,0,30))
	for s in [-1,1]:
		await walk(base+Vector3(15*s,0,30))
		await walk(base+Vector3(0,0,30))
	await walk(base+Vector3(0,0,36))
	w.player.move_and_turn(1./60,Vector2.ZERO,-PI/2,0)
	var steward:String=live.interact(w.player.position-Vector3.UP*FOOT,false)
	if not 'Steward' in steward:
		w.player.move_and_turn(1./60,Vector2.ZERO,-PI*.65,0)
		steward=live.interact(w.player.position-Vector3.UP*FOOT,false)
	assert('Steward' in steward,steward)
	await walk(base+Vector3(0,1,39))
	var king:String=live.interact(w.player.position-Vector3.UP*FOOT,false)
	assert('King' in king,king)
	await walk(base)
	print('CITY_WALK ',king,' / ',steward,' doors=',district.doors.size())
	# Follow the two cross streets joined by this city's back lane. In a
	# canal district this includes a timber bridge and the east towpath.
	var survey := City.Shire.new(plan.district_seed)
	var side := survey.guild
	var cuts := []
	for z in range(-46,-22):
		if survey.roads.get(Vector2i(28*side,z))==Blocks.Id.GRAVEL: cuts.append(z)
	assert(cuts.size()==2)
	var bend := 0
	for x in range(19,22):
		if survey.roads.get(Vector2i(x*side,cuts[0]+1))==Blocks.Id.GRAVEL: bend=x*side
	assert(bend!=0)
	for point in [Vector3(31*side,0,0),Vector3(31*side,0,cuts[0]),Vector3(bend,0,cuts[0]),
			Vector3(bend,0,cuts[1]),Vector3(0,0,cuts[1]),Vector3.ZERO]:
		await walk(base+point)
	print('SIDE_WALK ',cuts,' via ',bend,' towpath=',not survey.canals.is_empty())
	# The rear causeway is reached around the curtain, not through the throne.
	for point in [Vector3(-50,0,0),Vector3.ZERO,Vector3(50,0,0),Vector3(31,0,0),Vector3(31,0,49),Vector3(0,0,49),Vector3(0,0,50)]:
		await walk(base+point)
	# The outer gate can project toward the market, not across the rampart.
	w.player.position=base+Vector3(-24,.86,14)
	w.player.velocity=Vector3.ZERO
	await walk(base+Vector3(-24,0,4))
	for i in 6:
		var dir := 1 if i%2==0 else -1
		var row := -24-1.5*dir
		await walk(base+Vector3(row,i*3,6-2*dir))
		await walk(base+Vector3(row,i*3+3,6+2*dir))
		if i==1:
			for x in [-6,6,-6,-24]: await walk(base+Vector3(x,6,4))
	await walk(base+Vector3(-24,18,4))
	await walk(base+Vector3(-24,18,6))
	print('TOWER_WALK ',w.player.position-base)
	for lot in survey.workshops:
		if lot.r!=5: continue
		await _hall(lot)
	return true

func _hall(lot:Dictionary):
	var center:Vector3=base+lot.c
	var f:int=lot.front
	var step:Vector3=base+lot.door+Vector3.BACK*1.4*f
	w.player.position=step+Vector3.UP*.86
	w.player.velocity=Vector3.ZERO
	assert('Close' in live.interact(step,true))
	for i in 22:
		await physics_frame
		live.homes[key].tick(1./60,.45,step)
	await walk(center)
	var path:=[]
	for i in lot.size:
		var p:Vector3=center+Vector3.UP*4*i
		path.append_array([p+Vector3(0,0,(2.65+i)*f),p+Vector3(lot.r-1.5,0,(2.65+i)*f),
			p+Vector3(lot.r-1.5,4,-3*f),p+Vector3(0,4,-3*f),p+Vector3(0,4,0)])
	for destination in path: await walk(destination)
	path.reverse()
	for destination in path: await walk(destination)
	await walk(center)
	await walk(step)
	assert('Open' in live.interact(step,true))
	print('CITY_HALL_RETURN ',lot.tenant,' ',lot.c)
