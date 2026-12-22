extends "res://tests/kiln_world.gd"

func run():
	if OS.get_environment('HORSE_AUDIO')=='1': set_meta('audio_probe',true)
	if DisplayServer.get_name()=='headless': root.size=Vector2i(1013,450)
	w.streaming=false
	w._save_base='user://use_'+str(Time.get_ticks_usec())
	w.rd=preload('res://tests/mesher_test.gd')._blank_rd()
	WorldRoot.set_ray_world(w.rd)
	root.add_child(w)
	var inv=PlayerInventory.new()
	inv.save_path_override=w._seed_save_dir().path_join('player_save.json')
	w.add_child(inv)
	w._inventory=inv
	w._inv_loaded=true
	inv.ensure_ready()
	w.player=preload('res://scenes/player.tscn').instantiate()
	w.player.external_drive=true
	w.player.position=Vector3(8.5,9.85,9)
	w.add_child(w.player)
	w.hud=GameHUD.new()
	w.hud.setup(w,w.player)
	w.add_child(w.hud)
	w.hud.attach_inventory(inv)
	var live=preload('res://scripts/living_world.gd').new()
	w._living=live
	w.add_child(live)
	live.set_physics_process(false)
	live.set_process(false)
	for x in range(1,16):
		for z in range(1,16): WorldGen.set_block(w.rd,x,8,z,Blocks.Id.STONE)
	await physics_frame
	inv.set_creative(false)
	var feet:=Vector3(8.5,9,6.5)
	var ride=live.horse_ride
	assert(ride.buy(live,feet))
	assert(not ride.buy(live,feet))
	var key=live.state.steeds.keys()[0]
	live.remove_actor(key)
	live.state=JSON.parse_string(FileAccess.get_file_as_string(live.path))
	ride.tick(live,feet)
	assert(live.actors.size()==1 and live.actors[key].node.position==feet)
	print('HORSE_PURCHASE_OK')
	live.add_actor('wild','animal','horse',Vector3(5.5,9,8.5))
	var wild=live.actors.wild.node
	var cam=w.player.camera()
	if DisplayServer.get_name()!='headless':
		var sun:=DirectionalLight3D.new()
		sun.rotation_degrees=Vector3(-48,36,0)
		sun.shadow_enabled=true
		w.add_child(sun)
		var floor_mesh:=MeshInstance3D.new()
		floor_mesh.mesh=BoxMesh.new()
		floor_mesh.mesh.size=Vector3(18,1,18)
		var mat:=StandardMaterial3D.new()
		mat.albedo_color=Color('73854e')
		floor_mesh.material_override=mat
		floor_mesh.position=Vector3(8,8.5,8)
		w.add_child(floor_mesh)
		cam.environment=Environment.new()
		cam.environment.background_mode=Environment.BG_COLOR
		cam.environment.background_color=Color('99c3e3')
		cam.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
		cam.environment.ambient_light_color=Color('cbd4e2')
	cam.look_at(wild.position+Vector3.UP*1.25)
	var p:Vector3=w.player.position-Vector3.UP*.85
	assert('lasso' in live.interact(p,false).to_lower())
	inv.add(641)
	assert(inv.select_item(641))
	press(Bindings.key("interact"))
	press(Bindings.key("interact"))
	assert(not live.state.steeds.has('wild'))
	press(Bindings.key("interact"))
	w.player.inventory_open=true
	ride.tick(live,p)
	w.player.inventory_open=false
	assert(ride.caught=='' and not live.state.steeds.has('wild'))
	WorldGen.set_block(w.rd,7,10,8,Blocks.Id.STONE)
	press(Bindings.key('interact'))
	assert(ride.caught=='')
	WorldGen.set_block(w.rd,7,10,8,Blocks.Id.AIR)
	press(Bindings.key('interact'))
	assert(wild.has_node('Body/Neck/Halter'))
	for beat in 2:
		live.clock+=.75
		ride.tick(live,p)
		assert('NOW' in live.interact(p,false))
		if beat==0: await snap('lasso',live)
		press(Bindings.key("interact"))
	assert(live.state.steeds.has('wild') and inv.has(641))
	for item in [642,640]:
		inv.add(item,2)
		assert(inv.select_item(item))
		press(Bindings.key("interact"))
		press(Bindings.key("interact"))
		assert(inv.count_of(item)==1)
	assert(wild.has_node('Body/Saddle'))
	print('HORSE_LASSO_OK')
	w.player.view_yaw=0
	w.player.view_pitch=-.12
	assert(ride.mounted and cam.position.y>1.6)
	cam.rotation.y=0
	Input.action_press('move_forward')
	w.player.external_drive=false
	for i in 10: w.player._physics_process(1.0/60)
	w.player.external_drive=true
	Input.action_release('move_forward')
	assert(wild.position.z<7.4 and live.state.steeds.wild.xp>1)
	assert(absf(wild.get_node('Body/FrontLeft').rotation.z)>.01)
	await snap('ride',live)
	var stop:Vector3=wild.position
	press(Bindings.key('interact'))
	assert(not ride.mounted and cam.position.y==.75 and w.player.position.distance_to(stop)>1.1)
	print('HORSE_RIDE_OK')
	var post:=Vector3i(3,9,7)
	inv.add(624)
	assert(inv.select_item(624))
	assert(live.decor.place(624,post,Vector3.FORWARD,w.player.position))
	await physics_frame
	cam.look_at(stop+Vector3.UP*1.25)
	assert(inv.select_item(641))
	press(Bindings.key('interact'))
	assert(live.state.steeds.wild.post==str(post) and not ride.mounted)
	live.remove_actor('wild')
	live.state=JSON.parse_string(FileAccess.get_file_as_string(live.path))
	live.state.steeds.broken={'feet':[null]}
	live.add_actor('wild','animal','horse',Vector3(10,9,10))
	ride.tick(live,stop)
	wild=live.actors.wild.node
	assert(wild.position.is_equal_approx(stop) and wild.has_node('Body/Saddle') and wild.has_node('Tether'))
	assert(live.actors.size()==2)
	if DisplayServer.get_name()!='headless':
		var rest:Transform3D=cam.global_transform
		cam.global_position=stop+Vector3(-2.3,2.3,-3.5)
		cam.look_at(stop+Vector3(-.65,1,0))
		await snap('hitch',live)
		cam.global_transform=rest
	press(Bindings.key('interact'))
	assert(live.state.steeds.wild.post=='')
	print('HORSE_HITCH_OK')
	inv.select_item(640)
	w.player.touch_mode=true
	var pad=preload('res://scripts/touch_controls.gd').new()
	w.add_child(pad)
	for down in [true,false]:
		var tap:=InputEventScreenTouch.new()
		tap.position=pad.zones.interact.get_center()
		tap.pressed=down
		root.push_input(tap,true)
	await process_frame
	await physics_frame
	assert(ride.mounted and 'Interact' in live.interact(p,false))
	var data:Dictionary=live.state.steeds.wild
	for y in [9,10]: WorldGen.set_block(w.rd,5,y,5,Blocks.Id.STONE)
	w.player.touch_move=Vector2.UP
	for i in 20: ride.drive(w.player,1.0/60)
	var blocked:Vector3=wild.position
	var earned:float=data.xp
	for i in 5: ride.drive(w.player,1.0/60)
	assert(wild.position==blocked and blocked.y==9 and earned==data.xp)
	data.xp=79.95
	w.player.touch_move=Vector2.DOWN
	ride.drive(w.player,1.0/60)
	assert(data.xp>=80)
	var pos:Vector3=wild.position
	ride.drive(w.player,1.0/60)
	assert(wild.position.distance_to(pos)>pos.distance_to(blocked))
	w.player.touch_move=Vector2.UP
	for i in 4: ride.drive(w.player,1.0/60)
	assert(wild.position.y==11)
	live.save()
	live.remove_actor('wild')
	live.state=JSON.parse_string(FileAccess.get_file_as_string(live.path))
	ride.tick(live,w.player.position-Vector3.UP*.85)
	assert(live.actors.has('wild') and live.actors.wild.node.position.y==11)
	press(Bindings.key('interact'))
	assert(ride.mounted and 'safe footing' in live.message)
	wild=live.actors.wild.node
	w.player.touch_move=Vector2.DOWN
	for i in 8: ride.drive(w.player,1.0/60)
	w.player.touch_move=Vector2.ZERO
	assert(wild.position.y==9 and wild.position.z>6.39 and ride.mounted)
	assert(w.player.position.is_equal_approx(wild.position+Vector3.UP*.85))
	press(Bindings.key('interact'))
	assert(not ride.mounted and cam.position.y==.75)
	print('HORSE_DESCENT_OK')
	var ground:Vector3=w.player.position
	live.origin=Vector3(13,9.85,13)
	for lethal in [false,true]:
		w.player.position=ground
		cam.look_at(wild.position+Vector3.UP*1.25)
		press(Bindings.key('interact'))
		assert(ride.mounted)
		if lethal:
			live.damage(999,'Mounted defeat')
			assert(not ride.mounted and w.player.position==live.origin)
		else:
			w.player.position=live.origin
		press(Bindings.key('interact'))
		assert(not ride.mounted and cam.position.y==.75 and w.player.position==live.origin)
	print('HORSE_DETACH_OK')
	if has_meta('audio_probe'):
		for cue in ['trail.lasso','trail.saddle','trail.hooves']:
			assert(preload('res://scripts/play_audio.gd').notes.has(cue))
		await create_timer(2).timeout
		print('HORSE_AUDIO_OK')
	print('HORSE_TRAINING_OK')
	w.free()
	quit()

func snap(id:String,live):
	if DisplayServer.get_name()=='headless': return
	live.label.text=live.interact(w.player.position-Vector3.UP*.85,false)
	await process_frame
	await RenderingServer.frame_post_draw
	var file:=OS.get_environment('APPDATA')+'/horse_'+id+'.png'
	print('RIDE_FRAME ',file,' ',root.get_texture().get_image().save_png(file))
