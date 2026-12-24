extends 'res://tests/writ_live.gd'

const HOME := '(0, 0)/'
func run():
	campaign_seed = 51708
	await boot()
	var homes = live.homes[HOME]
	print('CROWN_START ',base,' doors ',homes.doors.size())
	assert(homes.has_meta('crown_wards'),'No furnished residential street off Guild Street')
	var wards = load('res://scripts/crown_wards.gd')
	var listed:Array = wards.lots(live,HOME)
	assert(not listed.is_empty(),'No vacant dwelling registered')
	var lot:Dictionary = listed[0]
	print('CROWN_DOOR ',lot)
	assert(lot.id.begins_with(HOME) and lot.title!='')
	var feet:=Vector3i(lot.bed.floor())
	assert(Blocks.is_solid(w.get_block_world(feet.x,feet.y-1,feet.z)))
	for y in 2: assert(w.get_block_world(feet.x,feet.y+y,feet.z)==B.AIR)
	assert(not w._torch_cells.has(feet))
	w._torch_cells[feet]=true
	assert(not wards.lots(live,HOME).has(lot),'occupied bed still listed')
	w._torch_cells.erase(feet)
	assert(wards.lots(live,HOME)==listed)
	await approach(lot.door,1.2)
	assert('Open' in live.interact(w.player.position-Vector3.UP*.85,false))
	assert('Close' in live.interact(w.player.position-Vector3.UP*.85,true))
	for i in 30: await physics_frame
	assert(homes.nearby(lot.door).open)
	w.queue_free()
	await process_frame
	await process_frame
	print('CROWN_WARDS_OK')
	quit()