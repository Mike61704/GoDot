extends 'res://tests/settlement_variety.gd'

func run():
	var gen:=WorldGen.new()
	gen._setup(1337)
	var samples:={}
	for r in range(1,45):
		for x in range(-r,r+1):
			for z in range(-r,r+1):
				if maxi(absi(x),absi(z))!=r: continue
				var site:=Sites.plan(gen,x,z)
				if not site.get('expansion',false) or site.get('city',false): continue
				var type:='croft' if site.get('hamlet',false) else ('keep' if site.keep else 'town')
				if not site.town and type!='croft': continue
				var id:=type+str(site.get('charter',-1))
				if samples.has(id): continue
				samples[id]=Vector2i(x,z)
				print('STONE_ROUTE ',id,' ',Vector2i(x*256+site.center.x,z*256+site.center.z),' cell ',samples[id])
				if not site.has('charter'):
					print('STONE_MISSING_CHARTER')
					quit(1)
					return
				compare(site,Sites.plan(gen,x,z,3))
		if samples.size()>=9: break
	check(samples.size()==9,'Missing districts')
	if samples.has('keep0'): disk(samples.keep0)
	if errors==0: print('STONE_SITES_OK ',samples.size())
	quit(int(errors>0))

func compare(site:Dictionary,old:Dictionary):
	check(not old.has('charter'),'Legacy opted in')
	site.center=CENTER
	old.center=CENTER
	var s=fixture()
	var prior=fixture()
	s.build(site,s.blocks,s.hm)
	prior.build(old,prior.blocks,prior.hm)
	check(s.hm!=prior.hm,'Unchanged skyline')
	var again=fixture()
	again.build(site,again.blocks,again.hm)
	check(again.blocks==s.blocks,'Not repeatable')
	if site.get('hamlet',false):
		for x in range(-11,12): clear(s,x,0)
		for z in range(-10,11): clear(s,0,z)
		for z in range(2,9): clear(s,-3,z)
		clear(s,6,2)
		clear(s,2,-2)
		for z in range(-7,0): clear(s,7,z)
	else:
		for x in range(-25,39): clear(s,x,0)
		for z in range(-51,18): clear(s,0,z)
		for p in preload('res://scripts/living_world.gd').POSTS: clear(s,p.x,p.y)
		for z in range(-7,0): clear(s,-23,z)
		for step in 10:
			for z in range(-1,2): check(block(s,39+step,-step,z)==B.COBBLESTONE,'Crypt stair lost')
		for lot in Homes.LOTS:
			for step in range(absi(lot.z)+1):
				clear(prior,lot.x,signi(lot.z)*step)
				if not site.has('district_seed'): clear(s,lot.x,signi(lot.z)*step)
		if site.has('district_seed'):
			var homes:=Homes.new()
			homes.build_square(site)
			check(homes.doors.size()==5,'Lost resident doors')
			for door in homes.doors:
				var p:Vector3=door.point
				check(block(s,p.x,0,p.z)==B.PLANKS and block(s,p.x,3,p.z)!=B.AIR,'Missing threshold')
				for step in range(absi(p.z)+4): clear(s,p.x,signi(p.z)*step)
			homes.free()
		if site.keep:
			for x in range(10,13):
				for z in range(2,11): clear(s,x,z)
			clear(s,9,6)

func disk(cell:Vector2i):
	var rd:=WorldGen.generate_region(1337,cell.x,cell.y)
	var path:='user://stone.gdr'
	for modern in [true,false]:
		if not modern: rd.erase('stonework')
		WorldGen.set_block(rd,128,91,129,B.PLANKS)
		check(RegionIO.save_region(path,rd)==OK,'save failed')
		var loaded:=RegionIO.load_region(path)
		check(loaded.get('stonework',false)==modern and loaded.vault_version==3,'generation marker')
		check(rd.blocks==loaded.blocks and rd.heightmap==loaded.heightmap,'changed terrain')
		check(rd.mine_generated==loaded.mine_generated and rd.king_roads==loaded.king_roads,'lost mine or survey')
