extends 'res://tests/writ_live.gd'
## Disposable seed. Use the same Interact, sheet and mining paths as gameplay.
const TOWN='(0, 0)/'

func stop_world():
	w.queue_free()
	await process_frame
	await process_frame

func reboot():
	await stop_world()
	await boot()

func visit(at:Vector3,dz:float):
	await approach(at,dz)
	for i in 15: await physics_frame
	print('FIELD_AT ',w.player.position,' ',live.interact(w.player.position-Vector3.UP*.85,false))

func open_job(kind:String,royal:=false) -> Dictionary:
	if not royal:
		for i in live.writs.LOCAL.size():
			w._day=1+7*i
			if live.writs.local_kind(campaign_seed,Vector2i.ZERO,w._day)==kind: break
	await visit(king if royal else board,-1.75 if royal else 2.1)
	if w.player.touch_mode: await zone('interact')
	else: await press(Bindings.key('interact'))
	var sheet=live.get_node('CharacterSheet')
	var offer:Dictionary=live.writs.offer(live,sheet.journal.source)
	if offer.get('kind')!=kind:
		print('FIELD_MISSING ',kind,' got ',offer.get('kind'),' deck=',live.writs.LOCAL)
		quit(1)
		return {}
	check_layout(sheet.card)
	if w.player.touch_mode: await tap(sheet.card.get_node('Accept'))
	else: await click(sheet.card.get_node('Accept'))
	assert(not sheet.card.has_node('Deliver'))
	check_layout(sheet.card)
	var q:Dictionary=live.state.writs[offer.id]
	var stored:Array=q.target.duplicate()
	offer.target[0]+=1
	assert(q.target==stored and not is_same(q.target,offer.target))
	if offer.has('route'):
		offer.route[0][0]+=5
		assert(q.route[0]!=offer.route[0])
	assert('first' in live.writs.deliver(live,sheet.journal.source,q))
	await press(KEY_ESCAPE)
	print('FIELD_ACCEPT ',q.id,' ',q.kind,' at ',q.target)
	return q

func turn_in(q:Dictionary):
	var royal:bool=q.kind in live.writs.ROYAL
	await visit(king if royal else board,-1.75 if royal else 2.1)
	if w.player.touch_mode: await zone('interact')
	else: await press(Bindings.key('interact'))
	var sheet=live.get_node('CharacterSheet')
	var gold:int=w._inventory.gold
	var prize:int=live.writs.BOOK[q.kind].get('item',0)
	if prize:
		assert(sheet.card.get_node('Prize').texture==Items.icon(prize) and not w._inventory.has(prize))
	check_layout(sheet.card)
	if w.player.touch_mode: await tap(sheet.card.get_node('Deliver'))
	else: await click(sheet.card.get_node('Deliver'))
	assert(w._inventory.gold==gold+live.writs.BOOK[q.kind].gold)
	assert('Already' in live.writs.deliver(live,sheet.journal.source,q))
	if prize:
		var worn:bool=w._inventory.equipped.get(w._inventory.gear_slot(prize),0)==prize
		assert(sheet.card.has_node('EquipPrize')!=worn,'Offer Equip now only for a different prize')
		assert(w._inventory.count_of(prize)==1)
	check_layout(sheet.card)
	await press(KEY_ESCAPE)

func run():
	root.size=Vector2i(1280,720)
	await boot()
	var q:=await open_job('cache')
	if q.is_empty(): return
	var mark:Vector3=live.writs.destination(q,live)
	await visit(mark,1.8)
	await capture('flag')
	if w.player.touch_mode: await zone('interact')
	else: await press(Bindings.key('interact'))
	assert(q.stage==1)
	var pit:Vector3=live.writs.destination(q,live)
	assert(mark.distance_to(pit)>8)
	await reboot()
	q=live.state.writs[q.id]
	assert(q.stage==1 and live.writs.destination(q,live)==pit)
	await visit(pit,1.55)
	w.player.view_pitch=-.87
	await capture('dig')
	await press(Bindings.key('interact'))
	assert(q.stage==1)
	var cell:=Vector3i(pit.floor())+Vector3i.DOWN
	var other:=cell+Vector3i.RIGHT
	w._break_mine(other,w.get_block_world(other.x,other.y,other.z))
	assert(q.stage==1)
	await physics_frame
	for down in [true,false]:
		if w.player.touch_mode:
			var finger:=InputEventScreenTouch.new()
			finger.position=w.get_node('TouchControls').zones.attack.get_center()
			finger.pressed=down
			root.push_input(finger,true)
		else:
			var swing:=InputEventMouseButton.new()
			swing.button_index=MOUSE_BUTTON_LEFT
			swing.pressed=down
			root.push_input(swing,true)
		if down:
			for i in 150:
				await physics_frame
				if i==6: print('FIELD_MINE aim=',w._mine_cell,' progress=',w._mine_progress)
				if q.stage==2: break
	assert(w.get_block_world(cell.x,cell.y,cell.z)==B.AIR)
	assert(q.stage==2)
	await reboot()
	q=live.state.writs[q.id]
	assert(q.stage==2)
	await visit(pit,1.1)
	w.player.view_pitch=-1.05
	await capture('coffer')
	if w.player.touch_mode: await zone('interact')
	else: await pad(JOY_BUTTON_X)
	assert(q.stage==3)
	var slots:Array[Dictionary]=w._inventory.snapshot_slots()
	# Use the same nested numeric type as an existing JSON save (float).
	slots[4].smith={marks=['ash','oak'],serial=26.0}
	w._inventory.restore_slots(slots)
	slots[4].smith.marks.clear()
	var kept:Dictionary=w._inventory.snapshot_slots()[4]
	assert(kept.smith.marks==['ash','oak'])
	await turn_in(q)
	assert(w._inventory.snapshot_slots()[4]==kept)
	await reboot()
	assert(w._inventory.snapshot_slots()[4]==kept)
	assert(not live.state.writs.has(q.id) and live.writs.paid(live,q.id))
	await stop_world()
	print('WRIT_FIELD_OK')
	quit()
