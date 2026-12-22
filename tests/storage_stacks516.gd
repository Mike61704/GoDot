extends SceneTree
const Store = preload('res://scripts/chest_store.gd')
const Farm = preload('res://tests/homestead_test.gd').Farm
var path:='user://stacks_'+str(Time.get_ticks_usec())+'.json'
func _initialize(): run.call_deferred()

func run():
	var failures:=0
	var count:=0
	for id in [577,578,108,565,205,407]:
		var live:=Farm.new()
		var inv:PlayerInventory=live.world._inventory
		inv.ensure_ready()
		inv.add(id,5)
		var key:='a'
		assert(Store.transfer(live,key,false,0,true,-1))
		var stored:=Store.slots(live,key)
		if stored[0].count!=5:
			print('Split ',Items.item_name(id),' into ',24-stored.count({}),' slots')
			failures+=1
		inv.add(id,2)
		assert(inv.save_to_disk(path) and inv.load_from_disk(path))
		for i in Store.CAPACITY:
			if not stored[i].is_empty(): assert(Store.transfer(live,key,true,i,false,-1))
		if inv.snapshot_slots()[0].count!=7:
			print('Did not stack after withdrawal: ',Items.item_name(id))
			failures+=1
			inv.free()
			continue
		# Legacy sparse chest with five singleton rows. No auto-reordering on load.
		inv.storage[key]=[]
		for i in 5: inv.storage[key].append({id=id,count=1,slot=i*5})
		assert(inv.save_to_disk(path) and inv.load_from_disk(path))
		for i in 5: assert(Store.transfer(live,key,true,i*5,false,0))
		assert(inv.snapshot_slots()[0].count==12 and not inv.storage.has(key))
		assert(Store.transfer(live,key,false,0,true,23))
		inv.add(id,60)
		assert(Store.transfer(live,key,true,23,false,0))
		assert(inv.snapshot_slots()[0].count==64 and Store.slots(live,key)[23].count==8)
		assert(not Store.transfer(live,key,true,23,false,0))
		assert(Store.transfer(live,key,true,23,false,-1))
		assert(inv.save_to_disk(path) and inv.load_from_disk(path))
		assert(inv.count_of(id)==72 and inv.snapshot_slots()[1].count==8)
		inv.free()
		count+=1
	DirAccess.remove_absolute(path)
	if not failures: print('STORAGE_STACKS_OK cases=',count)
	quit(int(failures>0))
