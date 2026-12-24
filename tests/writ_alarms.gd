extends 'res://tests/warden_patterns.gd'
const Bank=preload('res://scripts/writ_bank.gd')
## The real physics tick must interrupt the take AND replace its subtitle.
func warning(mute:bool)->bool:
	var sim:=arena(204)
	sim.world.player.position=HERE+Vector3.UP*.84
	AudioServer.set_bus_mute(0,mute)
	Audio.deadlines.clear()
	cues.clear()
	sim.field.child_entered_tree.connect(record)
	sim.Life.recruit(sim,'yard/',HERE,'smith','blacksmith','Smith',[Vector3.RIGHT])
	var smith=sim.actors['yard/smith']
	smith.line_index=0
	sim.interact(HERE,true)
	assert('Smith:' in sim.message and Audio.speaker and Audio.speaker.get_ref().playing)
	var old=Audio.speaker.get_ref()
	frames(sim,1)
	assert(old.playing)
	# A quick approach with seals already lit must retire the entry hint.
	if mute: sim.say(sim.writs.field.Vault.ARRIVAL)
	sim.add_actor(KEY,'boss','dark_knight',HERE+Vector3.FORWARD*3,5)
	var a:Dictionary=sim.actors[KEY]
	frames(sim,1)
	print('FIRST_CONTACT old=',old.playing,' message=',sim.message,' sounds=',cues)
	if old.playing or 'crown above my door' not in sim.message:
		cleanup(sim)
		return false
	assert(not sim.street.caption.visible and sim.alarms.is_empty())
	assert(a.tell and 'Sidestep' in sim.hud.tell_text and sim.health==sim.max_health)
	assert(cues.get('challenge_0.ogg',0)==int('challenge_0' in Bank.TAKES.values()))
	assert(not cues.has('dark_knight.detect.ogg'))
	frames(sim,26)
	assert(cues.get('combat.warning.ogg')==1)
	sim.world.player.position.x+=1.35
	frames(sim,36)
	assert(sim.hud.tell_open and sim.health==sim.max_health and cues.get('mining.stone_break.ogg')==1)
	a.hp=floori(a.max_hp*.55)
	Audio.deadlines.erase('magic.frost')
	frames(sim,80)
	assert(a.order_phase==2 and 'Your king broke his' in sim.message and 'Leave ring' in sim.hud.tell_text)
	var deadline:float=sim.until
	frames(sim,20)
	assert(sim.until==deadline and cues.get('magic.frost.ogg')==1)
	assert(cues.get('oath_dark_knight.ogg',0)==int('oath_dark_knight' in Bank.TAKES.values()))
	print('OATH_EDGE muted=',mute,' ',sim.message,' ',sim.hud.tell_text,' ',cues)
	cleanup(sim)
	return true

func watch()->bool:
	var sim:=arena(204)
	sim.world.player.position=HERE+Vector3.UP*.84
	sim.Life.recruit(sim,'yard/',HERE,'gate','knight','Guard',[Vector3.RIGHT])
	sim.add_actor('wolfpack','enemy','giant_spider',HERE+Vector3.FORWARD*4,2)
	sim.field.child_entered_tree.connect(record)
	Audio.deadlines.clear()
	cues.clear()
	frames(sim,1)
	print('WATCH_CALL ',sim.message,' ',cues)
	if 'Knight:' not in sim.message or 'legs' not in sim.message:
		cleanup(sim)
		return false
	var once:float=sim.until
	frames(sim,16)
	assert(sim.until==once and cues.get('giant_spider.detect.ogg')==1 and sim.alarms.is_empty())
	cleanup(sim)
	return true

func phantom():
	var sim:=arena(204)
	sim.world.player.position=HERE+Vector3.UP*.84
	sim.add_actor('echo','enemy','ghost',HERE+Vector3.FORWARD*26,2)
	sim.field.child_entered_tree.connect(record)
	Audio.deadlines.clear()
	cues.clear()
	frames(sim,1)
	assert(not Audio.speaker or not Audio.speaker.get_ref())
	var a=sim.actors.echo
	a.node.position=HERE+Vector3.FORWARD*7
	frames(sim,1)
	assert('You can see me?' in sim.message and cues.get('voice.ghost.detect.ogg')==1)
	var take=Audio.speaker.get_ref()
	assert(take.playing and take.bus=='Dialogue')
	a.node.position=HERE+Vector3.FORWARD*26
	frames(sim,1)
	assert(not take.playing and sim.until<=sim.clock)
	a.node.position=HERE+Vector3.FORWARD*7
	frames(sim,2)
	assert(cues.get('voice.ghost.detect.ogg')==1 and sim.until<=sim.clock)
	cleanup(sim)

func mix_pressure():
	var sim:=arena(204)
	sim.world.player.position=HERE+Vector3.UP*.84
	sim.field.child_entered_tree.connect(record)
	cues.clear()
	Audio.deadlines.clear()
	sim.Life.recruit(sim,'yard/',HERE,'smith','blacksmith','Smith',[Vector3.RIGHT])
	var smith=sim.actors['yard/smith']
	sim.speech.local(sim,smith,sim.speech.Rumours.DUTIES.Smith)
	var old=sim.speech.sound.get_ref()
	assert(old.playing)
	while get_node_count_in_group('field_sound')<15:
		var slot:=Node.new()
		sim.field.add_child(slot)
		slot.add_to_group('field_sound')
	sim.add_actor(KEY,'boss','dark_knight',HERE+Vector3.FORWARD*3,5)
	frames(sim,1)
	print('MIX_PRESSURE ',old.playing,' ',cues)
	assert(not old.playing and cues.get('challenge_0.ogg')==1 and cues.get('combat.warning.ogg')==1)
	cleanup(sim)

func repeat_challenge():
	var sim:=arena(204)
	sim.world.player.position=HERE+Vector3.UP*.84
	cues.clear()
	sim.field.child_entered_tree.connect(record)
	for key in ['first','second']:
		sim.add_actor(key,'enemy','bandit',HERE+Vector3.FORWARD*4,2)
		Audio.deadlines.clear() # Simulate real-time mixer cooldown expiring too.
		sim.speech.challenge(sim,sim.actors[key],HERE)
		assert('pay the toll' in sim.message)
		sim.speech.stop(sim)
		sim.remove_actor(key)
		sim.clock+=10
	print('BANDIT_REPEAT ',cues)
	assert(cues.get('challenge_2.ogg')==1)
	cleanup(sim)

func run():
	set_meta('audio_probe',true)
	repeat_challenge()
	mix_pressure()
	phantom()
	if not watch():
		print('VOICE_WATCH_MISSING')
		quit(1)
		return
	for mute in [false,true]:
		if not warning(mute):
			print('VOICE_INTERRUPT_MISSING')
			quit(1)
			return
	AudioServer.set_bus_mute(0,false)
	remove_meta('audio_probe')
	await create_timer(.35).timeout
	print('WRIT_ALARMS_OK')
	quit()
