extends 'res://tests/settlement_stairs.gd'
const Homes=preload('res://scripts/village_homes.gd')
const Writ=preload('res://scripts/writ_sites.gd')
const CELLS=preload('res://tests/shire_streets_view.gd').CELLS

func run():
	for cell in CELLS:
		var w:=RegionWorld.new()
		w._cfg_seed=51708
		root.add_child(w)
		w.add_child(w._inventory)
		w.add_child(w.player)
		var live:=Living.new()
		w.add_child(live)
		live.set_physics_process(false)
		var site:=Sites.plan(live.gen,cell.x,cell.y)
		var rd:=WorldGen.generate_region(w._cfg_seed,cell.x,cell.y)
		var path:='user://shire_walk.gdr'
		assert(RegionIO.save_region(path,rd)==OK)
		w.regions[cell]=RegionIO.load_region(path)
		var offset:=Vector3(cell.x*256,0,cell.y*256)
		var base:=offset+Vector3(site.center)+Vector3(.5,1,.5)
		w.player.position=base+Vector3.UP*.86
		live.populate(base)
		var key:=str(cell)+'/'
		var town=live.homes[key]
		assert(live.sites[cell].district_seed==site.district_seed)
		assert(town.beds.size()==8 and town.doors.size()>=5)
		assert(not live.writs.boards(live,key).is_empty())
		var c:Vector3i=site.center
		for x in range((c.x-26)>>4,((c.x+50)>>4)+1):
			for z in range((c.z-44)>>4,((c.z+19)>>4)+1):
				var body:=StaticBody3D.new()
				w.add_child(body)
				body.position=offset
				var shape:=CollisionShape3D.new()
				body.add_child(shape)
				shape.shape=WorldRoot.build_column_geometry(rd,x,z).shape
		var player=preload('res://scenes/player.tscn').instantiate()
		player.external_drive=true
		town.add_child(player)
		await physics_frame
		await physics_frame
		for i in 5:
			var entry:Vector3=town.doors[i].point
			var front:=Vector3.FORWARD*signf(entry.z)
			assert(Writ.room_clear(live,base+entry-front*3,base+entry),'Wrong quest doorway %s'%entry)
		for role in Homes.ROOMS:
			var bed:Vector3=town.beds[role]
			var p:=Vector3i((base+bed).floor())
			assert(w.get_block_world(p.x,p.y-1,p.z)==Blocks.Id.PLANKS and live.clear_body(base+bed,.28))
		for window in town.windows:
			var p:=Vector3i((base+window[1]).floor())
			assert(w.get_block_world(p.x,p.y,p.z)==Blocks.Id.GLASS,'Misplaced window %s'%window[1])
		assert(Writ.house(live,{town=key,id='house'}).size()==2)
		for i in 5:
			await visit(live,town,player,i)
		await public_walk(live,key,town,player)
		player.free()
		shifts(w,live,key,town)
		assert(rd.blocks==w.regions[cell].blocks)
		var art=town.get_node('Townscape')
		for i in 5:
			var panel=art.get_node_or_null('Front'+str(i))
			assert(panel and panel.visible and panel.position==town.doors[i].point,'Missing or displaced frontage')
			assert(panel.multimesh.instance_count>10 and panel.multimesh.use_colors)
		var edit:=Vector3i(town.doors[0].point)+c+Vector3i.UP*3
		WorldGen.set_block(w.regions[cell],edit.x,edit.y,edit.z,Blocks.Id.AIR)
		art.refresh(w)
		assert(not art.get_node('Front0').visible and art.get_node('Front1').visible)
		print('SHIRE_TRIP ',cell,' ',base)
		w.free()
	if not failures: print('SHIRE_STREETS_WALK_OK')
	quit(int(failures>0))

# Failed assertions in awaited helpers otherwise return to the caller.
func require(ok:bool,message:String):
	if ok: return
	failures+=1
	push_error(message)

func visit(live,town,player,i:int):
	var entry:Vector3=town.doors[i].point
	var outside:=Vector3.FORWARD*signf(entry.z)
	var road:=Vector3(entry.x,0,0)
	var porch:=entry+outside*1.4
	var bed:Vector3=town.beds[Homes.ROOMS.find_key(i)]
	var aisle:=Vector3(entry.x,0,bed.z)+outside*.8
	player.position=road+Vector3.UP*.86
	player.velocity=Vector3.ZERO
	var ray:=PhysicsRayQueryParameters3D.create(town.position+entry+outside*.7+Vector3.UP,town.position+entry-outside+Vector3.UP)
	ray.exclude=[player.get_rid()]
	var space=town.get_world_3d().direct_space_state
	if not await walk(player,Vector3.ZERO,[porch]):
		failures+=1
		return
	require(not space.intersect_ray(ray).is_empty(),'No shut door')
	var feet:Vector3=player.global_position-Vector3.UP*.85
	require('oak door' in live.interact(feet,true),'Door out of reach')
	town.tick(.5,.4,feet)
	await physics_frame
	require(space.intersect_ray(ray).is_empty(),'Door still blocks ray')
	var route:=[porch,aisle]
	for role in Homes.ROOMS:
		if Homes.ROOMS[role]!=i: continue
		bed=town.beds[role]
		route.append(Vector3(bed.x+1.1*signf(entry.x-bed.x),0,aisle.z))
	if not await walk(player,Vector3.ZERO,route): failures+=1
	route.reverse()
	if not await walk(player,Vector3.ZERO,route): failures+=1
	feet=player.global_position-Vector3.UP*.85
	require('oak door' in live.interact(feet,true),'Door out of reach')
	town.tick(.5,.4,feet)
	require(not town.doors[i].open,'Door failed to close')
	if not await walk(player,Vector3.ZERO,[road]): failures+=1

