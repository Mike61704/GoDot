extends 'res://tests/crown_wards_view.gd'
const Wards = preload('res://scripts/crown_wards.gd')
const B = Blocks.Id

func run():
	for cell in [Vector2i.ZERO,MARCH,CITY]:
		visit(cell)
		var district=live.homes[key]
		var deeds:=Wards.lots(live,key)
		var sizes:={}
		var ids:={}
		for lot in deeds:
			assert(lot.id.begins_with(key) and not ids.has(lot.id) and not lot.title.is_empty())
			ids[lot.id]=true
			sizes[lot.size]=true
			var at:=Vector3i(lot.bed.floor())
			assert(Blocks.is_solid(w.get_block_world(at.x,at.y-1,at.z)))
			for dy in 2: assert(w.get_block_world(at.x,at.y+dy,at.z)==B.AIR)
			assert(not district.nearby(lot.door).is_empty())
		print('CROWN_DEEDS ',key,' ',deeds)
		assert(sizes.has_all([0,1,2]),'Missing a tier on '+key)
		var residents := []
		for id in live.actors:
			if id.begins_with(key+'ward/'): residents.append(id)
		print('CROWN_NEIGHBORS ',key,' ',residents)
		assert(residents.size()>=2 and district.has_meta('crown_ruins'))
		var returned:={}
		for i in 460:
			live.clock+=.05
			for id in residents:
				live.resident(live.actors[id],.05)
				if live.actors[id].index==3: returned[id]=true
			district.tick(.05,.5,base)
		for id in residents:
			var a:Dictionary=live.actors[id]
			assert(returned.has(id),'%s failed to go indoors and return to the street at %s index=%d'%[id,a.node.position,a.index])
		var file:='user://ward'+key.trim_suffix('/')+'.gdr'
		assert(RegionIO.save_region(file,rd)==OK)
		live.populate(base+Vector3.RIGHT*175)
		await process_frame
		assert(Wards.lots(live,key).is_empty() and not is_instance_valid(district))
		for id in residents: assert(not live.actors.has(id))
		w.regions[cell]=RegionIO.load_region(file)
		live.populate(base)
		assert(Wards.lots(live,key)==deeds,'Lots moved after reload')
		w.free()
	for cell in [Vector2i.ZERO,Vector2i(1,2),Vector2i(13,13)]:
		visit(cell,1337)
		var sizes:={}
		for address in Wards.lots(live,key): sizes[address.size]=true
		print('ALTERNATE ',key,' sizes=',sizes)
		assert(sizes.has_all([0,1,2]))
		w.free()
	print('CROWN_WARDS_SITES_OK')
	quit()
