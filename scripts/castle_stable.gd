extends RefCounted

# Home keep only. Between the leat and the NE tower: leave z=5 (tower
# entrance), z=10..12 (wagons) and the cross street entirely passable.
const HOME := '(0, 0)/'
const OFFSET := Vector3(25.5,0,8)
const GOODS := ['Tame horse','Saddle','Lasso','Horse feed']
const COST := [40,12,6,2]
const ITEMS := [0,640,641,642]
const Shop = preload('res://scripts/guild_shop_panel.gd')
const Art = preload('res://scripts/castle_stable_art.gd')
var stall: Node3D
var next_check := 0.0

func _vacant(live, origin: Vector3) -> bool:
	var c := Vector3i(origin.floor())
	for x in range(c.x-2,c.x+2):
		for z in range(c.z-2,c.z+2):
			if live.world.get_block_world(x,c.y-1,z)!=Blocks.Id.COBBLESTONE: return false
			for y in range(c.y,c.y+5):
				if live.world.get_block_world(x,y,z)!=Blocks.Id.AIR: return false
				if not live.decor.pieces.is_empty() and live.decor.occupied(Vector3i(x,y,z)): return false
	return true

func tick(live,p:Vector3) -> void:
	var home = live.homes.get(HOME)
	if not home or not home.modern: return
	var origin: Vector3 = home.position+OFFSET
	if live.clock>=next_check or not is_instance_valid(stall) or stall.get_parent()!=home:
		if not is_instance_valid(stall) and live.clock<next_check: return
		next_check = live.clock+.65
		stall = home.get_node_or_null('CastleStable')
		if not _vacant(live,origin):
			if stall:
				stall.queue_free()
				stall = null
			return
		if not stall:
			stall = Art.new()
			stall.name = 'CastleStable'
			home.add_child(stall)
			stall.position = OFFSET
			stall.furnish(live.gen._seed)
	if stall and origin.distance_squared_to(p)<900:
		stall.animate(live.clock)

func _target(live,p:Vector3) -> int:
	if not is_instance_valid(stall) or stall.get_parent()!=live.homes.get(HOME): return -1
	var q := p-stall.global_position
	if absf(q.y)>.65 or absf(q.x)>2 or q.z<1.46 or q.z>3.25: return -1
	var cam: Camera3D = live.world.player.get_node_or_null('Camera3D')
	if not cam or cam.global_basis.z.z<.35: return -1
	# Intersect the viewing direction with the row of signs. Don't require
	# precise vertical aim on a phone; looking across the counter is enough.
	var eye := cam.global_position-stall.global_position
	var aim := eye-cam.global_basis.z*((eye.z-1.41)/cam.global_basis.z.z)
	if absf(aim.x)>1.96 or aim.y<0 or aim.y>2.45: return -1
	var i := clampi(floori(aim.x/.96+2),0,3)
	var target := stall.global_position+Vector3((i-1.5)*.96,1,1.41)
	if cam.global_position.distance_to(target)>2.55 or not live.unobstructed(cam.global_position,target): return -1
	return i

func _counter_open(live,counter:Node3D) -> bool:
	var p: Vector3 = live.world.player.global_position-Vector3.UP*.85
	return is_instance_valid(counter) and counter == stall and not stall.is_queued_for_deletion() \
		and _target(live,p)>=0 and _vacant(live,stall.global_position)

func _key(live) -> String:
	return 'Interact' if live.world.player.get('touch_mode') else OS.get_keycode_string(Bindings.key('interact'))

func hint(live,p:Vector3,use:bool) -> String:
	var i := _target(live,p)
	if i<0: return ''
	if use:
		Shop.start(live,'Castle Stables',_counter_open.bind(live,stall),ITEMS[i])
	return '%s   Stable keeper · Browse horses & tack · %s' % [_key(live),GOODS[i]]

func livestock(live,keeper:Dictionary,use:bool) -> String:
	if use:
		var check := _keeper_open.bind(live,keeper.key,keeper.node)
		Shop.start(live,'Paddock & Livestock',check,0,keeper.key)
	return _key(live)+'   Paddock & Livestock · Horses & tack · '+keeper.get('shop_label','Hunting supplies')

func _keeper_open(live,key:String,node:Node3D) -> bool:
	var keeper: Dictionary = live.actors.get(key,{})
	if not is_instance_valid(node) or node.is_queued_for_deletion() or not node.is_visible_in_tree(): return false
	if keeper.get('node')!=node or keeper.kind!='hunter' or keeper.group!='town' or keeper.get('sleeping',false): return false
	var p: Vector3 = live.world.player.global_position-Vector3.UP*.85
	return p.distance_to(node.position)<3.3 and live.ShopShift.available(live,keeper) \
		and live.unobstructed(p+Vector3.UP*.55,node.position+Vector3.UP*1.35)

func _buy(live,i:int,keeper_key:='') -> String:
	if i<0 or i>=ITEMS.size() or live.health<=0: return 'Unavailable'
	if keeper_key.is_empty():
		if not _counter_open(live,stall): return 'Move closer to the stable'
	else:
		var keeper: Dictionary = live.actors.get(keeper_key,{})
		if not _keeper_open(live,keeper_key,keeper.get('node')): return 'Paddock unavailable'
	var inv: PlayerInventory = live.world._inventory
	if inv.gold<COST[i]: return 'Not enough gold'
	if i==0:
		var feet: Vector3
		if keeper_key.is_empty():
			feet = stall.global_position+Vector3(1,0,3.5)
		else:
			# In the pen outside the hunter's door, between sheep and trough.
			feet = live.actors[keeper_key].square+live.Street.center(5)+Vector3(-.65,0,-5.9)
		if feet.distance_to(live.world.player.global_position-Vector3.UP*.85)<.8: return 'Stand clear of the stable yard'
		if not live.horse_ride.buy(live,feet): return 'Clear the stable yard first'
	else:
		if i!=3 and inv.count_of(ITEMS[i])>0: return 'Already carrying a '+GOODS[i].to_lower()
		if not inv.fits(ITEMS[i],1) or inv.add(ITEMS[i],1)!=1: return 'Pack full'
	inv.gold -= COST[i]
	inv.mark_dirty()
	live.save()
	return ''
