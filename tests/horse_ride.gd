extends "res://tests/kiln_world.gd"

func setup_field():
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

func run():
	await setup_field()
	var live=w._living
	var inv=w._inventory
	var feet:=Vector3(8.5,9,6.5)
	var ride=live.horse_ride
	assert(ride.profile(live).is_empty())
	assert(ride.buy(live,feet))
	assert(not ride.buy(live,feet))
	assert(ride.has_method('profile'),'K screen needs the training profile')
	var recruit:Dictionary=ride.profile(live)
	assert(recruit.level==1 and recruit.xp==0 and recruit.threshold==80)
	assert(recruit.speed>0 and recruit.jump>1 and not recruit.name.is_empty())
	assert(not recruit.saddled and not recruit.tied)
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
		floor_mesh.mesh.size=Vector3(11,1,18)
		var mat:=StandardMaterial3D.new()
		mat.albedo_color=Color('73854e')
		floor_mesh.material_override=mat
		floor_mesh.position=Vector3(4.5,8.5,8)
		w.add_child(floor_mesh)
		for z in [2.5,13.5]:
			var bank:=MeshInstance3D.new()
			bank.mesh=BoxMesh.new()
			bank.mesh.size=Vector3(7,1,7)
			bank.position=Vector3(13.5,8.5,z)
			bank.material_override=mat
			w.add_child(bank)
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
	press(Bindings.key('interact'))
	assert(ride.caught=='','Interact must not start a lasso cast')
	live.guarding=true
	assert(ride.gear_hint(live,p,true)=='' and ride.caught=='','Shield blocks gear use')
	live.guarding=false
	assert('RMB' in ride.gear_hint(live,p,false))
	use_gear()
	assert(ride.caught=='wild','Use must start a lasso cast')
	use_gear()
	assert(ride.caught=='' and not live.state.steeds.has('wild'))
	use_gear()
	w.player.inventory_open=true
	ride.tick(live,p)
	w.player.inventory_open=false
	assert(ride.caught=='' and not live.state.steeds.has('wild'))
	WorldGen.set_block(w.rd,7,10,8,Blocks.Id.STONE)
	use_gear()
	assert(ride.caught=='')
	WorldGen.set_block(w.rd,7,10,8,Blocks.Id.AIR)
	use_gear()
	assert(wild.has_node('Body/Neck/Halter'))
	for beat in 2:
		live.clock+=.75
		ride.tick(live,p)
		assert('NOW' in ride.gear_hint(live,p,false))
		if beat==0: await snap('lasso',live)
		use_gear()
	assert(live.state.steeds.has('wild') and inv.has(641))
	for item in [642,640]:
		inv.add(item,2)
		assert(inv.select_item(item))
		use_gear()
		use_gear()
		assert(inv.count_of(item)==1)
	assert(not ride.mounted)
	press(Bindings.key('interact'))
	assert(wild.has_node('Body/Saddle'))
	print('HORSE_LASSO_OK')
	w.player.view_yaw=0
	w.player.view_pitch=-.12
	assert(ride.mounted and cam.position.y>1.6)
	cam.rotation.y=0
	var takeoff:Vector3=wild.position
	WorldGen.set_block(w.rd,5,12,8,Blocks.Id.STONE)
	Input.action_press('jump')
	ride.drive(w.player,1.0/60)
	assert(wild.position==takeoff,'rider must not clip a low ceiling')
	Input.action_release('jump')
	ride.drive(w.player,1.0/60)
	WorldGen.set_block(w.rd,5,12,8,Blocks.Id.AIR)
	var settings:=SettingsStore.current()
	var old_jump:=Bindings.key('jump')
	settings['keys/jump']=KEY_J
	Bindings.apply()
	assert('J Jump' in ride.hint(live,p,false))
	var leap:=InputEventKey.new()
	leap.keycode=KEY_J
	leap.pressed=true
	Input.parse_input_event(leap)
	Input.flush_buffered_events()
	w.player.external_drive=false
	for i in 16: w.player._physics_process(1.0/60)
	w.player.external_drive=true
	assert(wild.position.y>takeoff.y+1,'Jump must lift both horse and rider')
	assert(w.player.position.is_equal_approx(wild.position+ride.HIP))
	assert('Dismount' not in ride.hint(live,p,false),'Hide dismount prompt while airborne')
	press(Bindings.key('interact'))
	assert(ride.mounted and 'land' in live.message.to_lower())
	for i in 60: ride.drive(w.player,1.0/60)
	assert(wild.position.is_equal_approx(takeoff),'holding Jump must not bounce')
	leap=leap.duplicate()
	leap.pressed=false
	Input.parse_input_event(leap)
	Input.flush_buffered_events()
	settings['keys/jump']=old_jump
	Bindings.apply()
	print('HORSE_JUMP_OK')
	Input.action_press('move_forward')
	w.player.external_drive=false
	for i in 19: w.player._physics_process(1.0/60)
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
	use_gear()
	assert(live.state.steeds.wild.post=='' and not ride.mounted,'Aim at a post, not the horse')
	press(Bindings.key('interact'))
	assert(ride.mounted and live.state.steeds.wild.post=='','F rides even with lasso near a post')
	press(Bindings.key('interact'))
	var post_box:AABB=live.decor.box_for(live.decor.records[str(post)])
	cam.look_at(post_box.get_center())
	var at:Vector3=w.player.position-ride.HIP
	WorldGen.set_block(w.rd,4,10,7,Blocks.Id.STONE)
	assert(ride.gear_hint(live,at,false).is_empty(),'Do not tie a rope through a wall')
	WorldGen.set_block(w.rd,4,10,7,Blocks.Id.AIR)
	assert('Tie' in ride.gear_hint(live,at,false))
	assert(ride.command(live,'Follow','wild'))
	use_gear()
	assert(live.state.steeds.wild.post==str(post) and not ride.mounted)
	assert(not live.state.steeds.wild.follow and not ride.command(live,'Follow','wild'))
	live.remove_actor('wild')
	live.state=JSON.parse_string(FileAccess.get_file_as_string(live.path))
	live.state.steeds.broken={'feet':[null]}
	live.add_actor('wild','animal','horse',Vector3(10,9,10))
	ride.tick(live,stop)
	wild=live.actors.wild.node
	assert(wild.position.is_equal_approx(stop) and wild.has_node('Body/Saddle') and wild.has_node('Tether'))
	assert(live.actors.size()==2 and ride.profile(live).tied)
	if DisplayServer.get_name()!='headless':
		var rest:Transform3D=cam.global_transform
		cam.global_position=stop+Vector3(-2.3,2.3,-3.5)
		cam.look_at(stop+Vector3(-.65,1,0))
		await snap('hitch',live)
		cam.global_transform=rest
	cam.look_at(stop+Vector3.UP*1.25)
	press(Bindings.key('interact'))
	assert(live.state.steeds.wild.post==str(post) and not ride.mounted)
	cam.look_at(post_box.get_center())
	w.player.touch_mode=true
	var pad=preload('res://scripts/touch_controls.gd').new()
	pad.name='HorseTouch'
	w.add_child(pad)
	assert('Use' in ride.gear_hint(live,at,false) and 'Untie' in ride.gear_hint(live,at,false))
	use_gear()
	assert(live.state.steeds.wild.post=='')
	cam.look_at(stop+Vector3.UP*1.25)
	print('HORSE_HITCH_OK')
	inv.select_item(640)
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
	data.xp=79.995
	w.player.touch_move=Vector2.DOWN
	ride.drive(w.player,1.0/60)
	assert(data.xp>=80)
	var trained:Dictionary=ride.profile(live)
	assert(trained.level==2 and trained.threshold==240 and trained.xp>=80)
	assert(trained.saddled and trained.speed>recruit.speed and trained.jump>recruit.jump)
	var pos:Vector3=wild.position
	ride.drive(w.player,1.0/60)
	assert(wild.position.distance_to(pos)>pos.distance_to(blocked))
	w.player.touch_move=Vector2.UP
	for i in 12: ride.drive(w.player,1.0/60)
	assert(wild.position.y==11)
	live.save()
	live.remove_actor('wild')
	live.state=JSON.parse_string(FileAccess.get_file_as_string(live.path))
	ride.tick(live,w.player.position-Vector3.UP*.85)
	assert(live.actors.has('wild') and live.actors.wild.node.position.y==11)
	assert(ride.profile(live).level==2 and ride.profile(live).jump==trained.jump)
	press(Bindings.key('interact'))
	assert(ride.mounted and 'safe footing' in live.message)
	wild=live.actors.wild.node
	w.player.touch_move=Vector2.DOWN
	for i in 25: ride.drive(w.player,1.0/60)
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
			var anchor:Vector3=wild.position
			for down in [true,false]:
				var jump:=InputEventScreenTouch.new()
				jump.position=pad.zones.jump.get_center()
				jump.pressed=down
				root.push_input(jump,true)
				if down:
					for i in 22: ride.drive(w.player,1.0/60)
			assert(wild.position.y>anchor.y+2,'training improves actual jump height')
			live.damage(999,'Mounted defeat')
			assert(not ride.mounted and w.player.position==live.origin and wild.position==anchor)
		else:
			w.player.position=live.origin
		press(Bindings.key('interact'))
		assert(not ride.mounted and cam.position.y==.75 and w.player.position==live.origin)
	pad.free()
	w.player.touch_mode=false
	print('HORSE_DETACH_OK')
	assert(await gap_run(live))
	assert(await follow_run(live))
	assert(await follow_wall_run(live))
	assert(await follow_corridor_run(live))
	assert(await canopy_run(live))
	if has_meta('audio_probe'):
		for cue in ['trail.lasso','trail.saddle','rpg.hoof','rpg.neigh','rpg.snort']:
			assert(preload('res://scripts/play_audio.gd').deadlines.has(cue),'Missing playback: '+cue)
		await create_timer(2).timeout
		print('HORSE_AUDIO_OK')
	print('HORSE_INPUT_OK')
	print('HORSE_TRAINING_OK')
	w.free()
	quit()

