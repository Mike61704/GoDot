extends 'res://tests/writ_journal.gd'
## Flight card route. No warps, injected inventory or edits to the road.
const COURT='writ/court'
var hail:=''

func walk(points:Array) -> bool:
	var p=w.player
	p.set_physics_process(false)
	for point in points:
		var start:Vector3=p.position
		for frame in 720:
			await physics_frame
			if live.message.begins_with('Knight:') and '147' in live.message: hail=live.message
			var d:Vector2=point-Vector2(p.position.x,p.position.z)
			if d.length()<.16: break
			if frame==719 or p.position.y<93 or (frame%45==44 and p.position.distance_to(start)<.2):
				print('JOURNEY_BLOCKED ',p.position,' toward ',point)
				for i in p.get_slide_collision_count(): print('JOURNEY_HIT ',p.get_slide_collision(i).get_collider().get_path())
				await capture('blocked')
				quit(1)
				return false
			if frame%45==44: start=p.position
			p.move_and_turn(1.0/60,Vector2.DOWN,atan2(-d.x,-d.y),-.1,false,true)
	p.set_physics_process(true)
	await physics_frame
	return true

func run():
	campaign_seed=51708
	root.size=Vector2i(1440,960)
	await boot()
	print('JOURNEY_START ',w.player.position,' King ',king,' market ',board)
	assert(w.player.position.distance_to(Vector3(133.5,95.85,64.5))<.2)
	var sheet=await journal()
	await capture('journey')
	if not sheet.card.has_node('Court'):
		print('JOURNEY_MISSING no gate bearing before the first audience')
		quit(1)
		return
	assert(sheet.card.get_node('Court').has_focus())
	var lock:String=live.path+'.tmp'
	assert(DirAccess.make_dir_recursive_absolute(lock)==OK)
	await click(sheet.card.get_node('Court'))
	assert('Could not save' in sheet.journal.note and live.wayfinder.tracked(live)=='')
	assert(DirAccess.remove_absolute(lock)==OK)
	if w.player.touch_mode: await tap(sheet.card.get_node('Court'))
	else: await pad(JOY_BUTTON_A)
	assert(live.wayfinder.tracked(live)==COURT and live.state.writs.is_empty())
	await press(KEY_ESCAPE)
	await reboot()
	assert(live.wayfinder.tracked(live)==COURT)
	await press(Bindings.key('map'))
	var panel=w.hud.get_node('WorldMap')
	await click(panel.next_button)
	assert(panel.chart.selected==COURT and '139' in panel.status.text and '132' in panel.status.text)
	await press(KEY_ESCAPE)
	# Pass east of the market jug, then between the watch and apothecary.
	assert(await walk([Vector2(140.5,64.5),Vector2(140.5,85),Vector2(141.65,87),Vector2(141.65,91),Vector2(140.5,93),Vector2(140.5,112),Vector2(139.5,113),Vector2(139.5,132)]))
	print('JOURNEY_GATE ',w.player.position,' ',hail)
	await capture('gate')
	assert(await walk([Vector2(139.5,142.5),Vector2(147.5,142.5),Vector2(147.5,157.4)]))
	assert('King' in hail)
	var marks=live.wayfinder.markers(live).filter(func(m): return m.id==COURT)
	if marks.size()!=1 or marks[0].pos!=Vector2(king.x,king.z):
		print('JOURNEY_BACKTRACK ',marks)
		quit(1)
		return
	await pad(JOY_BUTTON_X)
	sheet=live.get_node('CharacterSheet')
	await pad(JOY_BUTTON_A)
	assert(live.wayfinder.tracked(live)=='writ/royal/beacons')
	await pad(JOY_BUTTON_B)
	assert(await walk([Vector2(147.5,142.5),Vector2(139.5,142.5),Vector2(139.5,113),Vector2(140.5,112),Vector2(140.5,91.2),Vector2(133.1,91.2)]))
	w.player.view_yaw=0
	w.player.view_pitch=-.25
	await capture('paper')
	if w.player.touch_mode: await zone('interact')
	else: await press(Bindings.key('interact'))
	sheet=live.get_node('CharacterSheet')
	check_layout(sheet.card)
	await click(sheet.card.get_node('Accept'))
	assert(live.state.writs['royal/beacons'].stage==1)
	var job=live.state.writs['local/(0, 0)/0']
	assert(job.kind=='cache' and live.wayfinder.tracked(live)=='writ/'+job.id)
	print('JOURNEY_NOTICE ',job.target)
	await press(KEY_ESCAPE)
	sheet=await journal()
	assert(not sheet.card.has_node('Court') and sheet.journal.selected==job.id)
	await press(KEY_ESCAPE)
	w.queue_free()
	await process_frame
	await process_frame
	print('WRIT_JOURNEY_OK')
	quit()
