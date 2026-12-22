extends RefCounted
const CAPACITY:=24
const CARRY:=PlayerInventory.GRID_SIZE+PlayerInventory.HOTBAR_SIZE
const MAXIMUM:=PlayerInventory.MAX_STACK
const HOME_IDS := [507,615,945]
const IDS := HOME_IDS + [521,522,639]

# Retain the compact 5.2 save format, with an optional slot for sparse layouts.
static func slots(live,key:String)->Array:
	var out:=[]
	for i in CAPACITY: out.append({})
	var stored=live.world._inventory.storage.get(key,[])
	if not stored is Array: return out
	for i in stored.size():
		var entry=stored[i]
		if not entry is Dictionary: continue
		var index:=int(entry.get('slot',i))
		if index<0 or index>=CAPACITY or not out[index].is_empty(): continue
		out[index]={'id':int(entry.get('id',0)),'count':int(entry.get('count',0))}
	return out

static func _merge(stack:Dictionary,into:Dictionary)->void:
	var moved:=mini(MAXIMUM-int(into.count),int(stack.count))
	into.count+=moved
	stack.count-=moved
	if stack.count==0: stack.clear()

static func transfer(live,key:String,from_chest:bool,index:int,to_chest:bool,dest:int)->bool:
	var inv:PlayerInventory=live.world._inventory
	var data:Array=live.decor.records.get(key,[])
	if inv.is_creative() or data.is_empty() or int(data[0]) not in IDS: return false
	# Recheck the same four-block reach and line of sight as opening the chest.
	if live.decor is Node and live.decor.target(live.world.player.get_node_or_null('Camera3D'))!=key: return false
	var bag:=inv.snapshot_slots()
	var chest:=slots(live,key)
	var used:=0
	for stack in chest:
		if stack.is_empty(): continue
		if stack.id<=0 or stack.count<=0 or stack.count>MAXIMUM: return false
		used+=1
	var saved=inv.storage.get(key,[])
	if not saved is Array or used!=saved.size(): return false
	var source:Array=chest if from_chest else bag
	var target:Array=chest if to_chest else bag
	var limit:=CAPACITY if to_chest else CARRY
	if index<0 or index>=(CAPACITY if from_chest else CARRY) or source[index].is_empty(): return false
	if dest < -1 or dest>=limit or (from_chest==to_chest and dest in [-1,index]): return false
	var moving:Dictionary=source[index]
	if dest==-1:
		# Commit only when the whole stack fits. Never leave a cursor stack behind.
		for i in limit:
			if target[i].get('id')==moving.id:
				_merge(moving,target[i])
				if moving.is_empty(): break
		if not moving.is_empty():
			for i in limit:
				if target[i].is_empty():
					target[i]=moving
					source[index]={}
					break
		if not source[index].is_empty(): return false
	elif target[dest].get('id')==moving.id:
		if target[dest].count>=MAXIMUM: return false
		_merge(moving,target[dest])
	else:
		source[index]=target[dest]
		target[dest]=moving
	var packed_stacks:=[]
	for i in CAPACITY:
		if not chest[i].is_empty(): packed_stacks.append(chest[i].merged({'slot':i}))
	if packed_stacks.is_empty(): inv.storage.erase(key)
	else: inv.storage[key]=packed_stacks
	inv.restore_slots(bag)
	live.save()
	if live.field: preload('res://scripts/play_audio.gd').emit(live.field,'trade.pickup')
	return true