func use_gear():
	for down in [true,false]:
		if w.player.touch_mode:
			var tap:=InputEventScreenTouch.new()
			tap.position=w.get_node('HorseTouch').zones.use.get_center()
			tap.pressed=down
			root.push_input(tap,true)
		else:
			var click:=InputEventMouseButton.new()
			click.button_index=MOUSE_BUTTON_RIGHT
			click.pressed=down
			root.push_input(click,true)

func canopy_run(live):
	var ride=live.horse_ride
	for x in range(32,48):
		for z in range(48,64): WorldGen.set_block(w.rd,x,8,z,Blocks.Id.GRASS)
	var tree:=WorldGen.tree_shape(0)
	for offset in tree:
		WorldGen.set_block(w.rd,40+offset.x,9+offset.y,54+offset.z,tree[offset])
	for z in range(53,56): WorldGen.set_block(w.rd,38,11,z,Blocks.Id.LEAF)
	WorldGen.set_block(w.rd,38,11,50,Blocks.Id.STONE)
	var geo:=WorldRoot.build_column_geometry(w.rd,2,3)
	var ground:=StaticBody3D.new()
	var mesh:=MeshInstance3D.new()
	mesh.mesh=geo.mesh
	var shape:=CollisionShape3D.new()
	shape.shape=geo.shape
	ground.add_child(mesh)
	ground.add_child(shape)
	w.add_child(ground)
	await physics_frame
	var start:=Vector3(38.5,9,59.5)
	assert(ride.buy(live,start))
	var key:String=live.state.steeds.keys().back()
	live.state.steeds[key].saddle=true
	assert(ride.command(live,'Follow',key))
	w.player.position=start+Vector3(0,.85,1.45)
	w.player.view_yaw=0
	var cam:Camera3D=w.player.camera()
	cam.look_at(start+Vector3.UP*1.25)
	ride.tick(live,start)
	press(Bindings.key('interact'))
	assert(ride.mounted and not ride.command(live,'Wait',key))
	var horse:Node3D=live.actors[key].node
	Input.action_press('move_forward')
	var ducked:=false
	for i in 88:
		ride.drive(w.player,1.0/60)
		if not ducked and horse.position.z<55:
			assert(cam.global_position.y<11,'Keep the view below the leaves')
			await snap('under_leaves',live)
			await side_view(live,horse,'duck')
			ducked=true
	Input.action_release('move_forward')
	assert(ducked and horse.position.z<52,'Cross under a rooted tree')
	assert(horse.position.z>=51.39 and horse.position.y==9 and cam.global_position.y>11,'Stop at the stone lintel')
	assert(w.get_block_world(38,11,54)==Blocks.Id.LEAF and w.get_block_world(38,11,50)==Blocks.Id.STONE)
	press(Bindings.key('interact'))
	assert(not ride.mounted and ride.profile(live,key).follow)
	assert(ride.command(live,'Wait',key))
	# Isolate non-voxel building geometry from the tree's solid leaf mesh.
	preload('res://scripts/village_homes.gd').collider(w,Vector3(35.5,10.5,53),Vector3(3,3,.1))
	await physics_frame
	for x in [35.5,40.5]:
		var here:=Vector3(x,9,59.5)
		var move:=preload('res://scripts/horse_ride_motion.gd').new()
		for i in 80: here=move.advance(live,here,Vector3.FORWARD*10,.05,2,2.5)
		assert(here.z>53.3 and here.z<59 and here.y==9,'Solid house and trunk block a trained horse')
	WorldGen.set_block(w.rd,34,11,60,Blocks.Id.LEAF)
	assert(not ride._clear(live,Vector3(34.5,9,60.5),.39,true),'An isolated leaf roof is not a tree')
	print('HORSE_CANOPY_OK ',horse.position)
	return true

