extends 'res://tests/writ_assize.gd'
## Use the assigned frontier, not a fabricated plan. Skip travel and seals;
## they have their own full integration tests in writ_assize and writ_court.
func hold_attack(down:bool):
	if w.player.touch_mode:
		var touch:=InputEventScreenTouch.new()
		touch.position=w.get_node('TouchControls').zones.attack.get_center()
		touch.pressed=down
		root.push_input(touch,true)
	elif '--pad' in OS.get_cmdline_user_args():
		var trigger:=InputEventJoypadMotion.new()
		trigger.axis=JOY_AXIS_TRIGGER_RIGHT
		trigger.axis_value=1.0 if down else 0.0
		root.push_input(trigger,true)
	else:
		var mouse:=InputEventMouseButton.new()
		mouse.button_index=MOUSE_BUTTON_LEFT
		mouse.pressed=down
		root.push_input(mouse,true)

func revisit(q:Dictionary,boss:Vector3,entry:Vector3):
	var key:String=q.vault+'warden'
	var xp:int=live.xp
	var day:int=live.state['dead/'+key]
	var cell:=S.region(boss)
	await stream_to(king+Vector3.FORWARD*1.75)
	assert(live.try_save() and w._save_player())
	await reboot()
	var restored:Dictionary=live.state.writs[q.id]
	assert(restored.stage==2 and not is_same(restored,q) and live.xp==xp)
	await stream_to(boss)
	assert(live.state['dead/'+key]==day and not live.actors.has(key))
	w._day=day+live.vaults.Cycle.DAYS+1
	live.populate(boss)
	assert(live.state.has('dead/'+key))
	# The entry tile is the head of the descent. Walk out past its lip.
	await stream_to(entry)
	var plan:Dictionary=live.vaults.plans[cell]
	var base_at:=Vector3(cell.x*256,0,cell.y*256)
	print('ORDERS_LIP entry=',entry-base_at,' stair=',plan.entry,' occupied=',live.vaults.Cycle.occupied(plan,entry-base_at),' death=',live.state.get('dead/'+key))
	assert(live.vaults.Cycle.occupied(plan,entry-base_at) and live.state.has('dead/'+key))
	await stream_to(entry+Vector3.FORWARD*2)
	var v:Dictionary=live.vaults.active[cell]
	assert(not live.state.has('dead/'+key) and not live.vaults.solved(live,v))
	for i in 2: live.state[q.vault+str(i)]=live.vaults.answer(v.plan,i)
	await stream_to(boss+Vector3.FORWARD*3)
	var again:Dictionary=live.actors[key]
	assert(again.order_phase==1 and again.hp==again.max_hp and not again.has('guard_assist'))
	assert(live.xp==xp and restored.stage==2)
	print('ORDERS_REVISIT day=',w._day,' xp=',live.xp,' quest=',restored.stage,' new hp=',again.hp)
	return true

