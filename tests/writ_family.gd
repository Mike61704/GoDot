extends 'res://tests/writ_house.gd'

func step_to(p:Vector3):
	var player=w.player
	player.set_physics_process(false)
	for i in 90:
		await physics_frame
		var d:Vector3=p-player.position
		var flat:=Vector2(d.x,d.z)
		if flat.length()<.16: break
		if i==89:
			print('FIELD_STOP ',player.position,' -> ',p)
			assert(false,'escort path blocked')
		player.move_and_turn(1.0/60,Vector2(0,1),atan2(-d.x,-d.z),-.12,d.y>0 and player.is_on_floor())
	player.set_physics_process(true)

func escort(q:Dictionary):
	var service=live.writs.field
	var last:int=q.trail.size()-1
	var start:int=q.cursor
	for i in range(start,last+1):
		var p:Vector3=live.writs.point(q.trail[i])
		await step_to(p)
		for j in 80:
			await physics_frame
			if q.cursor>=i: break
		if q.cursor<i: print('FIELD_STRANDED ',q.cursor,' at ',p,' ',live.message)
		assert(q.cursor>=i)
		if i==5:
			var lead=service.scenes[q.id].get_node('Kin0')
			print('FIELD_CAMERA gap=',lead.position.distance_to(w.player.position-Vector3.UP*.84),' visible=',lead.visible)
			if lead.is_visible_in_tree():
				print('FIELD_CAMERA_BLOCKED follower covers the view on a shared peg')
				quit(1)
				return
			print('FIELD_CHECKPOINT saved=',q.cursor,' player=',w.player.position)
			assert(w._save_player())
			live.save()
			await reboot()
			q=live.state.writs[q.id]
			service=live.writs.field
			print('FIELD_RESTART loaded=',q.cursor,' player=',w.player.position)
			assert(q.cursor==5)
			assert(w.player.position.distance_to(p+Vector3.UP*.85)<.5)
			assert(service.scenes.has(q.id))
			var party=service.scenes[q.id]
			assert(party.get_node('Kin0').position.distance_to(p)<.1)
			assert(not party.get_node('Kin0').is_visible_in_tree())
			if q.field=='kin': assert(party.get_node('Kin1').position.distance_to(live.writs.point(q.trail[4]))<.1)
			# Look back from the previous peg. Progress stays put, the lead returns
			# and the second sibling now occupies our peg instead.
			await step_to(live.writs.point(q.trail[4]))
			for j in 3: await physics_frame
			assert(q.cursor==5 and party.get_node('Kin0').is_visible_in_tree())
			if q.field=='kin': assert(not party.get_node('Kin1').is_visible_in_tree())
			await step_to(p)
	assert(q.cursor==last)
	await visit(live.writs.point(q.route[0]),1.15)
	await press(Bindings.key('interact'))
	assert(not service.pending(q) and not service.scenes.has(q.id))
	await turn_in(q)

func run():
	root.size=Vector2i(1280,720)
	await boot()
	var q:=await open_job('lost')
	if q.is_empty(): return
	var aid:Vector3=live.writs.point(q.route[0])
	var camp:Vector3=live.writs.point(q.route[1])
	await visit(aid,1.25)
	# Field scenes stream on a .32 s scan, longer than visit's 15 frames.
	for i in 30:
		if live.writs.field.scenes.has(q.id): break
		await physics_frame
	assert('Ask Nell' in live.interact(w.player.position-Vector3.UP*.85,false))
	await press(Bindings.key('interact'))
	assert(q.stage==1)
	await visit(camp,2.35)
	w.player.view_pitch=-.34
	for i in 300:
		if live.message.begins_with('Owen:'): break
		await physics_frame
	if 'spring' not in live.message:
		print('VOICE_OWEN_MISSING ',live.message)
		quit(1)
		return
	await physics_frame
	if 'spring' not in live.street.caption.text or 'Pry open' not in live.label.text:
		print('VOICE_PRY_OBSCURED ',live.label.text)
		quit(1)
		return
	await capture('snare')
	assert(w._save_player())
	live.save()
	await reboot()
	q=live.state.writs[q.id]
	await visit(camp,1.3)
	assert('spring' not in live.message and q.stage==1)
	var save_path:String=live.path
	live.path=''
	await press(Bindings.key('interact'))
	live.path=save_path
	assert(q.stage==1 and 'Could not record' in live.message)
	await press(Bindings.key('interact'))
	assert(q.stage==2)
	assert('Owen:' in live.message and 'blue trail' in live.message)
	await visit(aid,1.25)
	await press(Bindings.key('interact'))
	assert(q.stage==2 and q.cursor<3,'No remote rescue')
	await visit(camp,1.2)
	var step:=Vector3i(live.writs.point(q.trail[1]).floor())
	var old:int=w.get_block_world(step.x,step.y,step.z)
	w.edit_block(step.x,step.y,step.z,B.STONE)
	var before:int=q.cursor
	await visit(live.writs.point(q.trail[2]),0)
	for j in 24: await physics_frame
	assert(q.cursor==before and 'Path blocked' in live.message)
	w.edit_block(step.x,step.y,step.z,old)
	await escort(q)
	await stop_world()
	print('WRIT_FAMILY_OK')
	quit()