func follow_run(live):
	var ride=live.horse_ride
	for x in range(18,56):
		for z in range(12,40): WorldGen.set_block(w.rd,x,8,z,Blocks.Id.GRASS)
	var start:=Vector3(22.5,9,26.5)
	var owner:=Vector3(43.5,9,26.5)
	w.player.position=owner+ride.HIP
	assert(ride.buy(live,start))
	var key:String=live.state.steeds.keys().back()
	var horse:Node3D=live.actors[key].node
	assert(ride.command(live,'Follow',key))
	for z in range(25,28):
		for y in range(9,13): WorldGen.set_block(w.rd,28,y,z,Blocks.Id.LOG)
	if DisplayServer.get_name()!='headless':
		var geo:=WorldRoot.build_column_geometry(w.rd,1,1)
		var field:=MeshInstance3D.new()
		field.mesh=geo.mesh
		w.add_child(field)
	var leg:=horse.get_node('Body/FrontLeft')
	var swing:=0.0
	var around:=false
	var audio=preload('res://scripts/play_audio.gd')
	if has_meta('audio_probe'): audio.deadlines.erase('rpg.hoof')
	for i in 240:
		live.clock+=1.0/60
		var prev:=horse.position
		ride.tick(live,owner)
		var q:=horse.position
		var head:Vector3=horse.get_node('Body/Neck/Head').global_position
		assert(w.get_block_world(floori(head.x),floori(head.y),floori(head.z))!=Blocks.Id.LOG,'Head inside trunk %s / %s' % [head,q])
		assert(q.distance_to(prev)<.21 and q.y==9,'No snapping on a local trail')
		if q.x>27.61 and q.x<29.39:
			assert(q.z<=24.61 or q.z>=28.39,'Horse walked through a trunk')
			around=true
		swing=maxf(swing,absf(leg.rotation.z))
		if i in [20,29]: await side_view(live,horse,'follow_'+str(i))
		if i==22:
			assert(q.x>start.x+.1 and swing>.05,'Follow must move and bend its legs')
	assert(around and horse.position.distance_to(owner)>=6 and horse.position.distance_to(owner)<=9)
	assert(is_zero_approx(leg.rotation.z) and live.state.steeds[key].xp==0)
	if has_meta('audio_probe'):
		assert(audio.deadlines.has('rpg.hoof'),'Stride should produce an audible hoof contact')
	var parked:=horse.position
	w.flush_dirty()
	live.remove_actor(key)
	live.state=JSON.parse_string(FileAccess.get_file_as_string(live.path))
	ride.tick(live,owner)
	assert(live.state.steeds[key].follow and live.actors[key].node.position.is_equal_approx(parked))
	assert(ride.command(live,'Wait',key))
	for i in 60:
		live.clock+=1.0/60
		ride.tick(live,start)
	assert(live.actors[key].node.position.is_equal_approx(parked))
	print('HORSE_FOLLOW_OK gap=',parked.distance_to(owner),' swing=',swing)
	assert(ride.command(live,'Follow',key))
	live.remove_actor(key)
	var other:='stable/0'
	assert(ride.command(live,'Follow',other))
	var second:Node3D=live.actors[other].node
	var old_feet:Array=live.state.steeds[key].feet.duplicate()
	# The original region is gone. First try a void, then loaded ground in
	# another region. One horse needs a fresh actor; the second is still live.
	var remote:=owner+Vector3(-512,0,256)
	w.streaming=true
	w.regions[Vector2i(-2,1)]=preload('res://tests/mesher_test.gd')._blank_rd()
	WorldRoot.worlds_ref=w.regions
	w.player.position=remote+ride.HIP
	live.clock+=1
	ride.tick(live,remote)
	assert(not live.actors.has(key) and live.state.steeds[key].feet==old_feet)
	w.regions[Vector2i(-2,1)]=w.rd
	for i in 120:
		live.clock+=1.0/60
		ride.tick(live,remote)
	assert(live.actors.has(key),'Restore an unloaded follower on clear ground')
	assert(live.actors[other].node==second and second.position.distance_to(remote)<=9)
	var arrived:Vector3=live.actors[key].node.position
	assert(arrived.distance_to(remote)>=6 and arrived.distance_to(remote)<=9)
	assert(second.position.distance_to(arrived)>1.2 and arrived.y==9)
	var count:int=live.actors.size()
	w.flush_dirty()
	live.remove_actor(key)
	live.state=JSON.parse_string(FileAccess.get_file_as_string(live.path))
	for i in 3: ride.tick(live,remote)
	assert(live.actors.size()==count and live.actors[key].node.position.is_equal_approx(arrived))
	assert(live.state.steeds.wild.post=='' and not live.state.steeds.wild.follow)
	w.regions.clear()
	w.streaming=false
	print('HORSE_RECALL_OK ',arrived,' other=',second.position)
	# Following a long straight road must not pile horses into one model.
	var destination:=Vector3(47.5,9,32.5)
	for i in 3:
		live.clock+=.5
		ride.tick(live,destination)
	for i in 320:
		live.clock+=1.0/60
		destination.x-=.065
		ride.tick(live,destination)
		assert(live.actors[key].node.position.distance_to(second.position)>1.2,'Keep followers separated')
	for id in [key,other]: assert(ride.command(live,'Wait',id))
	await process_frame
	return true

