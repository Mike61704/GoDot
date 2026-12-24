extends 'res://tests/writ_live.gd'
## Isolate the listener and two real household actors without replacing Interact.
var home:='(0, 0)/'
const Market=preload('res://scripts/trade_panel.gd')
func family():
	w.player.set_physics_process(false)
	w.player.position=base+Vector3.UP*.85
	live.populate(base)
	for a in live.actors.values():
		if a.group in ['citizen','town']: a.node.visible=false
	var parent:Dictionary=live.actors[home+'family/0']
	parent.node.position=base+Vector3.FORWARD*1.75
	parent.node.show()
	parent.pause=live.clock+45

	w.player.view_yaw=0
	w.player.view_pitch=-.1
	return parent

func neighbours()->bool:
	live.set_physics_process(false)
	live.clock+=50
	live.street.stop(live.clock)
	set_meta('audio_probe',true)
	for a in live.actors.values():
		a.node.hide()
		a.next_vocal=INF
	for i in [4,5]:
		var child=live.actors[home+'family/'+str(i)]
		child.node.show()
		child.node.position=base+Vector3(i-4,0,-2)
		child.social_topic='play'
	var first:=''
	for beat in 3:
		live.clock+=5
		live.street.tick(live,base,false)
		var caption=live.street.caption
		print('PLAY ',live.street.who,' ',caption.text)
		if not caption.visible or ['writ','say','apples'][beat] not in caption.text: return false
		if beat==0: first=live.street.who
		assert(caption.text.begins_with('Child') and not live.street.own and (live.street.who==first)==(beat!=1))
	live.street.stop(live.clock)
	live.clock+=10
	var trader=live.actors[home+'merchant']
	trader.node.position=base+Vector3.FORWARD*2
	trader.node.show()
	trader.node.task=-1
	trader.last_vocal='reaction.merchant'
	trader.next_vocal=0
	live.field.next_scan=0
	live.field.next_call=0
	live.field.listen(live,base,false)
	var take=live.Audio.speaker.get_ref()
	assert(take and take.playing and take.stream.resource_path.ends_with('voice.merchant.work.ogg'))
	live.speech.tick(live,base,false)
	print('WORK ',live.street.caption.text)
	if live.street.caption.text!='Merchant: Short a copper. Count it again.': return false
	live.hit(trader,1,true)
	assert(not take.playing and not live.street.caption.visible)
	var alarm=live.Audio.speaker.get_ref()
	assert(alarm.playing and alarm.stream.resource_path.ends_with('voice.merchant.alarm.ogg'))
	assert(live.message=="Merchant: Guards! I'm under attack!")
	live.hit(trader,1,true)
	assert(alarm.playing and live.Audio.speaker.get_ref()==alarm)
	remove_meta('audio_probe')
	return true

func open_counter()->bool:
	# Same keeper. A working voice must not continue behind her shop, and a
	# rejected open must not play a greeting or a farewell.
	set_meta('audio_probe',true)
	var trader=live.actors[home+'merchant']
	trader.node.position=live.ShopShift.station(live,trader)
	var feet:Vector3=trader.node.position+Vector3.BACK
	w.player.position=feet+Vector3.UP*.85
	live.speech.stop(live)
	live.clock+=90
	w._time=.5
	live.Audio.deadlines.clear()
	assert('Trade with Merchant' in live.interact(feet,false))
	w.player.inventory_open=true
	live.interact(feet,true)
	w.player.inventory_open=false
	var bad=live.Audio.speaker.get_ref() if live.Audio.speaker else null
	if is_instance_valid(bad):
		print('VOICE_REFUSED_SHOP ',bad.stream.resource_path.get_file())
		return false
	await process_frame
	assert(not live.Audio.speaker or not live.Audio.speaker.get_ref())
	trader.last_vocal='reaction.merchant'
	trader.next_vocal=0
	live.field.next_call=0
	live.field.listen(live,feet,false)
	live.speech.tick(live,feet,false)
	var take=live.Audio.speaker.get_ref()
	assert(take.playing and live.street.caption.text.begins_with('Merchant: Short'))
	live.interact(feet,true)
	var panel=live.get_child(-1)
	assert(paused and panel is Market and panel.active)
	if take.playing or live.street.caption.visible:
		print('VOICE_WORK_IN_SHOP')
		panel.close()
		return false
	assert(live.Audio.speaker.get_ref().stream.resource_path.ends_with('voice.merchant.greet.ogg'))
	var welcome=panel.card.get_children().filter(func(n): return n is Label and n.text=='Looking to buy, or looking to bargain?')
	if welcome.is_empty():
		print('VOICE_NO_GREETING_CAPTION')
		panel.close()
		return false
	await capture('counter')
	assert(welcome[0].get_rect().end.x<panel.card.size.x-10)
	for i in 220:
		if not live.Audio.speaker or not live.Audio.speaker.get_ref(): break
		await process_frame
	# Observe playback on the same close edge. Resuming world streaming can
	# take longer than the entire farewell on a cold headless run.
	var exits:=[]
	panel.tree_exiting.connect(func():
		var last=live.Audio.speaker.get_ref() if live.Audio.speaker else null
		if last and last.playing and last.bus=='Dialogue': exits.append(last.stream.resource_path.get_file()))
	var closed:=Time.get_ticks_msec()
	panel.close()
	await process_frame
	await process_frame
	print('COUNTER_RESUME ',Time.get_ticks_msec()-closed,' ms, exit cues=',exits)
	assert(exits==['voice.merchant.farewell.ogg'])
	live.speech.tick(live,feet,false)
	assert(live.street.caption.visible and live.street.caption.text=='Merchant: Spend the change wisely.')
	live.speech.interrupt(live)
	w._time=.8
	trader.line_index=0
	assert('Talk to Merchant' in live.interact(feet,true))
	live.speech.tick(live,feet,false)
	assert(live.street.caption.text.begins_with('Merchant: A fair price'))
	if live.Audio.speaker and live.Audio.speaker.get_ref():
		print('VOICE_CHANGED_CAST ',live.Audio.speaker.get_ref().stream.resource_path.get_file())
		return false
	remove_meta('audio_probe')
	print('VOICE_COUNTER_OK')
	return true