# Find an L-shaped cut from Guild Street to the square by looking at the
# stone underfoot. No hardcoded path through the back of someone's home.
func back_lane(w,town) -> Array:
	var origin:=Vector3i(town.position.floor())
	for side in [1,-1]:
		for x in range(11,15):
			for z in range(-17,-12):
				var clear:=true
				for step in range(1,x-z+1):
					var p:=origin+Vector3i(side*mini(x,step),0,z+maxi(step-x,0))
					if w.get_block_world(p.x,p.y-1,p.z) not in [Blocks.Id.GRAVEL,Blocks.Id.COBBLESTONE,Blocks.Id.ASHLAR]:
						clear=false
						break
					if w.get_block_world(p.x,p.y,p.z)!=Blocks.Id.AIR:
						clear=false
						break
				if clear:
					return [Vector3(0,0,z),Vector3(side*7,0,z),Vector3(side*x,0,z),Vector3(side*x,0,-8),Vector3(side*x,0,0)]
	return []

func public_walk(live,key:String,town,player):
	var cut:=back_lane(live.world,town)
	if cut.is_empty():
		require(false,'No backstreet to walk')
		return
	print('SHIRE_CUT ',key,cut[2])
	player.position=cut.front()+Vector3.UP*.86
	player.velocity=Vector3.ZERO
	if not await walk(player,Vector3.ZERO,cut): failures+=1
	var board:Node3D=live.writs.boards(live,key).front()
	var stop:Vector3=board.global_position+board.global_basis.z*1.6-town.position
	var lane:int=town.district.garden_lane
	var garden:=[Vector3(lane,0,0),Vector3(lane,0,8),Vector3(lane,0,15),Vector3(-18,0,15),Vector3(-18,0,19)]
	player.position=garden.front()+Vector3.UP*.86
	player.velocity=Vector3.ZERO
	if not await walk(player,Vector3.ZERO,garden): failures+=1
	garden.reverse()
	if not await walk(player,Vector3.ZERO,garden): failures+=1
	var shop:int=town.district.shop
	# Charter entrance, main road, farm, guild street, board, mill and
	# crypt stair. Keep segments within the controller test's time budget.
	var route:=[Vector3(shop,0,-6),Vector3(shop,0,0)]
	var x:=shop
	while absi(x+7)>8:
		x-=signi(x+7)*8
		route.append(Vector3(x,0,0))
	route.append_array([Vector3(-7,0,0),Vector3(-7,0,3),Vector3(-7,0,0),Vector3.ZERO])
	for z in [-8,-16,-24,-34]: route.append(Vector3(0,0,z))
	route.append_array([Vector3(stop.x,0,-34),stop])
	player.position=route.front()+Vector3.UP*.86
	player.velocity=Vector3.ZERO
	if not await walk(player,Vector3.ZERO,route):
		failures+=1
		return
	require(live.writs.nearby(live,player.global_position-Vector3.UP*.85).get('town')==key,'Board out of reach')
	route=[Vector3(stop.x,0,-34),Vector3(0,0,-34)]
	for z in [-24,-16,-8,0]: route.append(Vector3(0,0,z))
	for step in [8,16,24,32,39]: route.append(Vector3(step,0,0))
	route.append_array([Vector3(49,-9,0),Vector3(39,0,0)])
	if not await walk(player,Vector3.ZERO,route): failures+=1

func shifts(w,live,key:String,town):
	for hour in [.91,.4,.54,.91]:
		w._time=hour
		var staffed:={}
		for frame in 1050:
			live.clock+=.05
			for role in Living.JOBS:
				var a:Dictionary=live.actors[key+role]
				live.resident(a,.05)
				# A server can be crossing the room on any one frame.
				var job:=Street.JOBS.find(role)
				if hour==.54 and a.node.task==job and a.node.position.distance_to(live.ShopShift.station(live,a))<.5:
					staffed[role]=true
			town.tick(.05,hour,Vector3.ZERO)
		for role in Living.JOBS:
			var a:Dictionary=live.actors[key+role]
			require(a.sleeping==((hour>.78) if role!='guard' else hour==.4),'%s at %s %s'%[role,hour,a.node.position-town.position])
			if a.sleeping:
				require(a.node.position.distance_to(town.position+town.beds[role])<1.2,'Far from bed '+role)
			elif hour==.54:
				require(staffed.has(role),'Not at work '+role)
				if live.ShopShift.keeper(a): require(live.ShopShift.available(live,a),'Not trading '+role)