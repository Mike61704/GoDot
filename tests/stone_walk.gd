extends 'res://tests/settlement_stairs.gd'
const CELLS=preload('res://tests/stone_view.gd').CELLS

func run():
	for cell in CELLS:
		var w:=RegionWorld.new()
		root.add_child(w)
		w.add_child(w._inventory)
		w.add_child(w.player)
		var live:=Living.new()
		w.add_child(live)
		live.set_physics_process(false)
		var site:=Sites.plan(live.gen,cell.x,cell.y)
		var rd:=WorldGen.generate_region(1337,cell.x,cell.y)
		var offset:=Vector3(cell.x*256,0,cell.y*256)
		var base:=offset+Vector3(site.center)+Vector3(.5,1,.5)
		var path:='user://walk.gdr'
		assert(RegionIO.save_region(path,rd)==OK)
		w.regions[cell]=RegionIO.load_region(path)
		w.player.position=base+Vector3.UP*.86
		live.populate(base)
		var key:=str(cell)+'/'
		assert(live.sites[cell].charter==site.charter)
		var town=live.homes[key] if site.keep else live.hamlets[key]
		for x in range(site.center.x>>4,((site.center.x+13)>>4)+1):
			for z in range((site.center.z-9)>>4,((site.center.z+11)>>4)+1):
				var geo:=WorldRoot.build_column_geometry(rd,x,z)
				var body:=StaticBody3D.new()
				w.add_child(body)
				body.position=offset
				var part:=CollisionShape3D.new()
				body.add_child(part)
				part.shape=geo.shape
		var player=preload('res://scenes/player.tscn').instantiate()
		player.external_drive=true
		town.add_child(player)
		var route:=[Vector3(2,0,0),Vector3(7,0,0),Vector3(7,0,-7)]
		if site.keep:
			route=[Vector3(11,0,0),Vector3(11,0,5),Vector3(11,0,8)]
			assert(town.beds.size()==8 and town.doors.size()>=5)
			assert(live.actors.has(key+'court/knight'))
		else:
			for id in ['grower','keeper','miller']: assert(live.actors.has(key+id))
		player.position=route[0]+Vector3.UP*.86
		await physics_frame
		await physics_frame
		assert(not live.writs.boards(live,key).is_empty())
		if not site.keep: assert(live.writs.nearby(live,player.global_position-Vector3.UP*.85).town==key)
		check_resident(live,base,route)
		for trip in 2:
			if not await walk(player,Vector3.ZERO,route):
				failures+=1
				break
			if site.keep and trip==0:
				var king=live.actors[key+'court/king']
				assert(king.node.position.distance_to(player.global_position)<2.4)
				assert(live.unobstructed(player.global_position+Vector3.UP*.6,king.node.position+Vector3.UP*1.35))
			route.reverse()
		assert(rd.blocks==w.regions[cell].blocks)
		print('STONE_TRIP ',cell,' ',site.charter,' returned ',player.position)
		w.free()
	if not failures: print('STONE_WALK_OK')
	quit(int(failures>0))
