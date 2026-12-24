extends 'res://tests/settlement_stairs.gd'
## Render the same streamed, meshed fixture that the player walks, not standalone models.
const CASES=[Vector3i(51708,8,-7),Vector3i(51708,1,-9),Vector3i(51708,9,11),
	Vector3i(1337,1,2),Vector3i(1337,-2,-5),Vector3i(72039,-1,5)]
const SIZE=Vector2i(768,432)
var sheet:Image
var garrison:Image
var routes:Image
var args:=OS.get_cmdline_user_args()

func run():
	if DisplayServer.get_name()!='headless':
		root.size=SIZE
		sheet=Image.create(SIZE.x*3,SIZE.y*3,false,Image.FORMAT_RGB8)
		garrison=Image.create(SIZE.x*3,SIZE.y*3,false,Image.FORMAT_RGB8)
		routes=Image.create(SIZE.x*3,SIZE.y*3,false,Image.FORMAT_RGB8)
	for i in CASES.size():
		if await inspect(CASES[i],i%3)!=true: failures+=1
		if sheet and i%3==2:
			var name:='legacy' if '--legacy' in args else 'shire'
			var path:=OS.get_environment('APPDATA')+'/%s_forts_%d.png'%[name,i/3]
			assert(sheet.save_png(path)==OK)
			if not '--legacy' in args:
				assert(garrison.save_png(path.replace('_forts_', '_watch_'))==OK)
				assert(routes.save_png(path.replace('_forts_', '_routes_'))==OK)
			print('FORT_VIEW ',path)
	if not failures: print('SHIRE_FORT_VIEW_OK' if sheet else 'SHIRE_FORT_WALK_OK')
	quit(int(failures>0))

func inspect(sample:Vector3i,col:int):
	var w:=RegionWorld.new()
	w._cfg_seed=sample.x
	var cell:=Vector2i(sample.y,sample.z)
	root.add_child(w)
	w.add_child(w.player)
	var sight:=Camera3D.new()
	sight.name='Camera3D'
	w.player.add_child(sight)
	w.add_child(w._inventory)
	var live:=Living.new()
	w.add_child(live)
	live.set_physics_process(false)
	var plan:=Sites.plan(live.gen,cell.x,cell.y)
	var c:Vector3i=plan.center
	var offset:=Vector3(cell.x*256,0,cell.y*256)
	var base:=offset+Vector3(c)+Vector3(.5,1,.5)
	var key:=str(cell)+'/'
	var rd:Dictionary
	# Optional replay of untouched revision-56 files captured before the rebuild.
	if '--legacy' in args:
		rd=RegionIO.load_region('user://before_fort_'+str(sample)+'.gdr')
		assert(Sites.revision(rd)==Sites.STONEWORK)
	else:
		rd=WorldGen.generate_region(sample.x,cell.x,cell.y)
		assert(Sites.revision(rd)==Sites.SHIRES)
	var path:='user://fort_trip.gdr'
	assert(RegionIO.save_region(path,rd)==OK)
	w.regions[cell]=RegionIO.load_region(path)
	w.player.position=base+Vector3.UP*.86
	live.populate(base)
	var town=live.homes[key]
	assert(live.sites[cell].has('district_seed')==(Sites.revision(rd)==Sites.SHIRES))
	for x in range((c.x-10)>>4,((c.x+31)>>4)+1):
		for z in range((c.z-6)>>4,((c.z+29)>>4)+1):
			var geo:=WorldRoot.build_column_geometry(rd,x,z)
			var body:=StaticBody3D.new()
			w.add_child(body)
			body.position=offset
			var shape:=CollisionShape3D.new()
			shape.shape=geo.shape
			body.add_child(shape)
			if sheet:
				var part:=MeshInstance3D.new()
				part.mesh=geo.mesh
				body.add_child(part)
	await physics_frame
	await physics_frame
	for role in ['king','knight','quartermaster','steward']:
		assert(live.actors.has(key+'court/'+role),role)
	assert(town.get_node('WatchCounter').position==Vector3(14,0,6))
	var signs:=''
	for label in town.get_node('WatchCounter').find_children('*','Label3D',true,false):
		if label.is_visible_in_tree(): signs+=label.text
	assert('Always open' in signs and 'Inside on the left' in signs)
	assert(town.standards.size()==2 and town.standards[0].visible and town.standards[1].visible)
	if Sites.revision(rd)==Sites.SHIRES:
		for part in town.get_node('Townscape').get_children():
			if 'Turret' in part.name or part.name=='Gate': assert(not part.visible)
	if sheet:
		var result=await portrait(town,col,plan)
		w.free()
		return result
	var player=preload('res://scenes/player.tscn').instantiate()
	player.external_drive=true
	town.add_child(player)
	var route:=[Vector3(11,0,0),Vector3(11,0,6),Vector3(11,0,8)]
	player.position=route.front()+Vector3.UP*.86
	check_resident(live,base,route)
	for trip in 2:
		if not await walk(player,Vector3.ZERO,route):
			failures+=1
			break
		if trip==0:
			var king=live.actors[key+'court/king']
			hint(live,player,'King')
			var office:=[Vector3(11,0,8),Vector3(13,0,8),Vector3(13,0,10.45)]
			if not await walk(player,Vector3.ZERO,office): failures+=1
			hint(live,player,'Crown Steward')
			office.reverse()
			if not await walk(player,Vector3.ZERO,office): failures+=1
			if not await walk(player,Vector3.ZERO,[Vector3(11,0,6),Vector3(12.5,0,6)]): failures+=1
			hint(live,player,'Trade with Merchant')
			if not await walk(player,Vector3.ZERO,[Vector3(10,0,6)]): failures+=1
			hint(live,player,'Knight')
			if not await walk(player,Vector3.ZERO,[Vector3(11,0,6),Vector3(11,0,8)]): failures+=1
			if Sites.revision(rd)==Sites.SHIRES: await side_routes(live,key,plan,player)
			assert(king.node.position.distance_to(player.global_position)<2.4)
			assert(live.unobstructed(player.global_position+Vector3.UP*.6,king.node.position+Vector3.UP*1.35))
		route.reverse()
	assert(w.regions[cell].blocks==rd.blocks and w.regions[cell].heightmap==rd.heightmap)
	print('FORT_TRIP ',sample,' square=',base,' returned=',player.position)
	if sample==CASES[0] and Sites.revision(rd)==Sites.SHIRES:
		if await edited_stairs(live,key,cell,base,plan,path)!=true: failures+=1
	w.free()
	return true