func follow_wall_run(live):
	var ride=live.horse_ride
	# A horse fits flank-on half a block from the wall, but can't turn yet.
	for x in range(39,46):
		for y in range(9,13): WorldGen.set_block(w.rd,x,y,19,Blocks.Id.STONE)
	var wall:=StaticBody3D.new()
	var shape:=CollisionShape3D.new()
	shape.shape=WorldRoot.build_column_geometry(w.rd,2,1).shape
	wall.add_child(shape)
	w.add_child(wall)
	await physics_frame
	var start:=Vector3(42.5,9,20.5)
	assert(ride.buy(live,start))
	var key:String=live.state.steeds.keys().back()
	var horse:Node3D=live.actors[key].node
	horse.rotation.y=0
	assert(ride.command(live,'Follow',key))
	var owner:=start+Vector3.BACK*2
	var head:=horse.get_node('Body/Neck/Head') as Node3D
	var tail:=horse.get_node('Body/Tail') as Node3D
	var nearest:=start.z
	for i in 240:
		owner.z+=.06
		w.player.position=owner+ride.HIP
		live.clock+=1.0/60
		var prev:=horse.position
		ride.tick(live,owner)
		assert(horse.position.distance_to(prev)<.21 and horse.position.y==9,'Walk out without a recall or jump')
		assert(horse.position.z>=20.39,'Keep the hoofprint out of the wall')
		nearest=minf(nearest,minf(head.global_position.z,tail.global_position.z))
	var gap:=horse.position.distance_to(owner)
	assert(gap>=6 and gap<=9,'Follow must leave the wall while the owner is still local: %s' % horse.position)
	assert(nearest>20,'Do not swing through the wall')
	assert(ride.command(live,'Wait',key))
	wall.free()
	print('HORSE_FOLLOW_WALL_OK ',start,' -> ',horse.position,' gap=',gap)
	return true

