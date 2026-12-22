extends 'res://tests/wolf_friend_test.gd'

const Store = preload('res://scripts/chest_store.gd')

func run():
	setup()
	await physics_frame
	live.add_actor(DEN,'animal','wolf',SITE)
	inv.add(312)
	friend.gear_hint(live,FEET,true)
	var bag := inv.snapshot_slots()
	var worn := {'id':205, 'count':1, 'wear':7, 'rune':{'charges':2}}
	bag[0] = worn.duplicate(true)
	inv.restore_slots(bag)
	inv.storage[Store.WOLF] = [{'slot':0, 'id':205, 'count':1, 'wear':3, 'rune':{'charges':5}}]
	assert(Store.transfer(live,Store.WOLF,false,0,true,-1))
	assert(inv.load_from_disk())
	var stored := Store.slots(live,Store.WOLF)
	assert(stored[0].get('wear') == 3 and stored[1].get('wear') == 7 and stored[1].rune.charges == 2, 'do not merge or strip worn gear')
	assert(Store.transfer(live,Store.WOLF,true,1,false,35))
	assert(inv.snapshot_slots()[35] == stored[1] and not stored[1].has('slot'), 'withdraw metadata without storage slot')
	assert(inv.load_from_disk() and inv.snapshot_slots()[35] == stored[1], 'withdrawn bag gear survives reload')
	# Drag onto a differently worn copy swaps ownership without merging either.
	assert(Store.transfer(live,Store.WOLF,false,35,true,0))
	assert(inv.snapshot_slots()[35].get('wear') == 3)
	assert(inv.load_from_disk() and Store.slots(live,Store.WOLF)[0] == stored[1])
	assert(inv.snapshot_slots()[35] == stored[0], 'swapped bag gear survives reload')
	# A malformed or colliding record must not be silently overwritten on transfer.
	for row in [{'slot':0,'id':311,'count':1},{'slot':2.5,'id':311,'count':1},{'slot':1,'id':311,'count':'bad'}]:
		inv.storage[Store.WOLF].append(row)
		var before := inv.save_data()
		assert(not Store.transfer(live,Store.WOLF,true,0,false,-1))
		assert(inv.save_data()==before)
		inv.storage[Store.WOLF].pop_back()
	# New plain bows must not stack onto the worn bow we just withdrew.
	bag = inv.snapshot_slots()
	inv.add(Blocks.Id.LOG, PlayerInventory.TOTAL_SLOTS * PlayerInventory.MAX_STACK)
	assert(not inv.fits(205,1) and inv.add(205) == 0, 'worn gear is not spare stack capacity')
	inv.restore_slots(bag)
	assert(inv.add(205,2) == 2)
	assert(inv.snapshot_slots()[35] == stored[0] and inv.snapshot_slots()[0] == {'id':205,'count':2}, 'plain gear stays separate from worn gear')
	# Plain loot follows the bag cap on both sides. Check both drag and quick
	# transfer, plus swaps against a worn bow and the hard 64-item limit.
	assert(inv.add(407,17)==17)
	inv.storage[Store.WOLF].append({'slot':3,'id':407,'count':1})
	assert(Store.transfer(live,Store.WOLF,false,0,true,0))
	assert(inv.snapshot_slots()[0]==stored[1] and Store.slots(live,Store.WOLF)[0].count==2)
	assert(Store.transfer(live,Store.WOLF,true,0,false,0))
	assert(Store.transfer(live,Store.WOLF,false,1,true,3))
	assert(Store.slots(live,Store.WOLF)[3].count==18)
	assert(Store.transfer(live,Store.WOLF,false,0,true,-1))
	assert(inv.load_from_disk())
	var split := Store.slots(live,Store.WOLF)
	assert(split[1]=={'id':205,'count':2} and split[2].is_empty())
	assert(split[0]==stored[1] and inv.snapshot_slots()[35]==stored[0] and inv.count_of(205)==1)
	var snapshot:=inv.snapshot_slots()
	inv._slots[0]={'id':205,'count':65}
	assert(not Store.transfer(live,Store.WOLF,false,0,true,2))
	assert(not Store.transfer(live,Store.WOLF,true,0,false,0))
	assert(not Store.transfer(live,Store.WOLF,false,0,true,1))
	assert(inv._slots[0].count==65 and Store.slots(live,Store.WOLF)==split)
	inv.restore_slots(snapshot)
	# The pack panel is closed: use ordinary inventory operations from here on.
	var hud := GameHUD.new()
	w.add_child(hud)
	w.hud = hud
	hud.player = w.player
	hud.attach_inventory(inv)
	hud._toggle_inv()
	var plain := {'id':205,'count':1}
	assert(inv.add(205)==1 and inv._slots[0]==plain)
	hud._move_stack(35,34)
	assert(inv._slots[34]==stored[0], 'drag to empty must retain rune charges')
	hud._move_stack(0,34)
	assert(inv._slots[0]==stored[0] and inv._slots[34]==plain, 'same ID different gear swaps')
	hud._drag_slot=0
	hud._drag_stack=inv._slots[0].duplicate(true)
	hud._quick_move()
	assert(inv._slots[9]==stored[0] and inv._slots[34]==plain and inv._slots[0].is_empty(), 'quick move finds empty slot rather than merging into plain gear')
	var held:=inv.op_slot(9,{},1)
	assert(held==stored[0] and inv.op_slot(34,held,1)==held and inv._slots[34]==plain)
	assert(inv.op_slot(10,held,1).is_empty() and inv._slots[10]==stored[0])
	assert(inv.save_to_disk() and inv.load_from_disk() and inv._slots[10]==stored[0] and inv._slots[34]==plain)
	hud._held_stack=inv.op_slot(10,{},0)
	hud._close_inv()
	assert(inv.save_to_disk() and inv.load_from_disk() and inv._slots[0]==stored[0] and inv._slots[34]==plain and inv.count_of(205)==2)
	w.free()
	print('WOLF_PACK_STORE_OK')
	quit()