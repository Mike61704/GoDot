extends 'res://tests/estate_live.gd'
## A deed survives both an interrupted change of home and an evicted region.
const Beds=preload('res://scripts/royal_beds.gd')
const Home=preload('res://scripts/home_spawn.gd')

func run():
	root.size=Vector2i(1280,720)
	await boot()
	desk=live.actors[POST].node.position
	await approach(desk,-1.8)
	var actor:Dictionary=live.actors[POST]
	var inv:PlayerInventory=w._inventory
	var wards:=OS.get_cmdline_user_args().has('--wards')
	if wards:
		lots=live.estates.source.call(live,TOWN)
		assert(not lots.is_empty(),'Missing starter ward integration')
	else:
		lots=[{id=TOWN+'rose',title='Rose Cottage',size=0,door=base+Vector3(11,0,4),bed=base+Vector3(19,0,23)}]
		live.estates.source=listings
	var lot:Dictionary=lots[0]
	var feet:Vector3=lot.bed
	inv.gold=PRICE[lot.size]
	var guest:Vector3=base+Vector3(9,.52,28.3)
	live.state[Beds.CLAIM]=[guest.x,guest.y,guest.z]
	assert(live.try_save())
	var storage:=feet+Vector3(2,0,-3)
	if wards:
		# Larkspur Hall: keep the route and bedside clear throughout.
		assert(lot.size==2 and lot.door.z>feet.z)
		var wall:=Vector3i(lot.door.floor())+Vector3i(5,0,-5)
		var block:int=w.get_block_world(wall.x,wall.y,wall.z)
		assert(Blocks.is_solid(block))
		WorldGen.set_block(w.regions[Vector2i.ZERO],wall.x,wall.y,wall.z,B.AIR)
		var listed:bool=live.estates.source.call(live,TOWN).has(lot)
		var error:String=live.estates.buy(live,actor,lot)
		print('ESTATE_WALL listed=',listed,' refusal=',error,' gold=',inv.gold)
		assert(not listed and not error.is_empty() and inv.gold==PRICE[lot.size] and not inv.rewards.has('estate/'+lot.id))
		WorldGen.set_block(w.regions[Vector2i.ZERO],wall.x,wall.y,wall.z,block)
		live.decor.records[str(Vector3i(storage.floor()))]=[519,storage.x,storage.y,storage.z,0.0]
	assert(live.estates.buy(live,actor,lot)=='')
	if wards:
		var side:=feet+Vector3(1,0,3)
		var key:=str(Vector3i(side.floor()))
		live.decor.records[key]=[519,side.x,side.y,side.z,0.0]
		assert(not live.estates.source.call(live,TOWN).has(lot))
		assert(not live.estates.bind_home(live,actor,lot).is_empty())
		live.decor.records.erase(key)
	assert(Beds._saved(live)==guest)
	await press(Bindings.key('interact'))
	var card=live.get_node('Estates').card
	if not card.has_node('Bind'):
		print('ESTATE_MISSING: no way to set an owned home as respawn')
		quit(1)
		return
	var bind:Button=card.get_node('Bind')
	assert(bind.visible)
	assert(DirAccess.make_dir_absolute(live.path+'.tmp')==OK)
	await click(bind)
	assert(Beds._saved(live)==guest and bind.visible)
	assert(DirAccess.remove_absolute(live.path+'.tmp')==OK)
	await click(bind)
	assert(Beds._saved(live)==feet and not bind.visible)
	assert(live.wayfinder.markers(live).any(func(m):return m.id=='home' and m.pos==Vector2(feet.x,feet.z)))
	await press(KEY_ESCAPE)
	var away:Vector3=w.player.position
	w.flush_dirty()
	w.queue_free()
	await process_frame
	await process_frame
	await boot()
	assert(w.player.position.distance_to(away)<.2,'normal resume must not warp to the property')
	inv=w._inventory
	assert(inv.gold==0 and inv.rewards.has('estate/'+lot.id) and Beds._saved(live)==feet)
	if wards:
		assert(live.decor.records.has(str(Vector3i(storage.floor()))))
		assert(live.estates.source.call(live,TOWN).has(lot),'storage bay invalidated the purchased home on reload')
	var claim=live.state[Beds.CLAIM]
	assert(inv.rewards.has(claim),'living save should reference the receipt')
	var deed=inv.rewards[claim]
	inv.rewards.erase(claim)
	assert(Beds._saved(live)==Vector3.INF and Home.spawn(live)==null)
	for bad in [true,{},[0.5,INF,0.5],[0,'bad',0],[1,300,4]]:
		inv.rewards[claim]=bad
		assert(Beds._saved(live)==Vector3.INF)
	inv.rewards[claim]=deed
	live.set_physics_process(false)
	w.player.external_drive=true
	live.origin=away
	var expected:=feet+Vector3.UP*.86
	await defeat()
	assert(w.player.position.distance_to(expected)<.1,'death must resolve to the purchased column, not an adjacent prop')
	w.unload_margin=0
	w.player.position=Vector3(450.5,96,120.5)
	for frame in 60:
		await physics_frame
		if not w.regions.has(Vector2i.ZERO): break
	assert(not w.regions.has(Vector2i.ZERO))
	await defeat()
	assert(w.player.position.distance_to(expected)<.1 and w.regions.has(Vector2i.ZERO))
	print('ESTATE_REMOTE ',w.player.position)
	w.edit_block(floori(feet.x),floori(feet.y)+1,floori(feet.z),B.PLANKS)
	await defeat()
	assert(w.player.position.distance_to(away)<.1,'blocked home must fall back, never bury the player')
	assert(inv.rewards.has(claim))
	print('ESTATE_HOME_OK')
	quit()

func defeat():
	live.hurt_until=-1
	live.damage(1000,'Estate test')
	for frame in 600:
		await physics_frame
		if not w.player_held_by_stream: break
	assert(not w.player_held_by_stream and live.health==live.max_health)
