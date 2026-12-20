extends SceneTree
func _initialize(): run.call_deferred()
func run():
	var w=preload('res://tests/realms_test.gd').Fixture.new()
	root.add_child(w)
	w.setup()
	var live=preload('res://scripts/living_world.gd').new()
	w.add_child(live)
	live.set_physics_process(false)
	var base=Vector3(live.Sites.plan(live.gen,0,0).center)+Vector3(.5,1,.5)
	live.populate(base)
	var king=live.actors['(0, 0)/court/king']
	w.player.position=king.node.position+Vector3(0,.85,-1)
	var p=w.player.position
	assert('Talk' in live.interact(p,false),'No conversation prompt')
	set_meta('audio_probe',true)
	live.interact(p,true)
	assert('sword' in live.message and live.Audio.speaker.get_ref().playing)
	var speaker=live.Audio.speaker.get_ref()
	assert(speaker.bus=='Dialogue' and speaker.stream.resource_path.ends_with('voice.court.king.0.ogg'))
	live.interact(p,true)
	assert(speaker==live.Audio.speaker.get_ref() and 'sword' in live.message)
	speaker.free()
	live.clock+=10
	live.interact(p,true)
	assert('west chamber' in live.message)
	live.Life.populate(live,'village/',base,true)
	var roles:={}
	for a in live.actors.values():
		if a.group!='citizen': continue
		roles[a.title]=true
		for i in 2:
			var clip=load('res://assets/field_audio/court/voice.court.'+a.title.to_lower().replace(' ','_')+'.'+str(i)+'.ogg')
			assert(clip!=null and clip.get_length()>.4)
	assert(roles.size()==15)
	var alarm=live.Audio.emit(live.field,'voice.guard.alarm',p)
	assert(alarm!=null and alarm==live.Audio.speaker.get_ref())
	w.queue_free()
	for frame in 20:
		OS.delay_msec(12)
		await process_frame
	print('COURT_VOICE_OK roles=',roles.size())
	quit()
