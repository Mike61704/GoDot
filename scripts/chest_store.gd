extends RefCounted
const CAPACITY:=24
const CARRY:=PlayerInventory.GRID_SIZE+PlayerInventory.HOTBAR_SIZE
const MAXIMUM:=PlayerInventory.MAX_STACK
const WOLF:='@wolf'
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
		if not is_integer(entry.get('slot',i)) or not is_integer(entry.get('id')) or not is_integer(entry.get('count')): continue
		var index:=int(entry.get('slot',i))
		if index<0 or index>=CAPACITY or not out[index].is_empty(): continue
		if entry.id<=0 or entry.count<=0 or entry.count>MAXIMUM: continue
		# Only the location belongs to the container. Keep instance data on the item.
		var stack:Dictionary=entry.duplicate(true)
		stack.erase('slot')
		stack.id=int(entry.id)
		stack.count=int(entry.count)
		out[index]=stack
	return out

static func is_integer(n)->bool:
	return (n is int or n is float) and is_finite(n) and n==floorf(n)

static func valid(inv:PlayerInventory,key:String,chest:Array)->bool:
	var saved=inv.storage.get(key,[])
	return saved is Array and CAPACITY-chest.count({})==saved.size()

static func store(inv:PlayerInventory,key:String,chest:Array)->void:
	var packed_stacks:=[]
	for i in CAPACITY:
		if not chest[i].is_empty(): packed_stacks.append(chest[i].merged({'slot':i}))
	if packed_stacks.is_empty(): inv.storage.erase(key)
	else: inv.storage[key]=packed_stacks
	inv.mark_dirty()

static func _matches(stack:Dictionary,into:Dictionary)->bool:
	return PlayerInventory.can_merge(stack,into)

static func _merge(stack:Dictionary,into:Dictionary)->void:
	var moved:=mini(_room(into),int(stack.count))
	into.count+=moved
	stack.count-=moved
	if stack.count==0: stack.clear()

static func _stack_limit(stack:Dictionary)->int:
	# Ordinary pickups already stack to MAX_STACK in the bag. A trip through
	# storage must not split a valid stack according to older item definitions.
	return MAXIMUM if stack.size()==2 else mini(MAXIMUM,Items.stack_size(stack.id))

static func _room(stack:Dictionary)->int:
	return maxi(0,_stack_limit(stack)-int(stack.count))

# Work on snapshots only. Manual quick moves refuse a remainder; spoils can leave it.
static func insert(target:Array,limit:int,moving:Dictionary)->void:
	for i in limit:
		if _matches(moving,target[i]):
			_merge(moving,target[i])
			if moving.is_empty(): return
	for i in limit:
		if target[i].is_empty():
			var n:=mini(int(moving.count),_stack_limit(moving))
			if moving.size()>2 and moving.count>n: return
			target[i]=moving.merged({'count':n},true)
			moving.count-=n
			if moving.count==0:
				moving.clear()
				return

static func _accessible(live,key:String,expected_id:=0)->bool:
	var inv:PlayerInventory=live.world._inventory
	if inv.is_creative(): return false
	if key==WOLF:
		if not live.wolf_pack.can_access(live): return false
	else:
		var data:Array=live.decor.records.get(key,[])
		if data.is_empty() or int(data[0]) not in IDS: return false
		if expected_id and int(data[0])!=expected_id: return false
		# Recheck the same four-block reach and line of sight as opening the chest.
		if live.decor is Node and live.decor.target(live.world.player.get_node_or_null('Camera3D'))!=key: return false
	return true

static func sort_by_type(live,key:String,expected_id:int,container:bool)->bool:
	if not _accessible(live,key,expected_id): return false
	var inv:PlayerInventory=live.world._inventory
	var chest:=slots(live,key)
	if not valid(inv,key,chest): return false
	const Sort = preload("res://scripts/inventory_sort.gd")
	if container:
		if not Sort.arrange(chest,0,CAPACITY): return false
		if chest==slots(live,key): return true
		store(inv,key,chest)
	elif not Sort.bag(inv,false): return false
	live.save()
	return true

static func transfer(live,key:String,from_chest:bool,index:int,to_chest:bool,dest:int,expected:Dictionary={})->bool:
	if not _accessible(live,key): return false
	var inv:PlayerInventory=live.world._inventory
	var bag:=inv.snapshot_slots()
	var chest:=slots(live,key)
	if not valid(inv,key,chest): return false
	var source:Array=chest if from_chest else bag
	var target:Array=chest if to_chest else bag
	var limit:=CAPACITY if to_chest else CARRY
	if index<0 or index>=(CAPACITY if from_chest else CARRY) or source[index].is_empty(): return false
	if dest < -1 or dest>=limit or (from_chest==to_chest and dest in [-1,index]): return false
	var moving:Dictionary=source[index]
	if not expected.is_empty() and moving!=expected: return false
	if dest==-1:
		insert(target,limit,moving)
		if not moving.is_empty(): return false
	elif moving.count>_stack_limit(moving):
		return false
	elif _matches(moving,target[dest]):
		if _room(target[dest])==0: return false
		_merge(moving,target[dest])
	else:
		if not target[dest].is_empty() and target[dest].count>_stack_limit(target[dest]): return false
		source[index]=target[dest]
		target[dest]=moving
	store(inv,key,chest)
	inv.restore_slots(bag)
	live.save()
	if live.field: preload('res://scripts/play_audio.gd').emit(live.field,'trade.pickup')
	return true
