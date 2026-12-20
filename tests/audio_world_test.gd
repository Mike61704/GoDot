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
	set_meta('audio_probe',true)
	live.field.listen(live,p,false)
	assert(live.field.current.playing and live.field.current.bus=='Ambience')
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
	assert(loaded==273)
	w.queue_free()
	for i in 35:
		OS.delay_msec(12)
		await process_frame
	print('AUDIO_WORLD_OK clips=',loaded)
	quit()
