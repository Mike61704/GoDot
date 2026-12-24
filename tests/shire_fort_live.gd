extends 'res://tests/city_market518.gd'
## Production scene: enter by the public gate, not by spawning inside a court.
func run():
	root.size=Vector2i(1280,720)
	for sample in [Vector2i(8,-7),Vector2i(1,-9),Vector2i(9,11)]:
		cell=sample
		key=str(cell)+'/'
		folder='user://shire_visit_'+str(Time.get_ticks_usec())
		await boot(false)
		assert(live.sites[cell].has('district_seed') and not live.homes[key].modern)
		var ok:bool=await court()
		await finish()
		if not ok:
			print('SHIRE_VISIT_FAILED ',cell)
			quit(1)
			return
	print('SHIRE_FORT_LIVE_OK')
	quit()

func court() -> bool:
	var use_key:=Bindings.key('interact')
	var tag:='shire_%d_%d_'%[cell.x,cell.y]
	w._time=.5
	if not await walk(Vector3(5,0,0),PI/2): return false
	w.player.move_and_turn(1.0/60,Vector2.ZERO,PI,.42)
	await shot(tag+'sign')
	if not await walk(Vector3(11,0,0),-PI/2): return false
	w.player.move_and_turn(1.0/60,Vector2.ZERO,PI,.38)
	await shot(tag+'gate')
	if not await walk(Vector3(11,0,6),PI): return false
	if not await walk(Vector3(10.15,0,6),PI/2): return false
	await physics_frame
	var hint:String=live.interact(feet(),false)
	print('FORT_KNIGHT ',cell,' ',hint)
	if not 'Knight' in hint: return false
	await press(use_key)
	if paused: return false
	if not await walk(Vector3(12.5,0,6),-PI/2): return false
	for frame in 30: await physics_frame
	hint=live.interact(feet(),false)
	print('FORT_COUNTER ',cell,' ',hint)
	if not 'Quartermaster' in hint: return false
	w.player.move_and_turn(1.0/60,Vector2.ZERO,-PI/2,.22)
	await shot(tag+'counter')
	w._inventory._reset_slots()
	w._inventory.gold=500
	await press(use_key)
	if not paused or not live.get_child(-1) is Market or live.get_child(-1).key!=key+ID: return false
	var panel:Market=live.get_child(-1)
	var item:int=panel.selected
	var cost:int=live.economy.price(panel.wear,item,true)
	var count:int=live.economy.lot(item)
	await click(button(panel,'Buy now'))
	assert(cost>0 and w._inventory.gold==500-cost and w._inventory.count_of(item)==count)
	await press(KEY_ESCAPE)
	if not await walk(Vector3(11,0,6),PI/2): return false
	if not await walk(Vector3(11,0,8),PI): return false
	await shot(tag+'court')
	hint=live.interact(feet(),false)
	print('FORT_KING ',cell,' ',hint)
	if not 'Royal writ' in hint: return false
	await press(use_key)
	if not paused or not live.has_node('CharacterSheet') or live.get_node('CharacterSheet').page!='Journal': return false
	await press(KEY_ESCAPE)
	if not await walk(Vector3(13,0,8),-PI/2): return false
	if not await walk(Vector3(13,0,10.4),PI): return false
	await physics_frame
	hint=live.interact(feet(),false)
	print('FORT_STEWARD ',cell,' ',hint)
	if not 'Crown Steward' in hint: return false
	await press(use_key)
	return paused and live.has_node('Estates')
