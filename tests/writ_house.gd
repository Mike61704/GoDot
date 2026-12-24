extends 'res://tests/writ_field.gd'

func indoors(q:Dictionary):
	var nest:Vector3=live.writs.point(q.route[0])
	var door:Vector3=live.writs.point(q.route[1])
	var front:Vector3=(door-nest).normalized()
	await visit(door,front.z*1.2)
	assert('oak door' in live.interact(w.player.position-Vector3.UP*.85,false))
	if not live.homes[TOWN].nearby(door).manual: await press(Bindings.key('interact'))
	for i in 20: await physics_frame
	w.player.set_physics_process(false)
	for i in 80:
		await physics_frame
		w.player.move_and_turn(1.0/60,Vector2(0,1),PI if front.z<0 else 0.0,-.44,false)
		if w.player.position.distance_to(nest)<1.82: break
	w.player.set_physics_process(true)
	await physics_frame
	print('FIELD_ROOM ',w.player.position,' ',live.interact(w.player.position-Vector3.UP*.85,false))
	assert(w.player.position.distance_to(nest)<2.1)

func foes(q:Dictionary) -> Array:
	return live.actors.values().filter(func(a): return a.get('writ')==q.id)

func fight(q:Dictionary,count:int):
	for i in 120:
		await physics_frame
		if foes(q).size()==count: return
	print('FIELD_CAP ',live.actors.size(),' spawned ',foes(q).size(),' ',q)
	assert(false,'Missing encounter')

func strike_foe(a:Dictionary):
	var camera:Camera3D=w.player.get_node('Camera3D')
	w._inventory.select_slot(4)
	var aim:Vector3=live.body_bounds(a).get_center()-camera.global_position
	w.player.view_yaw=atan2(-aim.x,-aim.z)
	w.player.view_pitch=asin(aim.normalized().y)
	await physics_frame
	await physics_frame
	var hp:int=a.hp
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=down
		root.push_input(e,true)
		if down:
			for i in 36:
				await physics_frame
				if a.hp<hp: break
	print('FIELD_SWING ',a.key,' hp ',hp,' → ',a.hp,' assist=',a.get('guard_assist'))
	assert(a.hp<hp and a.get('guard_assist',false))

func run():
	root.size=Vector2i(1280,720)
	await boot()

	var q:=await open_job('brood')
	if q.is_empty(): return
	await indoors(q)
	w._inventory.select_slot(4)
	w.player.view_pitch=-.7
	await capture('nest')
	await press(Bindings.key('interact'))
	assert(q.stage==1)
	await fight(q,2)
	await capture('spiders')
	var pair:=foes(q)
	assert(pair[0].key!=pair[1].key)
	var nest:Vector3=live.writs.point(q.route[0])
	assert(pair.all(func(a): return a.home.distance_to(nest)<2.1 and a.kind=='giant_spider'))
	var feet:Vector3=w.player.position-Vector3.UP*.85
	for a in pair:
		print('FIELD_SPAWN ',a.home,' distance=',feet.distance_to(a.home))
		assert(feet.distance_to(a.home)>1.3,'Spider spawned underfoot')
	live.Life.guard_hit(live,pair[0],999)
	assert(pair[0].hp>0 and q.stage==1)
	var old_key:String=pair[0].key
	live.remove_actor(old_key)
	await fight(q,2)
	assert(live.actors[old_key].hp>1 and q.stage==1)
	var xp:int=live.xp
	var packs:int=w._inventory.packs.size()
	live.player_hit(live.actors[old_key],999)
	assert(q.stage==1 and live.xp==xp and packs==w._inventory.packs.size())
	await reboot()
	q=live.state.writs[q.id]
	await indoors(q)
	await fight(q,1)
	var survivor:Dictionary=foes(q)[0]
	assert(survivor.key!=old_key and q.stage==1)
	await strike_foe(survivor)
	if survivor.hp>0: live.Life.guard_hit(live,survivor,999)
	assert(q.stage==2 and foes(q).is_empty())
	var sounds:=[]
	set_meta('audio_probe',true)
	live.Audio.deadlines.clear()
	live.field.child_entered_tree.connect(func(n):
		if n is AudioStreamPlayer or n is AudioStreamPlayer3D:
			if n.stream and n.stream.resource_path.get_file() in ['brood_break.ogg','ui.select.ogg']:
				sounds.append(n.stream.resource_path.get_file()))
	w._inventory.set_creative(true)
	await press(Bindings.key('interact'))
	assert(q.stage==2 and sounds.is_empty())
	w._inventory.set_creative(false)
	await press(Bindings.key('interact'))
	remove_meta('audio_probe')
	assert(sounds==['brood_break.ogg' if 'brood_break' in preload('res://scripts/writ_bank.gd').TAKES.values() else 'ui.select.ogg'])
	assert(q.stage==3 and not live.writs.field.scenes.has(q.id))
	await turn_in(q)
	await reboot()
	assert(not live.state.writs.has(q.id) and live.writs.paid(live,q.id))
	await stop_world()
	print('WRIT_HOUSE_OK')
	quit()
