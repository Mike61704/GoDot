extends RefCounted
## Guild checks cost and recovery. Only a committed cast returns true.
const Audio = preload('res://scripts/play_audio.gd')
const FX = preload('res://scripts/school_magic_fx.gd')
const FAN_RANGE := 6.0
const FAN_ANGLE := deg_to_rad(42.0)
const NOVA_RADIUS := 5.0
const WARD_RADIUS := 3.5
var active := {}
var center := Vector3.ZERO
var pulse_at := 0.0
var remaining := 0
var potency := 0

func cast(live, key:String, rank:int) -> bool:
	if rank < 1 or rank > 3 or live.health <= 0 or live.guarding or live.world.player_held_by_stream:
		return false
	var eye := live.world.player.get_node_or_null('Camera3D') as Camera3D
	if not eye: return false
	match key:
		'heal':
			if live.health >= live.max_health:
				live.say('Already at full health')
				return false
			var gain := mini(2+rank*4,live.max_health-live.health)
			live.health += gain
			live.mana_dirty = true
			live.say('Healing Light   +%d HP' % gain)
			Audio.emit(live.field,'magic.grove')
		'ward':
			center = live.world.player.global_position - Vector3.UP*.84
			pulse_at = live.clock+2.0
			remaining = 4
			potency = rank
			Audio.emit(live.field,'magic.grove',center)
			live.say('Sanctuary   •   +%d HP every 2s' % rank)
		'fire','frost':
			_elements(live,eye,key=='fire',rank)
		_: return false
	var reach:float = {'heal':0.0,'ward':WARD_RADIUS,'fire':FAN_RANGE,'frost':NOVA_RADIUS}[key]
	if is_instance_valid(active.get(key)): active[key].queue_free()
	var fx := FX.new(key,rank,live.clock,reach,FAN_ANGLE)
	active[key] = fx
	if key=='heal':
		eye.add_child(fx)
		# The player camera can survive replacement of the living simulation.
		live.tree_exiting.connect(fx.queue_free,CONNECT_ONE_SHOT)
	else:
		live.add_child(fx)
		fx.global_position = live.world.player.global_position-Vector3.UP*.84
		if key=='fire':
			fx.global_position += Vector3.UP*1.07
			fx.global_basis = eye.global_basis
	return true

func _elements(live, eye:Camera3D, fire:bool, rank:int) -> void:
	var feet:Vector3 = live.world.player.global_position-Vector3.UP*.84
	var radius := FAN_RANGE if fire else NOVA_RADIUS
	var damage := (5+5*rank) if fire else (2+4*rank)
	var start := eye.global_position if fire else feet+Vector3.UP*.84
	var staff = live.world._magic
	Audio.emit(live.field,'magic.ember' if fire else 'magic.frost')
	for a in live.actors.values():
		if a.group not in ['enemy','boss'] or a.hp <= 0: continue
		if not is_instance_valid(a.node) or not a.node.is_visible_in_tree() or a.node.is_queued_for_deletion(): continue
		var delta:Vector3 = a.node.position-feet
		if delta.length_squared() > radius*radius: continue
		var target:Vector3 = live.body_bounds(a).get_center()
		if fire and -eye.global_basis.z.dot(start.direction_to(target)) < cos(FAN_ANGLE): continue
		if staff._cover(live,start,target) != null: continue
		live.hit(a,damage,true,false)
		if not fire and a.hp > 0: staff._chill(live,a)

func tick(live, p:Vector3) -> void:
	if active.is_empty() and remaining==0: return
	if live.health <= 0:
		clear()
		return
	for key in active.keys():
		var fx:FX = active[key]
		if not is_instance_valid(fx):
			active.erase(key)
		elif not fx.update_cast(live.clock):
			fx.queue_free()
			active.erase(key)
	while remaining > 0 and live.clock+.000001 >= pulse_at:
		remaining -= 1
		pulse_at += 2.0
		_pulse(live,p)

func _inside(live, feet:Vector3) -> bool:
	return center.distance_to(feet) <= WARD_RADIUS and live.world._magic._cover(
		live,center+Vector3.UP*.6,feet+Vector3.UP*.6) == null

func _pulse(live, p:Vector3) -> void:
	if live.health < live.max_health and _inside(live,p):
		live.health = mini(live.max_health, live.health+potency)
		live.mana_dirty = true
	# The bonded wolf's authoritative HP lives in the save, not its animation rig.
	var friend = live.wolf_friend
	var node:Node3D = friend.wolf.get('node')
	if not is_instance_valid(node) or not node.is_visible_in_tree() or node.is_queued_for_deletion(): return
	var profile:Dictionary = friend.profile(live)
	if profile.is_empty() or profile.hp <= 0 or profile.hp >= profile.max_hp: return
	if _inside(live,node.position):
		live.state[friend.SAVE].hp = mini(profile.max_hp,profile.hp+potency)
		live.mana_dirty = true

func clear() -> void:
	remaining = 0
	for fx in active.values():
		if is_instance_valid(fx): fx.queue_free()
	active.clear()
