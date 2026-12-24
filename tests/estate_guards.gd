extends 'res://tests/estate_live.gd'
## A quote is not a reservation. Mutate the world between Review and Pay.
func run():
	root.size=Vector2i(1280,720)
	await boot()
	desk=live.actors[POST].node.position
	await approach(desk,-1.8)
	var inv:PlayerInventory=w._inventory
	inv.gold=1250
	assert(w._save_player())
	var path:=inv._path()
	var original:=FileAccess.get_file_as_string(path)
	var position:Vector3=w.player.position
	var lot:Dictionary={id=TOWN+'rose',title='Rose Cottage',size=0,door=base+Vector3(11,0,4),bed=base+Vector3(11,0,8)}
	live.estates.source=listings
	await press(Bindings.key('interact'))
	assert(not paused and 'No vacant' in live.message)
	lots=[lot.duplicate()]
	w.player.view_yaw=0
	await physics_frame
	await process_frame
	assert('Steward' not in live.interact(w.player.position-Vector3.UP*.85,false))
	await approach(desk,-1.8)
	WorldGen.set_block(w.regions[Vector2i.ZERO],149,94,153,B.WATER)
	assert(not live.estates.clear(live,desk+Vector3.FORWARD),'Do not post a Steward in a flooded aisle')
	WorldGen.set_block(w.regions[Vector2i.ZERO],149,94,153,B.AIR)
	live.alarms[TOWN]=live.clock+5
	await press(Bindings.key('interact'))
	assert(not paused)
	live.alarms.clear()
	await press(Bindings.key('interact'))
	var panel=live.get_node('Estates')
	var actor:Dictionary=live.actors[POST]
	var bounds:AABB=live.body_bounds(actor,true)
	assert(bounds.end.z<.69,'The desk extended the Steward’s combat hitbox: '+str(bounds))
	var failures:=[]
	for reason in ['creative','alarm','gone','moved','price','out of range','gold','loading','replaced','blocked','save','unsafe floor','wall']:
		await click(panel.review)
		assert(panel.reviewing)
		match reason:
			'creative': inv.set_creative(true)
			'alarm': live.alarms[TOWN]=live.clock+5
			'gone': lots.clear()
			'moved': lots[0].bed+=Vector3.RIGHT
			'price': lots[0].size=2
			'out of range': w.player.position=base
			'gold': inv.gold-=1
			'loading': w.player_held_by_stream=true
			'replaced': live.actors[POST]=actor.duplicate()
			'blocked': actor.node.hide()
			'save': assert(DirAccess.make_dir_absolute(path+'.tmp')==OK)
			'unsafe floor': WorldGen.set_block(w.regions[Vector2i.ZERO],139,94,136,B.WATER)
			'wall': WorldGen.set_block(w.regions[Vector2i.ZERO],149,95,153,B.PLANKS)
		var balance:=inv.gold
		await click(panel.confirm)
		print('REFUSED ',reason,' ',panel.note.text)
		if inv.gold!=balance or inv.rewards.has('estate/'+lot.id) or FileAccess.get_file_as_string(path)!=original:
			failures.append(reason)
			break
		inv.set_creative(false)
		inv.gold=1250
		live.alarms.clear()
		lots=[lot.duplicate()]
		w.player.position=position
		w.player_held_by_stream=false
		live.actors[POST]=actor
		actor.node.show()
		if reason=='save': assert(DirAccess.remove_absolute(path+'.tmp')==OK)
		if reason=='unsafe floor': WorldGen.set_block(w.regions[Vector2i.ZERO],139,94,136,B.AIR)
		if reason=='wall': WorldGen.set_block(w.regions[Vector2i.ZERO],149,95,153,B.AIR)
	await press(KEY_ESCAPE)
	assert(not paused)
	if not failures.is_empty():
		print('ESTATE_UNSAFE_PAYMENT ',failures)
		quit(1)
		return
	assert(live.estates.buy(live,actor,lot)=='')
	assert(live.estates.buy(live,actor,lot)!='' and inv.gold==0)
	print('ESTATE_GUARDS_OK')
	quit()
