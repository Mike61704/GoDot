extends 'res://tests/writ_hollow.gd'
## First order after the press. A field proof does not substitute for the metal.
func prior(last:String):
	for name in ['beacons','bowyers','sealbreak','toll','ledger','fires','witness']:
		w._inventory.rewards['writ/royal/'+name]=true
		if name==last: break
	w._inventory.mark_dirty()

func reach(point:Vector3,dz:float,hint:String):
	await approach(point,dz)
	for i in 100:
		if hint in live.interact(w.player.position-Vector3.UP*.85,false): return
		await physics_frame
	print('COURT_MISSING ',point,' expected ',hint,' got ',live.interact(w.player.position-Vector3.UP*.85,false))
	quit(1)

func ledger() -> Dictionary:
	await reach(king,-1.75,'Talk to King')
	var q:=await open_job('ledger',true)
	if q.is_empty(): return {}
	assert('ledger' in live.writs.field.clue(q))
	var mark:=S.pos(q.route[0])
	marker(q,mark,'Flag')
	await reach(mark,1.5,'scrap')
	await use_action()
	var pit:=S.pos(q.route[1])
	marker(q,pit,'Dig')
	await reach(pit,1.1,'Mine')
	var cell:=Vector3i(pit.floor())+Vector3i.DOWN
	w._break_mine(cell,w.get_block_world(cell.x,cell.y,cell.z))
	assert(q.stage==2)
	await use_action()
	assert(q.stage==3)
	marker(q,king,'King')
	await reach(king,-1.75,'Talk to King')
	var inv:PlayerInventory=w._inventory
	inv.remove(303,inv.count_of(303))
	inv.add(302,6)
	await use_action()
	var sheet=live.get_node('CharacterSheet')
	var old:=inv.snapshot_slots()
	await click(sheet.card.get_node('Deliver'))
	check_layout(sheet.card)
	assert('Gold Ingot' in sheet.journal.note and inv.snapshot_slots()==old)
	await press(KEY_ESCAPE)
	inv.add(303,2)
	await turn_in(q)
	assert(inv.count_of(303)==0)
	return q

func run():
	root.size=Vector2i(1280,720)
	await boot()
	prior('toll')
	var q:=await ledger()
	if q.is_empty(): return
	var gold:int=w._inventory.gold
	await reboot()
	await reach(king,-1.75,'Talk to King')
	await use_action()
	var src:Dictionary=live.get_node('CharacterSheet').journal.source
	assert('Already' in live.writs.deliver(live,src,q))
	assert(w._inventory.gold==gold and live.writs.paid(live,q.id))
	await press(KEY_ESCAPE)
	await stop_world()
	print('WRIT_LEDGER_OK')
	quit()
