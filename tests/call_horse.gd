extends "res://tests/horse_ride.gd"
## Real field input and actor movement over deterministic terrain. Empty APPDATA only.
const Audio = preload('res://scripts/play_audio.gd')
const OWNER := Vector3(28.5,9,24.5)
const START := Vector3(9.5,9,24.5)

func run():
	if FileAccess.file_exists(SettingsStore.DEFAULT_PATH) or not SettingsStore.list_world_saves().is_empty():
		push_error('Use empty disposable APPDATA')
		quit(1)
		return
	set_meta('audio_probe',true)
	await setup_field()
	current_scene=w
	var live=w._living
	var ride=live.horse_ride
	for x in range(5,50):
		for z in range(11,41): WorldGen.set_block(w.rd,x,8,z,Blocks.Id.GRASS)
	w.player.position=OWNER+ride.HIP
	live.add_actor('wild','animal','horse',OWNER+Vector3.RIGHT*5)
	assert(w.player.captured())
	press(KEY_I)
	assert('No horse' in live.message and live.state.steeds.is_empty(),'I needs a no-horse hint')
	assert(ride.buy(live,START))
	var key:String=live.state.steeds.keys()[0]
	var horse:Node3D=live.actors[key].node
	assert(ride.command(live,'Wait',key))
	for z in range(23,26):
		for y in range(9,13): WorldGen.set_block(w.rd,16,y,z,Blocks.Id.STONE)
	press(KEY_I)
	assert(live.state.steeds[key].follow and not ride.mounted and horse.position==START)
	assert(live.actors.wild.group=='animal' and live.actors.size()==2)
	assert(JSON.parse_string(FileAccess.get_file_as_string(live.path)).steeds[key].follow)
	assert(Audio.deadlines.has('trail.whistle'))
	var heard:=0
	for source in get_nodes_in_group('field_sound'):
		if source.stream==Audio.notes['trail.whistle'] and source.playing and source.bus=='Effects': heard+=1
	assert(heard==1)
	for i in 300:
		var prev:=horse.position
		live.clock+=1.0/60
		ride.tick(live,OWNER)
		assert(prev.distance_to(horse.position)<.21,'No local teleport')
		assert(live.clear_body(horse.position,.39),'Horse crossed a wall')
	var gap:=horse.position.distance_to(OWNER)
	assert(gap>2 and gap<3.5,'Within riding reach, not normal Follow distance: '+str(gap))
	print('CALL_APPROACH_OK gap=',gap)
	assert(ride.command(live,'Wait',key))
	assert(ride.buy(live,START+Vector3.BACK*5))
	var other:String=live.state.steeds.keys().back()
	var herd:Dictionary=live.state.steeds
	live.state.selected_horse=42 # old or malformed preferences must not break Party
	press(KEY_K)
	var panel=live.get_node('CharacterSheet')
	await tap_button(panel.card.get_node('Companions'))
	await tap_button(panel.card.get_node('NextHorse'))
	assert(panel.selected_horse==other)
	press(KEY_I)
	assert(paused and not herd[key].follow and not herd[other].follow)
	press(KEY_ESCAPE)
	await process_frame
	assert(not paused and w.player.captured())
	assert(live.save_store.read(live.path).get('selected_horse')==other,'Last Party selection on disk')
	assert(Bindings.save({'call_horse':KEY_F6}))
	SettingsStore._loaded=false
	press(KEY_I)
	assert(not herd[key].follow and not herd[other].follow)
	w.player_held_by_stream=true
	press(KEY_F6)
	w.player_held_by_stream=false
	assert(not herd[other].follow)
	Audio.deadlines.erase('trail.whistle')
	key_event(KEY_F6,true)
	assert(herd[other].follow and not herd[key].follow,'Use last Party choice over nearest')
	assert(ride.command(live,'Wait',other))
	Audio.deadlines.erase('trail.whistle')
	for i in 4: key_event(KEY_F6,true,true)
	key_event(KEY_F6,false)
	assert(not herd[other].follow and not Audio.deadlines.has('trail.whistle'))
	live.state=live.save_store.read(live.path)
	herd=live.state.steeds
	herd[other].post='saved post'
	press(KEY_F6)
	assert('tied' in live.message.to_lower() and herd[other].post=='saved post')
	assert(not herd[key].follow and not herd[other].follow and not Audio.deadlines.has('trail.whistle'))
	herd[other].post=''
	herd[key].saddle=true
	w.player.camera().look_at(horse.position+Vector3.UP*1.25)
	press(KEY_F)
	assert(ride.mounted and ride.riding==key)
	press(KEY_F6)
	assert('mounted' in live.message.to_lower() and ride.mounted and not herd[other].follow)
	assert(not Audio.deadlines.has('trail.whistle'))
	press(KEY_F)
	assert(not ride.mounted)
	print('CALL_PARTY_OK')
	for button in [JOY_BUTTON_BACK,JOY_BUTTON_Y,-JOY_BUTTON_Y,-JOY_BUTTON_BACK]:
		var joy:=InputEventJoypadButton.new()
		joy.button_index=absi(button)
		joy.pressed=button>0
		root.push_input(joy,true)
	assert(herd[other].follow and not w.player.inventory_open,'View+Y calls selected horse')
	assert(ride.command(live,'Wait',other))
	w.player.touch_mode=true
	var controls=preload('res://scripts/touch_controls.gd').new()
	w.add_child(controls)
	assert(controls.zones.has('call_horse'))
	for down in [true,false]:
		var finger:=InputEventScreenTouch.new()
		finger.position=controls.zones.call_horse.get_center()
		finger.pressed=down
		root.push_input(finger,true)
	assert(herd[other].follow and not herd[key].follow,'Touch call uses remap')
	assert(ride.command(live,'Wait',other))
	controls.free()
	w.player.touch_mode=false
	Audio.deadlines.erase('trail.whistle')
	print('CALL_DEVICES_OK')
	# A loaded horse just beyond the ordinary catch-up radius must walk,
	# not jump across a closed wall. Report a stalled approach once.
	w.player.position=Vector3(70.5,9,29.5)+ride.HIP
	for x in range(50,75):
		for z in range(11,41): WorldGen.set_block(w.rd,x,8,z,Blocks.Id.GRASS)
	for z in range(11,41):
		for y in range(9,13): WorldGen.set_block(w.rd,13,y,z,Blocks.Id.STONE)
	press(KEY_F6)
	for i in 210:
		live.clock+=1.0/60
		ride.tick(live,w.player.position-ride.HIP)
		assert(live.actors[other].node.position.x<13,'Do not phase through walls to catch up')
	assert('blocked' in live.message.to_lower(),'Explain why the horse cannot reach you')
	assert(ride.command(live,'Wait',other))
	Audio.deadlines.erase('trail.whistle')
	print('CALL_BLOCKED_OK')
	# Horizontal arrival is not success if a cliff separates horse and rider.
	var ledge:=OWNER+Vector3.UP*60
	w.player.position=OWNER+ride.HIP
	for x in range(27,31):
		for z in range(23,27): WorldGen.set_block(w.rd,x,68,z,Blocks.Id.STONE)
	live.actors[other].node.position=ledge
	ride._record_feet(live,herd[other],ledge)
	assert(ride.Follow.landing(live,OWNER).is_finite())
	press(KEY_F6)
	assert(ride.called==other)
	for i in 5:
		live.clock+=.05
		ride.tick(live,OWNER)
		assert(live.actors[other].node.position==ledge,'Loaded horse teleported after blocked call')
	assert(not herd[other].follow and 'blocked' in live.message.to_lower())
	assert(not JSON.parse_string(FileAccess.get_file_as_string(live.path)).steeds[other].follow)
	Audio.deadlines.erase('trail.whistle')
	print('CALL_LEDGE_OK')
	# The selected steed's home region is gone. No forced generation, no
	# overwriting saved feet when the only arrival sites are obstructed.
	live.remove_actor(other)
	await process_frame
	var old_feet:Array=herd[other].feet.duplicate()
	var remote:=OWNER+Vector3(-512,0,256)
	w.streaming=true
	w.regions[Vector2i(-2,1)]=w.rd
	WorldRoot.worlds_ref=w.regions
	w.player.position=remote+ride.HIP
	for x in range(17,40):
		for z in range(13,36): WorldGen.set_block(w.rd,x,11,z,Blocks.Id.STONE)
	press(KEY_F6)
	ride.tick(live,remote)
	assert('space' in live.message and not live.actors.has(other) and not herd[other].follow)
	assert(herd[other].feet==old_feet and not Audio.deadlines.has('trail.whistle'))
	for x in range(17,40):
		for z in range(13,36): WorldGen.set_block(w.rd,x,11,z,Blocks.Id.AIR)
	press(KEY_F6)
	for i in 120:
		live.clock+=1.0/60
		ride.tick(live,remote)
	assert(w.regions.size()==1 and live.actors.has(other))
	var arrived:Vector3=live.actors[other].node.position
	assert(arrived.distance_to(remote)<3.5 and live.clear_body(arrived,.9) and arrived.y==9)
	assert(herd[other].follow and not herd[key].follow)
	live.save()
	var count:int=live.actors.size()
	live.remove_actor(other)
	live.state=live.save_store.read(live.path)
	Audio.deadlines.erase('trail.whistle')
	for i in 3: ride.tick(live,remote)
	assert(live.actors.size()==count and live.actors[other].node.position.is_equal_approx(arrived))
	assert(not Audio.deadlines.has('trail.whistle') and not ride.mounted)
	w.regions.clear()
	w.streaming=false
	WorldRoot.set_ray_world(w.rd)
	print('CALL_STREAM_OK')
	await create_timer(1.0).timeout
	w.free()
	print('CALL_HORSE_OK')
	quit()

func tap_button(button:Button):
	for down in [true,false]:
		var event:=InputEventScreenTouch.new()
		event.position=button.get_global_transform_with_canvas()*(button.size*.5)
		event.pressed=down
		root.push_input(event,true)
	await process_frame

func key_event(code:Key,down:bool,repeat:=false):
	var event:=InputEventKey.new()
	event.keycode=code
	event.pressed=down
	event.echo=repeat
	Input.parse_input_event(event)
	Input.flush_buffered_events()