func follow_corridor_run(live):
	var ride=live.horse_ride
	# Both stone faces bound the same three open rows, z = [20,23).
	for x in range(32,48):
		for z in [19,23]:
			for y in range(9,13): WorldGen.set_block(w.rd,x,y,z,Blocks.Id.STONE)
	var walls:=StaticBody3D.new()
	var shape:=CollisionShape3D.new()
	shape.shape=WorldRoot.build_column_geometry(w.rd,2,1).shape
	walls.add_child(shape)
	w.add_child(walls)
	await physics_frame
	var start:=Vector3(33.5,9,20.5)
	var owner:=Vector3(46.5,9,21.5)
	w.player.position=owner+ride.HIP
	assert(ride.buy(live,start))
	var key:String=live.state.steeds.keys().back()
	var horse:Node3D=live.actors[key].node
	horse.rotation.y=0
	var head:=horse.get_node('Body/Neck/Head') as Node3D
	var tail:=horse.get_node('Body/Tail') as Node3D
	assert(ride.command(live,'Follow',key))
	for i in 180:
		var prev:=horse.position
		live.clock+=1.0/60
		ride.tick(live,owner)
		var q:=horse.position
		assert(q.distance_to(prev)<.21 and q.y==9,'No teleport or climb out of the corridor')
		assert(q.z>=20.39 and q.z<=22.61,'Keep hooves between both walls')
		assert(minf(head.global_position.z,tail.global_position.z)>20 and maxf(head.global_position.z,tail.global_position.z)<23,'Keep head and tail between both walls')
		if q.x>start.x: assert(q.z>=21.2 and q.z<=21.8,'Clear both walls before following')
	var gap:=horse.position.distance_to(owner)
	assert(gap>=6 and gap<=9,'Follow stalled in the corridor at %s' % horse.position)
	assert(ride.command(live,'Wait',key))
	walls.free()
	print('HORSE_FOLLOW_CORRIDOR_OK ',start,' -> ',horse.position,' gap=',gap)
	return true

