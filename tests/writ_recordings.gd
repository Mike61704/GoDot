extends 'res://tests/writ_live.gd'
const Recorded=preload('res://scripts/writ_audio.gd')
const Lines=preload('res://scripts/writ_voices.gd')

func run():
	root.size=Vector2i(1280,720)
	await boot()
	await approach(king,-1.8)
	set_meta('audio_probe',true)
	var line:String=Lines.COURT.beacons[0]
	assert(Recorded.cue('court','King',line)=='beacons_0')
	assert(Recorded.speak(live.field,'court','Knight',line)==null)
	assert(Recorded.speak(live.field,'court','King',line+' ')==null)
	assert(Recorded.speak(live.field,'local','King',line)==null)
	var notice:String=live.speech.Rumours.DUTIES.Villager
	for role in ['Parent','Merchant','Traveler','Neighbor','Farmer']:
		assert(Recorded.speak(live.field,'local',role,notice)==null)
	assert(Recorded.recording('missing')==null)
	assert(Recorded.Bank.TAKES.size()==64)
	assert(Recorded.recording('mite_snap')==null)
	assert(Recorded.cue('local','Villager',notice)=='')
	assert(Recorded.cue('challenge','necromancer','Another name for my roll.')=='')
	for id in Recorded.Bank.TAKES.values():
		var clip=Recorded.recording(id)
		assert(clip is AudioStreamOggVorbis and clip.get_length()>0 and not clip.loop)
		assert(clip.resource_path==Recorded.DIR+id+'.ogg')
	print('REVIEWED_IMPORTS ',Recorded.Bank.TAKES.size())
	await press(Bindings.key('interact'))
	var sheet=live.get_node('CharacterSheet')
	assert(paused and sheet.card.has_node('Accept'))
	var voice=live.Audio.speaker.get_ref() if live.Audio.speaker else null
	if not voice or not voice.playing or not voice.stream.resource_path.ends_with('/beacons_0.ogg'):
		print('MISSING_OFFER_RECORDING ',voice)
		sheet.close()
		w.queue_free()
		await create_timer(.35).timeout
		quit(1)
		return
	print('AUDIENCE ',voice.stream.resource_path,' ',voice.bus,' ',voice.stream.get_length())
	assert(voice.bus=='Dialogue' and voice.get_parent()==sheet)
	assert(voice.process_mode==Node.PROCESS_MODE_ALWAYS)
	assert(not live.Audio.emit(live.field,'voice.merchant.work',king,1))
	live.Audio.deadlines.clear()
	sheet.paint()
	assert(live.Audio.speaker.get_ref()==voice and voice.playing)
	sheet.close()
	assert(not voice.playing)
	await process_frame
	live.open_character()
	sheet=live.get_node('CharacterSheet')
	sheet.change_tab('Journal')
	assert(not live.Audio.speaker or not live.Audio.speaker.get_ref())
	sheet.close()
	await process_frame
	await approach(king,-1.8)
	await press(Bindings.key('interact'))
	sheet=live.get_node('CharacterSheet')
	voice=live.Audio.speaker.get_ref()
	assert(voice.playing)
	sheet.change_tab('Skills')
	assert(not voice.playing)
	live.Audio.deadlines.clear()
	sheet.change_tab('Journal')
	assert(not live.Audio.speaker or not live.Audio.speaker.get_ref())
	sheet.close()
	await process_frame
	await approach(board,2.1)
	await press(Bindings.key('interact'))
	sheet=live.get_node('CharacterSheet')
	assert(not sheet.journal.source.royal and not live.Audio.speaker)
	sheet.close()
	await process_frame
	await approach(king,-1.8)
	await press(Bindings.key('interact'))
	sheet=live.get_node('CharacterSheet')
	voice=live.Audio.speaker.get_ref()
	await click(sheet.card.get_node('Accept'))
	assert(not is_instance_valid(voice) or not voice.playing)
	assert(live.state.writs.has('royal/beacons'))
	var reply=live.Audio.speaker.get_ref() if live.Audio.speaker else null
	if 'beacons_1' in Recorded.Bank.TAKES.values():
		assert(reply and reply.stream.resource_path.ends_with('/beacons_1.ogg'))
	else: assert(not reply)
	sheet.close()
	remove_meta('audio_probe')
	w.queue_free()
	await create_timer(.35).timeout
	print('WRIT_RECORDINGS_OK')
	quit()