func run():
	var args:=OS.get_cmdline_user_args()
	var stationary:bool='--sword' in args or '--aided' in args or '--kit' in args
	var aided:bool='--aided' in args or '--kit' in args
	root.size=Vector2i(577,360) if '--small' in args else Vector2i(1280,720)
	await boot()
	prior('witness')
	var q:=await open_job('assize',true)
	if q.is_empty(): return
	var entry:=S.pos(q.route[0])
	await stream_to(entry)
	for i in 120:
		if q.stage==1: break
		await physics_frame
	var v:Dictionary=live.writs.field.Vault.chamber(live,q)
	assert(q.stage==1 and v.plan.tier==5)
	print('ORDERS_ROUTE ',entry,' ',q.vault,' ',v.plan.style)
	live.level=9
	live.stats.Strength=12
	live.stats.Vitality=4
	live.health=live.max_health
	live.state.hunger=55.0
	var inv:PlayerInventory=w._inventory
	inv.equipped={weapon=663,head=660,chest=662,shield=568}
	if stationary and '--kit' not in args: inv.equipped={weapon=204}
	var slots:=inv.snapshot_slots()
	slots[0]={}
	inv.restore_slots(slots)
	assert(inv.draw_equipped())
	for i in 2: live.state[q.vault+str(i)]=live.vaults.answer(v.plan,i)
	var boss:=S.pos(q.route[1])
	live.set_physics_process(false)
	w.player.view_yaw=PI
	w.player.view_pitch=-.22
	await stream_to(boss+Vector3.FORWARD*(3.0 if stationary else 3.8))
	var a:Dictionary=live.actors[q.vault+'warden']
	for i in 155: await physics_frame
	if aided:
		assert(live.conjure.join(live) and live.arcana.cast(live,'summon'))
		for i in 3: assert(live.arcana.learn(live,'heal'))
		assert(live.conjure.defenders().size()==1)
	live.set_physics_process(true)
	AudioServer.set_bus_mute(0,true)
	var start:float=live.clock
	for i in (1 if stationary else 25): await physics_frame
	assert(a.has('tell') and a.tell.style=='lance')
	if not stationary: await capture('orders')
	print('ORDERS_VIEW ',a.title,' ',a.node.position,' ',w.player.position,' ',a.get('order_phase',0),' ',live.message)
	var cam:Camera3D=w.player.get_node('Camera3D')
	hold_attack(true)
	var xp:int=live.xp
	var seen:={}
	var hp:int=live.health
	var damage:=0
	var healed:=0
	var fell:=false
	var last_oath_resolved:=false
	for frame in 1200:
		await physics_frame
		if live.hurt_until-live.clock>2:
			fell=true
			damage+=hp
			break
		if a.hp<=0: break
		var aim:Vector3=live.body_bounds(a).get_center()-cam.global_position
		var yaw:=atan2(-aim.x,-aim.z)
		var move:=Vector2.ZERO
		var pitch:=asin(aim.normalized().y)
		if a.has('tell') and a.tell.released and a.tell.style=='hollow': last_oath_resolved=true
		if a.has('tell') and not a.tell.released:
			var elapsed:float=live.clock-a.special_start
			var pos:Vector3=w.player.position-Vector3.UP*.84
			if a.tell.style=='lance' and a.tell.contains(a.tell.to_local(pos)):
				move.x=1
			elif a.tell.style=='hollow' and pos.distance_to(a.node.position)>1.65:
				move.y=1
			if elapsed>.32 and not seen.has(a.order_phase):
				seen[a.order_phase]=true
				print('ORDERS_BEAT ',a.order_phase,' ',a.tell.style,' hp=',a.hp,' hero=',hp)
				if not stationary and a.order_phase>1: await capture('phase'+str(a.order_phase))
		elif live.clock<a.get('open_until',0) and not seen.has('miss'):
			seen.miss=true
			assert(live.health==hp)
			if not stationary: await capture('opening')
		elif aim.length()>3.35: move.y=1
		w.player.move_and_turn(1.0/60,Vector2.ZERO if stationary else move,yaw,pitch,false)
		damage+=hp-live.health
		if aided and healed==0 and live.health<=live.max_health-14:
			var before:int=live.health
			assert(live.arcana.cast(live,'heal'))
			healed=live.health-before
		hp=live.health
	hold_attack(false)
	await physics_frame
	await physics_frame
	print('ORDERS_RESULT time=',live.clock-start,' target=',a.hp,' health=',0 if fell else live.health,' healed=',healed,' damage=',damage,' xp=',live.xp-xp,' stages=',seen,' pos=',w.player.position,' quest=',q.stage,' ',live.message)
	var ready:bool=a.hp<=0 and q.stage==2 and v.cleared and live.xp-xp==live.Progression.reward(a) and seen.size()==4 and last_oath_resolved
	if stationary:
		if '--kit' in args: ready=a.hp<=0 and q.stage==2 and damage>14 and live.xp>xp
		else: ready=fell and a.hp>0 and q.stage==1 and live.xp==xp and not v.cleared
		ready=ready and (not aided or healed==14)
	if ready and not stationary: ready=(await revisit(q,boss,entry))==true
	AudioServer.set_bus_mute(0,false)
	await stop_world()
	if not ready:
		print('ORDERS_FRONTIER_MISSING')
		quit(1)
		return
	print('WARDEN_LOADOUT_OK' if stationary else 'WARDEN_FRONTIER_OK')
	quit()
