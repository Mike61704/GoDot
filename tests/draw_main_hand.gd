extends 'res://tests/writ_field.gd'

func run():
	root.size=Vector2i(1280,720)
	await boot()
	var inv:PlayerInventory=w._inventory
	assert(inv.add(202)==1 and inv.add(568)==1 and inv.wear('shield',568))
	var slots:=inv.snapshot_slots()
	for i in inv.HOTBAR_SIZE: slots[i]={id=B.STONE,count=3,engraving='home'}
	slots[10]={id=202,count=1}
	inv.restore_slots(slots)
	inv.select_slot(2)
	await press(Bindings.key('character'))
	var sheet=live.get_node('CharacterSheet')
	await click(sheet.card.get_node('Slot_weapon'))
	var list:ItemList=sheet.card.get_node('Pack')
	for i in list.item_count:
		if list.get_item_metadata(i)==202: list.select(i)
	list.grab_focus()
	await press(KEY_ENTER)
	await process_frame
	assert(inv.equipped.weapon==202 and inv.active_item()==B.STONE)
	if not sheet.card.has_node('Draw'):
		print('DRAW_FAIL ordinary weapon is equipped but cannot be drawn')
		quit(1)
		return
	await capture('main_draw')
	if w.player.touch_mode: await tap(sheet.card.get_node('Draw'))
	else: await pad(JOY_BUTTON_A)
	assert(inv.active_item()==202 and inv.selected_id()==0 and inv.snapshot_slots().has(slots[2]))
	assert(inv.count_of(B.STONE)==27 and inv.equipped.shield==568 and not inv.has(202))
	await press(KEY_ESCAPE)
	for i in 8: await physics_frame
	assert(w._arm_view._held_id==202 and w._arm_view._held.visible)
	for i in 8: await process_frame
	if w.hud._hot_slots[2].sw.texture!=Items.icon(202):
		print('DRAW_FAIL blank active weapon on HUD')
		quit(1)
		return
	assert(inv.hotbar_display()[2].id==0)
	await capture('main_held')
	inv.add(B.STONE,inv.TOTAL_SLOTS*inv.MAX_STACK)
	assert(inv.first_empty_slot()==-1)
	var before:=inv.snapshot_slots()
	await press(Bindings.key('character'))
	sheet=live.get_node('CharacterSheet')
	await click(sheet.card.get_node('Slot_weapon'))
	await click(sheet.card.get_node('Draw'))
	assert('Free' in sheet.feedback and before==inv.snapshot_slots() and inv.equipped.weapon==202)
	await press(KEY_ESCAPE)
	await stop_world()
	print('DRAW_MAIN_HAND_OK')
	quit()
