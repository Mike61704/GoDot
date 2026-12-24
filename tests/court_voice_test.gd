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
	var desks:={}
	for a in live.actors.values():
		if a.group!='citizen': continue
		# Counters are separate from the original court's two-line roles.
		if a.has('quartermaster_yaw'):
			assert(a.kind=='merchant' and a.title=='Royal Quartermaster')
			assert(live.speech.GREET.has(a.kind) and live.speech.FAREWELL.has(a.kind))
			for cue in ['greet','farewell']:
				assert(load('res://assets/field_audio/voice.merchant.'+cue+'.ogg').get_length()>.4)
			desks[a.title]=true
			continue
		if a.get('steward',false):
			# Browsing is silent; only a successful purchase plays the coin cue.
			assert(a.title=='Crown Steward' and a.key==a.village+'court/steward')
			desks[a.title]=true
			continue
		if a.key.begins_with(a.village+'ward/'):
			assert(a.kind=='villager')
			var dialogue=preload('res://scripts/court_dialogue.gd')
			var bank=dialogue.More.lines(dialogue.voice_bank(dialogue.display_role(a)))
			if bank.is_empty(): bank=dialogue.More.lines('Villager')
			assert(bank.size()>=2)
			for line in bank:
				var take=preload('res://scripts/lane_voices.gd').INDEX[line]
				assert(load('res://assets/field_audio/court/voice.court.lane57.%s.ogg'%take).get_length()>.4)
			continue
		roles[a.title]=true
		if a.has('stag'):
			var dialogue=preload('res://scripts/court_dialogue.gd')
			var bank:String='Traveler' if a.title=='Patron' else 'Innkeeper'
			assert(dialogue.voice_bank(a.title)==bank)
			var lines=dialogue.More.lines(bank)
			assert(lines.size()>=2)
			for line in lines:
				var id=preload('res://scripts/lane_voices.gd').INDEX[line]
				assert(load('res://assets/field_audio/court/voice.court.lane57.%s.ogg'%id).get_length()>.4)
			continue
		for i in 2:
			var clip=load('res://assets/field_audio/court/voice.court.'+a.title.to_lower().replace(' ','_')+'.'+str(i)+'.ogg')
			assert(clip!=null and clip.get_length()>.4)
	print('COURT_DESKS ',desks.keys())
	assert(desks.has_all(['Royal Quartermaster','Crown Steward']))
	assert(roles.size()==18 and roles.has_all(['Server','Bartender','Patron']))
	var alarm=live.Audio.emit(live.field,'voice.guard.alarm',p)
	assert(alarm!=null and alarm==live.Audio.speaker.get_ref())
	w.queue_free()
	for frame in 20:
		OS.delay_msec(12)
		await process_frame
	print('COURT_VOICE_OK roles=',roles.size())
	quit()
