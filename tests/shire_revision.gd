extends 'res://tests/settlement_variety.gd'

func hamlet_reload():
	var gen:=WorldGen.new()
	gen._setup(1337)
	var cell:=Vector2i(-1,0)
	var key:=str(cell)+'/'
	var layouts:={}
	var beds:={}
	for version in [Sites.STONEWORK,Sites.SHIRES]:
		var plan:=Sites.plan(gen,cell.x,cell.y,version)
		check(plan.get('hamlet',false),'Missing natural hamlet')
		var s=fixture()
		s.build(plan,s.blocks,s.hm)
		var c:Vector3i=plan.center
		var rd:={blocks=s.blocks,heightmap=s.hm,size=256,height=256,sea=90,seed=1337,rx=cell.x,rz=cell.y,
			sites53=true,vault_version=3,stonework=true,shires=version==Sites.SHIRES}
		WorldGen.set_block(rd,c.x,c.y-4,c.z,B.PLANKS)
		var path:='user://crofts_%d.gdr'%version
		check(RegionIO.save_region(path,rd)==OK,'Could not save hamlet')
		var w:=RegionWorld.new()
		root.add_child(w)
		w.add_child(w._inventory)
		w.add_child(w.player)
		w.regions[cell]=RegionIO.load_region(path)
		var live=preload('res://scripts/living_world.gd').new()
		w.add_child(live)
		live.set_physics_process(false)
		var base:=Vector3(c)+Vector3(cell.x*256+.5,1,cell.y*256+.5)
		w.player.position=base+Vector3.UP*.86
		live.populate(base)
		check(live.sites[cell]==plan and w.regions[cell].blocks==rd.blocks,'Saved plan or player edit changed')
		layouts[version]=hash(rd.blocks)
		var expected=Homes.new()
		Border.dress_hamlet(expected,plan)
		var mounted=live.hamlets[key]
		beds[version]=[]
		for i in expected.get_child_count():
			var prop=expected.get_child(i)
			check(mounted.get_child(i).transform==prop.transform,'Hamlet furniture moved on remount')
			if prop.mesh==preload('res://scripts/frontier_assets.gd').model(516): beds[version].append(prop.position)
		check(not beds[version].is_empty(),'Missing cottage beds')
		expected.free()
		w.free()
	print('SHIRE_RELOAD beds=',beds)
	check(layouts[4]!=layouts[5] and beds[4]!=beds[5],'Same terrain or beds tested twice')

func run():
	hamlet_reload()
	for seed_id in [1337,51708,-251]:
		var gen:=WorldGen.new()
		gen._setup(seed_id)
		var counts:={}
		var ids:={}
		for x in range(-18,19):
			for z in range(-18,19):
				var old:=Sites.plan(gen,x,z,4)
				var now:=Sites.plan(gen,x,z)
				var eligible:bool=old.has('charter') or old.get('city',false)
				if not eligible:
					check(old==now,'Non-settlement changed')
					continue
				var kind:String='city' if old.get('city',false) else ('hamlet' if old.get('hamlet',false) else ('keep' if old.keep else 'market'))
				counts[kind]=counts.get(kind,0)+1
				check(now.has('district_seed') and not old.has('district_seed'),'New site needs its own district plan: '+str(Vector2i(x,z)))
				if not now.has('district_seed'): continue
				check(not ids.has(now.district_seed),'Repeated settlement identity')
				ids[now.district_seed]=true
				check(now==Sites.plan(gen,x,z),'Order-dependent roll')
				now.erase('district_seed')
				check(old==now,'Settlement or old road anchor moved')
		print('SHIRE_REAL_SITES ',seed_id,' ',counts,' rolls=',ids.size())
		check(ids.size()>10,'Need multiple natural samples')
	if errors:
		quit(1)
		return
	var cell:=Vector2i(1,2)
	var rd:=WorldGen.generate_region(1337,cell.x,cell.y)
	check(rd.get('shires',false),'Missing generation revision on fresh keep')
	WorldGen.set_block(rd,128,91,129,B.PLANKS)
	var path:='user://shire_revision.gdr'
	for header in [57,56,55]:
		rd.shires=header==57
		rd.stonework=header>=56
		check(RegionIO.save_region(path,rd)==OK,'write')
		var file:=FileAccess.open(path,FileAccess.READ)
		file.seek(5)
		check(file.get_8()==header,'wrong region revision')
		file.close()
		var loaded:=RegionIO.load_region(path)
		check(loaded.get('shires',false)==(header==57) and loaded.stonework==(header>=56),'Wrong plan on reload')
		check(loaded.blocks==rd.blocks and loaded.heightmap==rd.heightmap and loaded.biomes==rd.biomes,'Lost edited terrain')
		check(loaded.mine_generated==rd.mine_generated and loaded.king_roads==rd.king_roads and loaded.vault_version==3,'Lost mine, road, or vault')
	if errors==0: print('SHIRE_REVISION_OK')
	quit(int(errors!=0))