func gap_run(live):
	var ride=live.horse_ride
	var start:=Vector3(12.5,9,14.5)
	for x in range(10,16):
		for z in range(6,10): WorldGen.set_block(w.rd,x,8,z,Blocks.Id.AIR)
	assert(ride.buy(live,start))
	var key=live.state.steeds.keys().back()
	live.state.steeds[key].saddle=true
	var horse:Node3D=live.actors[key].node
	w.player.position=start+Vector3(0,.85,1.45)
	var cam:Camera3D=w.player.camera()
	cam.look_at(start+Vector3.UP*1.25)
	ride.tick(live,start)
	press(Bindings.key('interact'))
	assert(ride.mounted and ride.riding==key)
	w.player.view_yaw=0
	Input.action_press('move_forward')
	var speed:=0.0
	for i in 32:
		if i==24: Input.action_press('sprint')
		var z:=horse.position.z
		ride.drive(w.player,1.0/60)
		var now:=(z-horse.position.z)*60
		assert(now>=speed-.001 and now-speed<.9,'Walk, canter and gallop should blend')
		if i==23: assert(now>7 and now<10)
		speed=now
	assert(is_equal_approx(snappedf(speed,.01),ride.profile(live).speed))
	var launch:=horse.position
	var fore=horse.get_node('Body/FrontLeft')
	assert(absf(fore.rotation.z+horse.get_node('Body/FrontRight').rotation.z)>.01,'gallop has a leading foreleg')
	await side_view(live,horse,'gallop')
	Input.action_press('jump')
	ride.drive(w.player,1.0/60)
	Input.action_release('jump')
	Input.action_release('move_forward')
	Input.action_release('sprint')
	for i in 21: ride.drive(w.player,1.0/60)
	assert(horse.position.z<10 and horse.position.y>10.5)
	assert(fore.get_node('FrontLeftLower').rotation.z<-.6,'knees tucked over gap')
	await side_view(live,horse,'jump')
	live.save()
	var saved=JSON.parse_string(FileAccess.get_file_as_string(live.path)).steeds[key]
	assert(Vector3(saved.feet[0],saved.feet[1],saved.feet[2]).is_equal_approx(launch))
	Input.action_press('jump')
	for i in 20: ride.drive(w.player,1.0/60)
	assert(fore.get_node('FrontLeftLower').rotation.z>-.45,'unfold front legs for touchdown')
	for i in 6: ride.drive(w.player,1.0/60)
	Input.action_release('jump')
	assert(horse.position.z<6 and horse.position.y==9 and ride.mounted,'land without a second jump')
	assert(absf(live.state.steeds[key].xp-(start.z-horse.position.z))<.01)
	press(Bindings.key('interact'))
	assert(not ride.mounted)
	var landing:=horse.position
	live.remove_actor(key)
	live.state=JSON.parse_string(FileAccess.get_file_as_string(live.path))
	ride.tick(live,landing)
	assert(live.actors[key].node.position.is_equal_approx(landing))
	# A standing forward jump has less range than a gallop; a tall wall
	# catches the horse even if one update spans most of a block.
	horse=live.actors[key].node
	cam.look_at(landing+Vector3.UP*1.25)
	w.player.view_yaw=PI
	press(Bindings.key('interact'))
	assert(ride.mounted and ride.riding==key)
	for y in range(9,15): WorldGen.set_block(w.rd,12,y,5,Blocks.Id.STONE)
	Input.action_press('jump')
	Input.action_press('move_forward')
	ride.drive(w.player,1.0/60)
	Input.action_release('jump')
	Input.action_release('move_forward')
	for i in 8:
		ride.drive(w.player,.1)
		assert(horse.position.z<=4.61,'no tunnelling through the wall')
	assert(horse.position.z>4.3 and horse.position.y==9,'push off from rest and land by the wall')
	press(Bindings.key('interact'))
	assert(not ride.mounted)
	print('HORSE_GAP_OK ',launch,' -> ',landing,' gallop=',speed)
	return true

func side_view(live,horse:Node3D,id:String):
	if DisplayServer.get_name()=='headless': return
	var cam:Camera3D=w.player.camera()
	var rest:=cam.global_transform
	cam.global_position=horse.position+(Vector3(.7,1.85,4.25) if id.begins_with('follow') else Vector3(-4.25,2.2,1.3))
	cam.look_at(horse.position+Vector3.UP*.9)
	await snap(id,live)
	cam.global_transform=rest

func snap(id:String,live):
	if DisplayServer.get_name()=='headless': return
	live.label.text=live.gear_action(w.player.position-Vector3.UP*.85,false) if id=='lasso' else live.interact(w.player.position-Vector3.UP*.85,false)
	await process_frame
	await RenderingServer.frame_post_draw
	var file:=OS.get_environment('APPDATA')+'/horse_'+id+'.png'
	print('RIDE_FRAME ',file,' ',root.get_texture().get_image().save_png(file))
