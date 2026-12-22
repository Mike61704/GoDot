extends RefCounted

# Home keep only. Between the leat and the NE tower: leave z=5 (tower
# entrance), z=10..12 (wagons) and the cross street entirely passable.
const HOME := '(0, 0)/'
const OFFSET := Vector3(25.5,0,8)
const GOODS := ['Tame horse','Saddle','Lasso','Horse feed']
const COST := [40,12,6,2]
const ITEMS := [0,640,641,642]
const Audio = preload('res://scripts/play_audio.gd')
const Art = preload('res://scripts/castle_stable_art.gd')
var stall: Node3D
var next_check := 0.0
var next_sale := 0.0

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

func hint(live,p:Vector3,use:bool) -> String:
	if not is_instance_valid(stall) or stall.get_parent()!=live.homes.get(HOME): return ''
	var q := p-stall.global_position
	if absf(q.y)>.65 or absf(q.x)>2 or q.z<1.46 or q.z>3.25: return ''
	var cam: Camera3D = live.world.player.get_node_or_null('Camera3D')
	if not cam or cam.global_basis.z.z<.35: return ''
	# Intersect the viewing direction with the row of signs. Don't require
	# precise vertical aim on a phone; looking across the counter is enough.
	var eye := cam.global_position-stall.global_position
	var aim := eye-cam.global_basis.z*((eye.z-1.41)/cam.global_basis.z.z)
	if absf(aim.x)>1.96 or aim.y<0 or aim.y>2.45: return ''
	var i := clampi(floori(aim.x/.96+2),0,3)
	var target := stall.global_position+Vector3((i-1.5)*.96,1,1.41)
	if cam.global_position.distance_to(target)>2.55 or not live.unobstructed(cam.global_position,target): return ''
	var key := 'Interact' if live.world.player.get('touch_mode') else OS.get_keycode_string(Bindings.key('interact'))
	if use and live.clock>=next_sale and _vacant(live,stall.global_position):
		next_sale = live.clock+.45
		var error := _buy(live,i)
		if error=='':
			live.say('Horse ready on your right · Equip a saddle' if i==0 else 'Bought '+GOODS[i])
			Audio.emit(live,'trade.buy')
		else:
			live.say(error)
			Audio.emit(live,'ui.error')
	return '%s   Buy %s · %d gold' % [key,GOODS[i],COST[i]]

func _buy(live,i:int) -> String:
	var inv: PlayerInventory = live.world._inventory
	if inv.gold<COST[i]: return 'Not enough gold'
	if i==0:
		var feet := stall.global_position+Vector3(1,0,3.5)
		if not live.horse_ride.buy(live,feet): return 'Clear the stable yard first'
	else:
		if i!=3 and inv.count_of(ITEMS[i])>0: return 'Already carrying a '+GOODS[i].to_lower()
		if not inv.fits(ITEMS[i],1) or inv.add(ITEMS[i],1)!=1: return 'Pack full'
	inv.gold -= COST[i]
	inv.mark_dirty()
	live.save()
	return ''