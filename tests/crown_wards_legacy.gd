extends 'res://tests/crown_wards_view.gd'
## In particular, do NOT identify a district by a single mineable block.
const Wards = preload('res://scripts/crown_wards.gd')
const B = Blocks.Id

func run():
	visit(Vector2i.ZERO)
	var all:=Wards.lots(live,key)
	var house:Dictionary=all[0]
	var at:=Vector3i(house.bed.floor())
	var keep:=all.slice(1)
	var wall:=Vector3i(house.door.floor())
	WorldGen.set_block(rd,wall.x,wall.y,wall.z-1,B.BRICK)
	assert(Wards.lots(live,key)==keep,'obstructed passage still listed')
	WorldGen.set_block(rd,wall.x,wall.y,wall.z-1,B.AIR)
	WorldGen.set_block(rd,wall.x,wall.y-1,wall.z+2,B.WATER)
	assert(Wards.lots(live,key)==keep,'removed doorstep still listed')
	WorldGen.set_block(rd,wall.x,wall.y-1,wall.z+2,B.ASHLAR)
	assert(Wards.lots(live,key)==all)
	live.populate(base+Vector3.RIGHT*180)
	await process_frame
	WorldGen.set_block(rd,wall.x,wall.y,wall.z,B.BRICK)
	var before:PackedByteArray=rd.blocks.duplicate()
	live.populate(base)
	assert(rd.blocks==before,'mount changed saved terrain')
	assert(Wards.lots(live,key)==keep,'sold a bricked-up house or moved its neighbors')
	assert(live.homes[key].nearby(house.door).is_empty())
	live.populate(base+Vector3.RIGHT*180)
	await process_frame
	WorldGen.set_block(rd,wall.x,wall.y,wall.z,B.AIR)
	live.decor.records[str(at)]=[519,house.bed.x,house.bed.y,house.bed.z,0.0]
	live.populate(base)
	assert(Wards.lots(live,key)==keep,'ignored saved furniture')
	live.decor.records.erase(str(at))
	live.populate(base+Vector3.RIGHT*180)
	await process_frame
	var own:Vector3=house.bed+Vector3(2,0,-3)
	live.decor.records[str(own)]=[519,own.x,own.y,own.z,0.0]
	live.populate(base)
	assert(Wards.lots(live,key)==all,'restored address changed')
	var prior_village=live.homes[key]
	w.regions[Vector2i.ZERO]=rd.duplicate()
	assert(Wards.lots(live,key).is_empty(),'listing from stale region')
	live.populate(base)
	await process_frame
	assert(not is_instance_valid(prior_village) and Wards.lots(live,key)==all)
	w.regions.erase(Vector2i.ZERO)
	live.populate(base)
	await process_frame
	assert(not live.homes.has(key) and Wards.lots(live,key).is_empty())
	w.free()
	print('CROWN_WARDS_LEGACY_OK')
	quit()