func edited_stairs(live,key:String,cell:Vector2i,base:Vector3,plan:Dictionary,path:String):
	var w=live.world
	var rd:Dictionary=w.regions[cell]
	var side:int=preload('res://scripts/shire_fort.gd').layout(plan.district_seed).stair
	var c:Vector3i=plan.center
	WorldGen.set_block(rd,c.x+14,c.y+1,c.z+6,Blocks.Id.BRICK)
	WorldGen.set_block(rd,c.x+11+side*4,c.y,c.z+10,Blocks.Id.AIR)
	WorldGen.set_block(rd,c.x+11+side*5,c.y+3,c.z+12,Blocks.Id.PLANKS)
	assert(RegionIO.save_region(path,rd)==OK)
	live.populate(base+Vector3.RIGHT*150)
	assert(not live.homes.has(key))
	await physics_frame
	w.regions[cell]=RegionIO.load_region(path)
	live.populate(base)
	assert(live.homes[key].get_node('WatchCounter').position==Vector3(15,0,2))
	var fitted:=0
	for item in live.homes[key].get_children():
		if not item is MeshInstance3D: continue
		if item.mesh!=preload('res://scripts/house_kit.gd').stair_mesh(false): continue
		if item.position.z<10 or item.position.z>13 or absf(item.position.x-11)>5: continue
		fitted+=1
	if fitted!=6:
		print('STAIR_EDIT expected 6 steps after mining and building; mounted ',fitted)
		failures+=1
	assert(w.regions[cell].blocks==rd.blocks)
	return true

