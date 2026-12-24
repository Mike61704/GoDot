extends 'res://tests/writ_live.gd'
const Lines=preload('res://scripts/writ_voices.gd')

func margins(sheet):
	var strings:=[]
	for chapter in Lines.COURT.values():
		for line in chapter: strings.append('King: '+line)
	for note in Lines.NOTES.values():
		for i in [1,2]: strings.append(note[0]+': '+note[i])
	for line in strings:
		sheet.journal.text(sheet,line,42,317,263,17,sheet.IVORY)
		var l:Label=sheet.card.get_child(-1)
		if l.position.y+l.get_combined_minimum_size().y>410:
			print('MARGIN_OVERFLOW ',line,' ',l.get_combined_minimum_size())
			return false
		l.free()
	print('MARGINS_FIT ',strings.size())
	return true

## Real audience and board input. No unrelated take may stand in for a new line.
func spoken(sheet,part:String):
	check_layout(sheet.card)
	for child in sheet.card.get_children():
		if child is Label and part in child.text:
			print('HEARD_TEXT ',child.text)
			return true
	return false

func audience_take(id:String):
	var take=live.Audio.speaker.get_ref() if live.Audio.speaker else null
	print('COURT_TAKE ',take.stream.resource_path if take else 'silent')
	if id=='':
		assert(not take)
	else:
		assert(take and take.playing and take.bus=='Dialogue')
		assert(take.stream.resource_path=='res://assets/audio/writ517/'+id+'.ogg')
	return take

func run():
	root.size=Vector2i(1280,720)
	await boot()
	# Don't jump straight into an empty gate. The healer and the squire
	# each get a chance to start a street exchange on the walk from town.
	set_meta('audio_probe',true)
	await approach(base+Vector3(11,0,0),-3.0)
	w.player.set_physics_process(false)
	for i in 150: await physics_frame
	print('GATE_APPROACH street=',live.street.chats.size(),' ',live.street.caption.text)
	assert(not live.state.has('gate_visit'))
	for i in 100:
		await physics_frame
		w.player.move_and_turn(1.0/60,Vector2(0,1),PI,-.08,false)
		if w.player.position.z>=base.z+5: break
	w.player.set_physics_process(true)
	assert(w.player.position.z>=base.z+5)
	for i in 48:
		if live.message.begins_with('Knight:'): break
		await physics_frame
	print('GREETING ',live.message)
	if 'volunteer' not in live.message or '147' not in live.message:
		print('VOICE_GATE_MISSING')
		quit(1)
		return
	assert(live.street.chats.is_empty())
	var gate=live.speech.sound.get_ref() if live.speech.sound else null
	var id:='knight_gate_0' if 'dais' in live.message else 'knight_gate_1'
	if id in preload('res://scripts/writ_bank.gd').TAKES.values():
		assert(gate and gate.stream.resource_path.ends_with('/'+id+'.ogg') and gate.bus=='Dialogue')
		assert(live.speech.expires>=live.clock+gate.stream.get_length()-.1)
	else: assert(not gate)
	remove_meta('audio_probe')
	await capture('volunteer')
	live.save()
	w.queue_free()
	await process_frame
	await process_frame
	await boot()
	await approach(base+Vector3(11,0,7),-2.0)
	for i in 48: await physics_frame
	print('GATE_RELOAD ',live.state.get('gate_visit'),' day=',w._day,' now=',live.clock,' ',live.message,' owner=',live.speech.owner)
	assert(not live.message.begins_with('Knight:'),'A reload is not a second arrival')
	await approach(king,-1.8)
	await pad(JOY_BUTTON_X)
	var sheet=live.get_node('CharacterSheet')
	assert(paused and spoken(sheet,'That was no storm') and not spoken(sheet,'arrow'))
	if not margins(sheet):
		quit(1)
		return
	await pad(JOY_BUTTON_A)
	assert(spoken(sheet,'Read the dispatch') and not spoken(sheet,'arrow'))
	await pad(JOY_BUTTON_B)
	SettingsStore.current()['keys/interact']=KEY_J
	assert(Bindings.key('interact')==KEY_J)
	await approach(board,2.1)
	assert('J   Read notice board' in live.interact(w.player.position-Vector3.UP*.85,false))
	await press(KEY_J)
	sheet=live.get_node('CharacterSheet')
	assert(spoken(sheet,'halfpenny') or spoken(sheet,'half a penny'))
	await capture('margin')
	await press(KEY_ESCAPE)
	await approach(king,-1.8)
	set_meta('audio_probe',true)
	await press(KEY_J)
	sheet=live.get_node('CharacterSheet')
	assert(spoken(sheet,'A black arrow'))
	audience_take('') # royal_2 held back
	w._inventory.remove(B.PLANKS,w._inventory.count_of(B.PLANKS))
	await tap(sheet.card.get_node('Deliver'))
	assert(spoken(sheet,'Bring it all together') and not spoken(sheet,'tired rider'))
	var refusal=audience_take('royal_1')
	for need in live.writs.BOOK.beacons.needs: w._inventory.add(need[0],need[1])
	await tap(sheet.card.get_node('Deliver'))
	assert(spoken(sheet,'tired rider'))
	assert(not is_instance_valid(refusal) or not refusal.playing)
	audience_take('beacons_3')
	await capture('thanks')
	await press(KEY_ESCAPE)
	await press(KEY_J)
	sheet=live.get_node('CharacterSheet')
	assert(spoken(sheet,'asked for names') and not spoken(sheet,'tired rider'))
	audience_take('') # bowyers_0 held back
	await press(KEY_ESCAPE)
	remove_meta('audio_probe')
	w.queue_free()
	await process_frame
	await process_frame
	print('WRIT_VOICES_OK')
	quit()
