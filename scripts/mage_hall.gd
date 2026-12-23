extends RefCounted

# The home keep's drill court is invariant across tower crown variants. Leave
# the squire's lane (z=16), tower approach (x=27) and east passage (z=21) open.
const HOME := '(0, 0)/'
const LOT := Vector3(30,0,18.5)
const Life = preload('res://scripts/town_life.gd')
const ROUTES := [
	[[26,14],[31,14],[26,14],[25,12],[25,16],[19,16],[25,16]],
	[[11,6],[11,14],[19,14],[19,7],[19,14],[11,14]],
]
const Hall = preload('res://scripts/mage_hall_art.gd')
var lesson = preload('res://scripts/mage_hall_class.gd').new()
var room: Node3D
var next_check := 0.0

func center(live) -> Vector3:
	if not is_instance_valid(room) or room.is_queued_for_deletion() or room.get_parent()!=live.homes.get(HOME): return Vector3.ZERO
	return room.global_position

const SHOP := [AABB(Vector3(28,0,17),Vector3(5,8,4)),
	AABB(Vector3(33,0,20),Vector3(2,3,2)), AABB(Vector3(28,2,15),Vector3(1,2,2))]
const UPPER := [AABB(Vector3(26,2,13),Vector3(8,17,9))]

func _clear(live,base:Vector3,lots:=SHOP) -> bool:
	# No writes to the region. Check the rack's new bay as well as the room.
	var site := Vector3i(base.floor())
	for lot in lots:
		var volume:AABB = lot
		volume.position += Vector3(site)
		# Furniture can still be unmounted while the town is streaming in.
		for data in live.decor.records.values():
			if absf(data[1]-base.x-LOT.x)>16 or absf(data[3]-base.z-LOT.z)>16: continue
			if volume.intersects(live.decor.box_for(data).grow(-.009)): return false
		for x in range(volume.position.x,volume.end.x):
			for z in range(volume.position.z,volume.end.z):
				if lot.position.y==0 and live.world.get_block_world(x,site.y-1,z)!=Blocks.Id.COBBLESTONE: return false
				for y in range(volume.position.y,volume.end.y):
					if live.world.get_block_world(x,y,z)!=Blocks.Id.AIR: return false
	return true

func tick(live,p:Vector3) -> void:
	var home = live.homes.get(HOME)
	if home and home.modern:
		_sync(live,home)
	elif next_check>0:
		_retire(live)
		room = null
		next_check = 0
	var at := center(live)
	if at==Vector3.ZERO or p.distance_squared_to(at)>324:
		lesson.stop(live,9)
		return
	lesson.animate(live,p-at)

func _retire(live) -> void:
	for i in ROUTES.size():
		var key := HOME+'guild/watch'+str(i)
		if live.actors.has(key): live.remove_actor(key)

func _patrol(live,base:Vector3) -> void:
	# Citizen sorcerers already cast via LivingWorld's SpellDuel before their
	# regular circuit. Don't set watch: that gives them a second melee attack.
	for i in ROUTES.size():
		var id := 'guild/watch'+str(i)
		if live.actors.has(HOME+id): continue
		var route := Life.points(ROUTES[i])
		if not live.clear_body(base+route[0],.34): continue
		Life.recruit(live,HOME,base,id,'sorcerer','Guild mage',route)
		var mage:Dictionary = live.actors.get(HOME+id,{})
		if mage.is_empty(): continue
		mage.hp = 28
		mage.max_hp = 28
		mage.power = 6
		mage.index = 1

func _sync(live,home) -> void:
	if live.clock<next_check and (not is_instance_valid(room) or room.get_parent()==home): return
	next_check = live.clock+.7
	room = home.get_node_or_null('MagesGuild')
	if not _clear(live,home.position):
		if room:
			_retire(live)
			room.restore_yard()
			room.queue_free()
			room = null
		return
	# A player-built extension outside the original lot keeps the old guild,
	# including its roof. Never grade, move or delete player builds.
	var expanded := _clear(live,home.position,UPPER)
	if room and room.expanded!=expanded:
		lesson.stop(live,9)
		room.restore_yard()
		home.remove_child(room)
		room.queue_free()
		room = null
	if not room:
		room = Hall.new()
		room.expanded = expanded
		room.name = 'MagesGuild'
		home.add_child(room)
		room.position = LOT
		room.furnish(home)
		lesson.setup(room,live.gen._seed)
	_patrol(live,home.position)

func near_master(live) -> bool:
	var at := center(live)
	if at==Vector3.ZERO or live.alarms.get(HOME,0)>live.clock: return false
	var feet:Vector3 = live.world.player.global_position-Vector3.UP*.84
	var q := feet-at
	if absf(q.y)>.65 or absf(q.x)>2.18 or q.z>1.7: return false
	var target:Vector3 = lesson.master.global_position
	return feet.distance_squared_to(target)<5.76 and live.unobstructed(feet+Vector3.UP*1.5,target+Vector3.UP*1.4)

func hint(live,p:Vector3,use:bool) -> String:
	if not near_master(live): return ''
	var player = live.world.player
	if p.distance_squared_to(lesson.master.global_position)>5.76: return ''
	var key := 'Interact' if player.get('touch_mode') else OS.get_keycode_string(Bindings.key('interact'))
	if use and _clear(live,room.get_parent().position):
		lesson.stop(live,18)
		live.guild_shop.open(live)
	return key+'   Talk to Archmage · Mages Guild'