func side_routes(live,key:String,plan:Dictionary,player):
	var fort:=preload('res://scripts/shire_fort.gd').layout(plan.district_seed)
	var hub:=Vector3(11,0,9)
	var route:=[hub,Vector3(2,0,9),Vector3(0,0,9)]
	if fort.postern: route=[hub,Vector3(17,0,9),Vector3(17,0,1)]
	if not await there_and_back(player,route): return
	for w in fort.wings:
		var rooms:=[Vector2i(w.watch_door if w.guard else w.door,12)]
		if w.front: rooms.append(Vector2i(w.door,w.depth-1))
		for room in rooms:
			var door:int=11+w.side*room.x
			if not await there_and_back(player,[hub,Vector3(door,0,9),Vector3(door,0,room.y)]): return
	# Test both lanes: a clear centerline is not enough with a parapet.
	for u in [4,5]:
		var x:int=11+u*fort.stair
		var deck:=Vector3(11+7*fort.stair,4,14)
		route=[hub,Vector3(x,0,9),Vector3(x,4,14),deck]
		for i in 4:
			var step:Vector3=live.homes[key].position+Vector3(x,i,10+i)
			for half:float in [-.25,.25]:
				var p:=step+Vector3.BACK*half
				var space=player.get_world_3d().direct_space_state
				var hit:Dictionary=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.4,p-Vector3.UP*.1))
				if hit.is_empty() or not is_equal_approx(hit.position.y-p.y,.5 if half<0 else 1.0):
					print('MISSING_FORT_TREAD ',key,' ',x,' rise=',i,' half=',half)
					failures+=1
					return
		if not await there_and_back(player,route): return
	print('FORT_DECK ',key,' stair=',fort.stair,' family=',fort.family,' postern=',fort.postern)

func there_and_back(player,route:Array) -> bool:
	for trip in 2:
		if not await walk(player,Vector3.ZERO,route):
			failures+=1
			return false
		route.reverse()
	return true

func hint(live,player,expected:String):
	live.world.player.position=player.global_position
	var cam=live.world.player.get_node('Camera3D')
	cam.rotation.y=PI
	var text:String=live.interact(player.global_position-Vector3.UP*.85,false)
	if not expected in text:
		print('WRONG_HINT ',player.position,' expected=',expected,' saw=',text)
		failures+=1

func portrait(town,col:int,plan:Dictionary):
	var cam:=Camera3D.new()
	town.add_child(cam)
	cam.make_current()
	cam.fov=69
	var env:=Environment.new()
	env.background_mode=Environment.BG_SKY
	env.sky=Sky.new()
	env.sky.sky_material=ProceduralSkyMaterial.new()
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color('d6e4ff')
	env.ambient_light_energy=.79
	cam.environment=env
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-39,22,0)
	sun.shadow_enabled=true
	town.add_child(sun)
	var eyes:=[Vector3(17,26,-3),Vector3(11,1.66,-3.2),Vector3(10.7,1.66,4.7)]
	var aims:=[Vector3(11,4,10),Vector3(11,6.4,5),Vector3(11,2.1,13)]
	var fort:=preload('res://scripts/shire_fort.gd').layout(plan.district_seed)
	var side:int=fort.stair
	var wing:Dictionary=fort.wings[1 if side>0 else 0]
	eyes.append_array([Vector3(2.1,1.66,-.55),Vector3(11+side*7.5,1.66,11.8),Vector3(11+side*7,5.66,14.75)])
	aims.append_array([Vector3(11,5,6),Vector3(11+side*7.5,1,wing.back-1.1),Vector3(11+side*13,5.8,7)])
	# The last strip looks through the minor entrance, up the stair and
	# straight down on the actual roofs without perspective foreshortening.
	eyes.append_array([Vector3(17,1.66,0) if fort.postern else Vector3(-1,1.66,9),
		Vector3(11+side*3.25,1.66,8.95),Vector3(11,43,9.9)])
	aims.append_array([Vector3(17,2,5) if fort.postern else Vector3(6,2,9),
		Vector3(11+side*5,3.2,12.6),Vector3(11,0,10)])
	for row in (3 if '--legacy' in args else 9):
		if row==8: cam.set_orthogonal(18,.1,100)
		cam.position=eyes[row]
		cam.look_at(town.position+aims[row])
		for i in 5: await RenderingServer.frame_post_draw
		var image:=root.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		var page:Image=[sheet,garrison,routes][row/3]
		page.blit_rect(image,Rect2i(Vector2i.ZERO,SIZE),Vector2i(col,row%3)*SIZE)
	return true
