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
	var lines={}
	for i in 8:
		live.clock+=10
		live.interact(king.node.position,true)
		lines[live.message]=1
	assert(lines.size()==8,'King still repeats two greetings')
	var a=live.actors['(0, 0)/child0']
	var b=live.actors['(0, 0)/child1']
	a.node.position=base+Vector3(2,0,0)
	b.node.position=a.node.position+Vector3.RIGHT
	a.social_partner=b.key
	a.social_topic='play'
	b.social_partner=a.key
	b.social_topic='play'
	for other in live.actors.values(): other.node.visible=other.key in [a.key,b.key]
	var voices=[]
	for i in 3:
		live.clock+=6
		live.street.tick(live,base,false)
		voices.append(live.street.who)
		assert(live.street.caption.visible and live.street.caption.text!='')
	assert(voices[0]==voices[2] and voices[0]!=voices[1])
	live.street.tick(live,base,true)
	assert(not live.street.caption.visible)
	live.clock+=15
	live.street.tick(live,base,false)
	live.street.stop(live.clock)
	set_meta('audio_probe',true)
	live.clock+=10
	live.street.tick(live,base,false)
	assert(live.street.own and live.street.own.get_ref().playing)
	var first_sound=live.street.own.get_ref()
	assert(live.interact(base+Vector3(0,0,12),true)=='')
	assert(first_sound.playing and live.street.caption.visible,'Empty interact interrupted a conversation')
	assert(first_sound.bus=='Dialogue' and first_sound.stream.resource_path.contains('lane57.'))
	live.street.tick(live,base,false)
	assert(live.street.caption.visible and live.street.own.get_ref()==first_sound)
	live.say('Picked up an apple')
	live.street.tick(live,base,false)
	assert(first_sound.playing and live.street.own.get_ref()==first_sound,'HUD notice cut off the speaker')
	var behind_wall=base-Vector3.UP*2.25
	assert(not live.street.audible(live,a,behind_wall))
	live.clock+=.4
	live.street.tick(live,behind_wall,false)
	assert(first_sound.playing,'Brief occlusion clipped a line')
	b.node.position+=Vector3.RIGHT*5
	live.clock+=.4
	live.street.tick(live,base,false)
	assert(first_sound.playing,'Walking apart clipped a line')
	a.node.hide()
	live.clock+=.4
	live.street.tick(live,base,false)
	assert(first_sound.playing,'Transient shift visibility cut off a line')
	a.node.show()
	live.remove_actor(b.key)
	live.street.tick(live,base,false)
	assert(not live.street.caption.visible)
	var lane=preload('res://scripts/lane_voices.gd')
	var book=preload('res://scripts/town_lines57.gd')
	var distinct={}
	for id in lane.INDEX.values():
		var path='res://assets/field_audio/court/voice.court.lane57.'+str(id)+'.ogg'
		if distinct.has(id) or not ResourceLoader.exists(path) or load(path).get_length()<=.35:
			push_error('Missing or duplicate take: '+path)
			quit(1)
			return
		distinct[id]=true
	assert(distinct.size()==358)
	for role in book.VOICES:
		for text in book.lines(role): assert(lane.INDEX.has(text))
	for roles in [['Child','Child'],['Child','Parent'],['Parent','Child'],['Neighbor','Parent']]:
		for topic in ['play','shopping','friends','meal','work','trouble']:
			if roles[0]!=roles[1] and 'Child' in roles and topic!='trouble': continue
			if roles[0]==roles[1] and topic not in ['play','trouble']: continue
			for i in 5:
				for text in book.exchange(roles[0],roles[1],topic,i): assert(lane.INDEX.has(text))
	set_meta('audio_probe',true)
	king.node.visible=true
	king.line_index=2
	live.clock+=10
	live.interact(king.node.position,true)
	assert(live.Audio.speaker and live.Audio.speaker.get_ref().stream.resource_path.ends_with('voice.court.lane57.0.ogg'))
	w.queue_free()
	for frame in 20:
		OS.delay_msec(12)
		await process_frame
	print('TALK57_OK')
	quit()