func passive():
	# No input: a close speaker behind stone loses to a visible child.
	live.set_physics_process(false)
	live.street.stop(live.clock)
	live.clock+=35
	for a in live.actors.values(): a.node.hide()
	var adult=live.actors[home+'family/1']
	var child=live.actors[home+'family/4']
	adult.node.position=base+Vector3.FORWARD*3
	adult.node.show()
	child.node.position=base+Vector3.RIGHT*9
	child.node.show()
	var block:=Vector3i((base+Vector3.UP+Vector3.FORWARD).floor())
	var prev:int=w.get_block_world(block.x,block.y,block.z)
	w.edit_block(block.x,block.y,block.z,B.STONE)
	assert(not live.street.audible(live,adult,base))
	live.speech.nearby(live,base)
	assert(live.speech.owner=='')
	live.clock+=2
	child.node.position=base+Vector3.RIGHT*4
	child.node.task=0
	live.speech.nearby(live,base)
	assert(live.speech.owner==child.key and live.message.begins_with('Child:'))
	live.speech.tick(live,base,false)
	assert(live.street.caption.visible)
	live.speech.tick(live,base+Vector3.LEFT*9,false)
	assert(not live.street.caption.visible)
	w.edit_block(block.x,block.y,block.z,prev)
	live.clock+=6
	live.speech.nearby(live,base)
	assert(live.speech.owner=='' and child.rumour_after>live.clock)
	print('PASSIVE_OK wall / range / departure / cooldown')

func run():
	root.size=Vector2i(1280,720)
	await boot()
	var parent:Dictionary=family()
	var smith_first:Dictionary=live.actors[home+'court/smith']
	smith_first.node.position=base+Vector3.FORWARD*1.3
	smith_first.node.show()
	smith_first.pause=live.clock+60
	set_meta('audio_probe',true)
	var first_prompt:String=live.interact(base,true)
	assert('Talk to Smith' in first_prompt)
	assert(live.message=='Smith: '+live.speech.Rumours.DUTIES.Smith)
	var duty=live.speech.sound.get_ref()
	assert(duty.playing and duty.stream.resource_path=='res://assets/audio/writ517/local_smith.ogg')
	print('SMITH_DUTY ',live.message,' ',duty.stream.resource_path)
	# Repeat on the same tick. During cold streaming the real-time mixer can
	# finish and free a clip between rendered frames, before the threat test.
	var again:String=live.interact(base,true)
	assert('Talk to Smith' in again and live.speech.sound.get_ref()==duty and duty.playing)
	live.speech.tick(live,w.player.position,true)
	assert(not duty.playing and not live.street.caption.visible)
	remove_meta('audio_probe')
	smith_first.node.hide()
	live.clock+=5
	var q:Dictionary={id='royal/beacons',kind='beacons',town=home,stage=0,origin=live.writs.coords(king),target=live.writs.coords(board)}
	live.writs.active(live)[q.id]=q
	assert('Talk to Parent' in live.interact(base,false))
	await press(KEY_F)
	print('PARENT ',live.message)
	if 'lantern' not in live.message or 'arrow' in live.message:
		print('VOICE_PARENT_MISSING')
		quit(1)
		return
	var first:String=live.message
	await press(KEY_F)
	assert(live.message==first)
	await capture('parent')
	live.save()
	w.queue_free()
	await process_frame
	await process_frame
	await boot()
	parent=family()
	await pad(JOY_BUTTON_X)
	assert(live.message.begins_with('Parent:') and live.message!=first)
	print('PARENT_RETURN ',live.message)
	live.clock+=8
	live.writs.active(live)[q.id].stage=1
	var smith:Dictionary=live.actors[home+'court/smith']
	smith.node.position=base+Vector3.FORWARD*1.3
	smith.node.show()
	smith.pause=live.clock+60

	await press(KEY_F)
	assert(live.message.begins_with('Smith: Black iron'))
	await physics_frame
	await process_frame
	assert(live.street.caption.visible and live.street.caption.text==live.message)
	live.say('Collected a plank')
	await physics_frame
	await process_frame
	assert('Black iron' in live.street.caption.text and 'plank' in live.label.text)
	live.remove_actor(smith.key)
	assert(not live.street.caption.visible)
	passive()
	if not neighbours():
		print('VOICE_NEIGHBOURS_MISSING')
		quit(1)
		return
	if not await open_counter():
		quit(1)
		return
	w.queue_free()
	await process_frame
	await process_frame
	print('WRIT_RESIDENTS_OK')
	quit()
