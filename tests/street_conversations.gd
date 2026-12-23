extends SceneTree

func _initialize(): run.call_deferred()

func voices():
	return get_nodes_in_group('field_sound').filter(func(v): return v.bus=='Dialogue' and v.playing)

func run():
	set_meta('audio_probe',true)
	var w=preload('res://tests/realms_test.gd').Fixture.new()
	root.add_child(w)
	w.setup()
	var live=preload('res://scripts/living_world.gd').new()
	w.add_child(live)
	live.set_physics_process(false)
	var p=Vector3(live.Sites.plan(live.gen,0,0).center)+Vector3(.5,1,.5)
	w.player.position=p
	live.populate(p)
	var camera=Camera3D.new()
	w.add_child(camera)
	camera.position=p+Vector3.UP
	for a in live.actors.values(): a.node.hide()
	var cast=[]
	for i in 6:
		var a=live.actors['(0, 0)/family/'+str(i)]
		a.node.show()
		a.node.position=p+Vector3([-1,-2,4,5,7,8][i],0,0)
		a.social_partner='(0, 0)/family/'+str(i^1)
		a.social_topic='work' if i<4 else 'play'
		cast.append(a)
	var street=live.street
	street.rolls.work=0
	street.tick(live,p,false)
	assert(voices().size()==1)
	var near_voice=street.own.get_ref()
	live.clock+=1
	street.tick(live,p,false)
	assert(voices().size()==2,'Missing independent second conversation')
	var far_voice=voices()[1]
	assert(street.chats.size()==2)
	for key in street.chats[0].pair:assert(key not in street.chats[1].pair)
	assert(near_voice==street.own.get_ref() and near_voice.volume_db>far_voice.volume_db)
	assert(far_voice.global_position==cast[2].node.position+Vector3.UP)
	assert(street.who==cast[0].key and street.caption.text.ends_with(street.words[0]))
	var other=cast[2].node.position
	live.clock+=.3
	street.tick(live,other,false)
	assert(street.who==cast[2].key and far_voice==street.own.get_ref())
	assert(near_voice.playing and near_voice.volume_db<far_voice.volume_db)
	var finished=[]
	var takes=[]
	var bus=AudioServer.get_bus_index('Dialogue')
	var peak=Vector2(-100,-100)
	var started=Time.get_ticks_msec()
	var clock=live.clock
	var laughed=false
	live.say('Picked up an apple')
	while Time.get_ticks_msec()-started<18000:
		live.clock=clock+(Time.get_ticks_msec()-started)*.001
		street.tick(live,p,false)
		assert(voices().size()<=2)
		for v in voices():
			var path=v.stream.resource_path
			if path not in takes:
				takes.append(path)
				v.finished.connect(func(): finished.append(path))
		peak.x=maxf(peak.x,AudioServer.get_bus_peak_volume_left_db(bus,0))
		peak.y=maxf(peak.y,AudioServer.get_bus_peak_volume_right_db(bus,0))
		if cast[1].get('react_until',0)>live.clock:
			assert(cast[1].reaction=='laugh' and finished.any(func(path): return path.ends_with('lane57.270.ogg')))
			laughed=true
		if street.pair.is_empty():break
		await process_frame
	print('Completed ',finished.size(),' street takes, stereo dB ',peak)
	assert(takes.size()==6 and finished.size()==6 and not street.caption.visible)
	assert(peak.x>-70 and peak.y>-70 and peak.x<0 and peak.y<0)
	assert(laughed and cast[3].get('react_until',0)==0,'Expected a single listener laugh after cart punchline')
	live.clock+=6
	street.tick(live,p,false)
	live.clock+=1
	street.tick(live,p,false)
	assert(voices().size()==2)
	street.tick(live,p,true)
	assert(voices().is_empty() and not street.caption.visible)
	cast[4].node.hide()
	cast[5].node.hide()
	# Let the real mixer finish the near line before its next turn is due.
	live.clock+=30
	street.tick(live,p,false)
	var near_chat=street.front
	assert(near_chat.who==cast[0].key)
	await near_chat.sound().finished
	await process_frame
	live.clock+=1
	street.tick(live,p,false)
	assert(voices().size()==1 and live.clock<near_chat.next)
	far_voice=voices()[0]
	assert(street.who==cast[2].key and street.caption.text.ends_with(street.chats[1].words[0]),'Finished line kept foreground')
	assert(far_voice.volume_db==-4 and far_voice.max_db==-4)
	cast[0].node.hide()
	live.clock=near_chat.next
	street.tick(live,p,false)
	assert(near_chat.lost_since>=0 and street.who==cast[2].key and far_voice.volume_db==-4)
	cast[0].node.show()
	live.clock+=.3
	street.tick(live,p,false)
	assert(street.who==cast[1].key and far_voice.volume_db==-14)
	cast[1].node.hide()
	live.clock+=.3
	street.tick(live,p,false)
	assert(near_chat.sound().playing and street.who==cast[2].key and far_voice.volume_db==-4)
	cast[1].node.show()
	cast[1].node.position-=Vector3.RIGHT*5
	live.clock+=.3
	street.tick(live,cast[1].node.position+Vector3.RIGHT*3,false)
	assert(near_chat.sound().playing and street.who==cast[2].key and far_voice.volume_db==-4)
	cast[1].node.position+=Vector3.RIGHT*5
	street.stop(live.clock)
	live.clock+=6
	street.tick(live,p,false)
	live.clock+=1
	street.tick(live,p,false)
	near_voice=street.own.get_ref()
	live.remove_actor(cast[3].key)
	street.tick(live,p,false)
	assert(voices()==[near_voice] and street.who==cast[0].key)
	live.interact(cast[0].node.position,true)
	assert(not street.caption.visible and not near_voice.playing)
	assert(voices().size()==1 and live.Audio.speaker.get_ref()==voices()[0])
	w.queue_free()
	await create_timer(.4).timeout
	await process_frame
	print('STREET_CONVERSATIONS_OK')
	quit()
