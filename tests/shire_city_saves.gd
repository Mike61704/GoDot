extends 'res://tests/crown_wards_view.gd'
## The same signed city, with and without the new district generation byte.
const Sites = preload('res://scripts/realm_sites.gd')
const City = preload('res://scripts/city55.gd')
const B = Blocks.Id

func run():
	visit(CITY)
	var old := Sites.plan(live.gen,CITY.x,CITY.y,Sites.STONEWORK)
	assert(not old.has('district_seed'))
	var fresh:Dictionary = rd
	var modern := _doors()
	var regenerated := WorldGen.generate_region(51708,CITY.x,CITY.y)
	assert(regenerated.blocks==fresh.blocks and regenerated.heightmap==fresh.heightmap)
	assert(regenerated.king_roads==fresh.king_roads)
	if '--prior' in OS.get_cmdline_user_args():
		# Full natural baseline captured before the district generator existed.
		regenerated=RegionIO.load_region('user://capital-before.gdr')
		assert(hash(regenerated.blocks)==1289252627 and hash(regenerated.heightmap)==4134914656)
	else:
		# Self-contained counterpart: a blank lawn and an actual old plan.
		regenerated.blocks.fill(0)
		regenerated.heightmap.fill(old.center.y)
		for i in 65536: regenerated.blocks[(i<<8)+old.center.y]=B.GRASS
		Sites.new().build(old,regenerated.blocks,regenerated.heightmap)
		regenerated.king_roads=[]
		assert(hash(regenerated.blocks)==2022403682 and hash(regenerated.heightmap)==3541265337)
	regenerated.shires=false
	print('OLD ',hash(regenerated.blocks),' ',hash(regenerated.heightmap))
	for version in [Sites.SHIRES,Sites.STONEWORK,3]:
		var region := fresh if version==Sites.SHIRES else regenerated.duplicate(true)
		region.stonework = version>=Sites.STONEWORK
		# Mining the old marker and adding a block must not choose the layout.
		var c:Vector3i=plan.center
		WorldGen.set_block(region,c.x,c.y-4,c.z,B.AIR)
		WorldGen.set_block(region,c.x+3,c.y+1,c.z-33,B.BRICK)
		var path := 'user://capital-%d.gdr'%version
		assert(RegionIO.save_region(path,region)==OK)
		w.regions.erase(CITY)
		live.populate(base+Vector3.RIGHT*200)
		await process_frame
		assert(not live.homes.has(key))
		live.free()
		live=Living.new()
		w.add_child(live)
		live.set_physics_process(false)
		w.regions[CITY]=RegionIO.load_region(path)
		live.populate(base)
		var loaded:Dictionary=w.regions[CITY]
		assert(Sites.revision(loaded)==version)
		assert(loaded.blocks==region.blocks and loaded.heightmap==region.heightmap)
		assert(loaded.king_roads==region.king_roads)
		var district=live.homes[key]
		assert(district.has_meta('city_trades')==(version==Sites.SHIRES))
		if version==Sites.SHIRES:
			assert(_doors()==modern)
		else:
			assert(_doors()!=modern)
			for p in City._lots(old.variety):
				assert(Vector3(p.x,0,p.y-signi(p.y)*3) in _doors())
		print('CITY_RELOAD revision=',version,' doors=',district.doors.size(),' roads=',loaded.king_roads.size())
	w.free()
	print('SHIRE_CITY_SAVES_OK')
	quit()

func _doors() -> Array:
	return live.homes[key].doors.map(func(door):return door.point)
