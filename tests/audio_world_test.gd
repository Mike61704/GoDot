extends SceneTree
func _initialize():go.call_deferred()
func go():
	var w=load('res://scenes/world.tscn').instantiate()
	w.world_seed=1337
	w.save_root='user://audio_test_'+str(Time.get_ticks_usec())
	w.load_radius=0
	root.add_child(w)
	for i in 250:
		await physics_frame
		if w._living.initialized and not w._living.actors.is_empty():break
	var live=w._living
	var p=Vector3(live.sites[Vector2i.ZERO].center)+Vector3(.5,1,.5)
	w.player.global_position=p+Vector3.UP*.85
	for i in 55:await physics_frame
	w.set_physics_process(false)
	live.set_physics_process(false)
	var cam = w.player.camera()
	var eye:Vector3=cam.global_position
	var aim:Vector3 = -cam.global_basis.z
	for kind in ["zombie","bandit"]:
		live.add_actor("tap","enemy",kind,eye+aim*1.65-Vector3.UP)
		var enemy=live.actors.tap
		var click:=InputEventMouseButton.new()
		click.button_index=MOUSE_BUTTON_LEFT
		click.pressed=true
		w._unhandled_input(click)
		click.pressed=false
		w._unhandled_input(click)
		assert(not w._lmb_held and w._swing.is_swinging())
		for i in 38: w._m9_tick(1.0/60)
		assert(enemy.hp<enemy.max_hp,"tap missed "+kind)
		if live.actors.has("tap"): live.remove_actor("tap")
	live.field.next_call=live.clock+30 # Keep random market speech out of the forge check.
	set_meta('audio_probe',true)
	live.field.listen(live,p,false)
	assert(live.field.current.playing and live.field.current.bus=='Ambience')
	var king=live.actors['(0, 0)/court/king']
	live.field.next_scan=0
	live.field.listen(live,king.node.position+Vector3.UP*.85,false)
	assert(live.field.previous!='wilds.cave','castle sounds like a cave')
	var smith=live.actors['(0, 0)/court/smith']
	smith.node.task=0
	live.field.next_scan=0
	live.field.next_call=0
	for actor in live.actors.values():actor.next_vocal=live.clock+30
	smith.next_vocal=0
	live.field.listen(live,smith.node.position,false)
	assert(smith.get('last_vocal','')=='workshop.forge','missing forge')
	var a=live.actors['(0, 0)/merchant']
	live.hit(a,1,true)
	var voice=live.Audio.speaker.get_ref()
	assert(voice.playing and voice.bus=='Dialogue' and voice.stream.resource_path.ends_with('voice.merchant.alarm.ogg'))
	var loaded:=0
	for clip in ResourceLoader.list_directory('res://assets/field_audio/'):
		if not clip.ends_with('.ogg'):continue
		var stream=load('res://assets/field_audio/'+clip)
		assert(stream.get_length()>.02)
		loaded+=1
	assert(loaded==276)
	w.queue_free()
	for i in 35:
		OS.delay_msec(12)
		await process_frame
	print('AUDIO_WORLD_OK clips=',loaded)
	quit()