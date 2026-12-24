extends 'res://tests/estate_home.gd'
## Face the furnished bed, not the standing column on the deed.
func bedside(lot:Dictionary) -> String:
	w.player.position=lot.bed+Vector3(0,.86,0)
	w.player.velocity=Vector3.ZERO
	w.player.view_yaw=PI/2
	w.player.view_pitch=-.55
	for frame in 8: await physics_frame
	var prompt:String=live.interact(w.player.position-Vector3.UP*.85,false)
	print('ESTATE_BEDSIDE ',lot.title,' feet=',lot.bed,' prompt=',prompt)
	return prompt

func run():
	root.size=Vector2i(1280,720)
	await boot()
	assert(w.player.touch_mode==OS.get_cmdline_user_args().has('--touch'))
	w._time=.5
	w._cycle_on=false
	desk=live.actors[POST].node.position
	lots=live.estates.source.call(live,TOWN)
	var hall:Dictionary=lots.front()
	var cottage:Dictionary=lots.filter(func(l):return '/yard/' in l.id).front()
	var inv:PlayerInventory=w._inventory
	var old:Vector3=base+Vector3(9,.52,28.3)
	live.state[Beds.CLAIM]=[old.x,old.y,old.z]
	var prompt:=await bedside(hall)
	assert(not 'Set home' in prompt)
	await press(Bindings.key('interact'))
	assert(Beds._saved(live)==old)
	await approach(desk,-1.8)
	inv.gold=PRICE[hall.size]+PRICE[cottage.size]
	for lot in [hall,cottage]: assert(live.estates.buy(live,live.actors[POST],lot)=='')
	assert(Beds._saved(live)==old and inv.gold==0)
	prompt=await bedside(hall)
	await capture('estate_bed')
	if w.player.touch_mode: await zone('interact')
	else: await press(Bindings.key('interact'))
	print('ESTATE_USE ',live.message,' saved=',Beds._saved(live),' expected=',hall.bed)
	if not 'Set home' in prompt or Beds._saved(live)!=hall.bed:
		print('ESTATE_BED_MISSING')
		quit(1)
		return
	assert(live.message.begins_with('Home set') and live.state[Beds.CLAIM]=='estate/'+hall.id)
	await photo('confirmed')
	assert('Respawn point' in await bedside(hall))
	await press(Bindings.key('interact'))
	assert(Beds._saved(live)==hall.bed and inv.gold==0)
	assert(w._save_player())
	w.flush_dirty()
	w.queue_free()
	await process_frame
	await process_frame
	await boot()
	assert(Beds._saved(live)==hall.bed)
	inv=w._inventory
	var deed:String='estate/'+cottage.id
	var receipt=inv.rewards[deed]
	inv.rewards[deed]=inv.rewards['estate/'+hall.id]
	assert(not 'Set home' in await bedside(cottage))
	await press(Bindings.key('interact'))
	assert(Beds._saved(live)==hall.bed)
	inv.rewards[deed]=receipt
	assert('Set home' in await bedside(cottage))
	# The cottage is still visible, but the changed lawn prevents remount.
	var lawn:=Vector3i(cottage.bed.floor())+Vector3i(3,0,0)
	assert(w.get_block_world(lawn.x,lawn.y,lawn.z)==B.AIR)
	w.edit_block(lawn.x,lawn.y,lawn.z,B.STONE)
	assert(not live.estates.source.call(live,TOWN).has(cottage))
	await press(Bindings.key('interact'))
	print('ESTATE_STALE saved=',Beds._saved(live),' previous=',hall.bed)
	assert(Beds._saved(live)==hall.bed)
	w.edit_block(lawn.x,lawn.y,lawn.z,B.AIR)
	assert('Set home' in await bedside(cottage))
	w.player.view_yaw=-PI/2
	for i in 3: await physics_frame
	assert(not 'Set home' in live.interact(w.player.position-Vector3.UP*.85,false))
	assert('Set home' in await bedside(cottage))
	# An obstruction at ankle height leaves a clear sightline to the bed.
	var stop:=StaticBody3D.new()
	var box:=CollisionShape3D.new()
	box.shape=BoxShape3D.new()
	box.shape.size=Vector3(.1,.2,.1)
	stop.add_child(box)
	stop.position=cottage.bed+Vector3(0,.2,0)
	root.add_child(stop)
	await physics_frame
	await press(Bindings.key('interact'))
	assert(Beds._saved(live)==hall.bed and 'No safe space' in live.message)
	stop.free()
	await physics_frame
	assert(DirAccess.make_dir_absolute(live.path+'.tmp')==OK)
	await press(Bindings.key('interact'))
	assert(Beds._saved(live)==hall.bed and 'Could not save' in live.message)
	assert(DirAccess.remove_absolute(live.path+'.tmp')==OK)
	await pad(JOY_BUTTON_X)
	assert(Beds._saved(live)==cottage.bed and inv.gold==0)
	await approach(desk,-1.8)
	await defeat()
	assert(w.player.position.distance_to(cottage.bed+Vector3.UP*.86)<.1)
	print('ESTATE_BED_OK respawn=',w.player.position)
	quit()
