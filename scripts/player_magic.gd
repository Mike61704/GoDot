extends RefCounted
## The swing contact commits once. A miss still costs mana. Only recovery
## survives a reload; projectiles and ailments belong to this encounter.
const Audio = preload("res://scripts/play_audio.gd")
const Fx = preload("res://scripts/spell_duel_fx.gd")
const Skills = preload('res://scripts/skill_paths.gd')
const FIRE := Color("ff6322")
const ICE := Color("42cfff")
const STAR := Color("be82ff")
const LEAF := Color("63ed8a")
const SPELLS := {
	574: {"title":"Ember Bolt", "cost":25, "delay":1.1, "cue":"magic.ember", "color":FIRE, "power":10},
	575: {"title":"Frost Spike", "cost":25, "delay":1.3, "cue":"magic.frost", "color":ICE, "power":10},
	576: {"title":"Mend", "cost":25, "delay":.8, "cue":"magic.grove", "color":LEAF, "power":6},
	584: {"title":"Star Dart", "cost":10, "delay":.65, "cue":"magic.cast_start", "color":STAR, "power":5},
	580: {"title":"Sunfire", "cost":15, "delay":1.0, "cue":"magic.ember", "color":FIRE, "power":7},
	581: {"title":"Rime Lance", "cost":20, "delay":1.3, "cue":"magic.frost", "color":ICE, "power":8},
}
var chills := {}
var prompt := ""
var bolts:Array[Dictionary] = []
var burns := {}

func handles(id:int) -> bool:
	return SPELLS.has(id)

func _remaining(live, key:String) -> float:
	var value:Variant = live.state.get(key, 0)
	return clampf(value, 0, 8) if typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(value) else 0.0

func _cooldown(live, id:int) -> float:
	var shared := _remaining(live, "cast_recovery")
	return maxf(shared, _remaining(live, "mend_recovery")) if id == 576 else shared

func cast(live, id:int) -> bool:
	var inv:PlayerInventory = live.world._inventory
	if not handles(id) or inv.active_item() != id or live.guarding or live.health <= 0: return false
	var cam := live.world.player.get_node_or_null("Camera3D") as Camera3D
	if not cam or live.world.player_held_by_stream or _cooldown(live, id) > 0: return false
	if id == 576 and live.health >= live.max_health:
		live.say("Already at full health")
		return false
	var spell:Dictionary = SPELLS[id]
	var cost := Skills.mana_cost(live,spell.cost)
	if not inv.is_creative() and not live.spend_mana(cost):
		Audio.emit(live.field, "magic.fizzle", Vector3.INF, .6)
		live.say("Need %d mana" % cost)
		return false
	live.state.cast_recovery = spell.delay
	Audio.emit(live.field, spell.cue)
	var power := int(spell.power) + mini(10, int(live.stats.Intelligence)) + Skills.damage_bonus(live,id)
	if id == 576:
		live.state.mend_recovery = 8.0
		var healed := mini(power, live.max_health - live.health)
		live.health += healed
		live.say("Mend   +%d HP" % healed)
		_mend(cam)
		return true
	var dir := -cam.global_basis.z.normalized()
	var fx := Node3D.new()
	live.add_child(fx)
	fx.global_transform = cam.global_transform
	Fx._shard(fx, spell.color.lightened(.8), Vector3.ONE * .11, Vector3.ZERO).rotation.z = PI/4
	fx.visible = false
	_shape(fx, spell.color)
	bolts.append({"id":id, "dir":dir, "fx":fx, "left":24.0, "power":power, "spell":spell,
		"creative":inv.is_creative()})
	return true

func tick(live, dt:float) -> void:
	for key in ["cast_recovery", "mend_recovery"]:
		if not live.state.has(key): continue
		live.state[key] = maxf(0, _remaining(live, key) - maxf(dt,0))
		if live.state[key] == 0:
			live.state.erase(key)
			live.mana_dirty = true
	var id:int = live.world._inventory.active_item()
	prompt = ""
	if handles(id):
		var spell:Dictionary = SPELLS[id]
		prompt = "%s   %d mana" % [spell.title, Skills.mana_cost(live,spell.cost)]
		var wait := _cooldown(live, id)
		if wait > 0: prompt += "   %.1fs" % wait
	if dt <= 0: return
	for key in chills.keys():
		var chill:Dictionary = chills[key]
		var a:Dictionary = chill.actor
		if not is_same(live.actors.get(key), a) or a.hp <= 0 or a.frost_until <= live.clock:
			chill.fx.queue_free()
			chills.erase(key)
		else:
			chill.fx.position = a.node.position
			chill.fx.rotate_y(dt)
	var creative:bool = live.world._inventory.is_creative()
	for key in burns.keys():
		var burn:Dictionary = burns[key]
		var a:Dictionary = burn.actor
		if burn.creative != creative or not is_same(live.actors.get(key), a) or a.hp <= 0:
			burns.erase(key)
			continue
		burn.next -= dt
		while burn.next <= 0 and burn.ticks > 0 and a.hp > 0:
			burn.next += .75
			burn.ticks -= 1
			Fx.burst(live, a.node.position + Vector3.UP, FIRE)
			live.hit(a, 2, true, false)
		if burn.ticks == 0 or a.hp <= 0: burns.erase(key)
	for i in range(bolts.size()-1, -1, -1):
		if bolts[i].creative != creative or _travel(live, bolts[i], dt):
			bolts[i].fx.queue_free()
			bolts.remove_at(i)

func _cover(live, start:Vector3, end:Vector3) -> Variant:
	if start == end: return null
	var direction := start.direction_to(end)
	var stop := end
	if live.world is WorldRoot:
		var cell := WorldRoot.raycast_voxel(start, direction, start.distance_to(end))
		if not cell.is_empty(): stop = start + direction * cell.dist
	# LivingWorld's sight test only queries physics near settlements. Free-
	# standing structures also need to block bolts, even a thin door panel.
	if stop != start:
		var ray := PhysicsRayQueryParameters3D.create(start, stop)
		ray.exclude = [live.world.player.get_rid()]
		ray.hit_from_inside = true
		var result:Dictionary = live.get_world_3d().direct_space_state.intersect_ray(ray)
		if not result.is_empty(): return result.position
	if stop != end: return stop
	if not live.unobstructed(start, end): return start
	return null

func _travel(live, bolt:Dictionary, dt:float) -> bool:
	var start:Vector3 = bolt.fx.position
	var distance := minf(bolt.left, dt * 16)
	var end:Vector3 = start + bolt.dir * distance
	var victim := {}
	for a in live.actors.values():
		if a.group not in ["enemy","boss","town","citizen","animal"] or a.hp <= 0 or not a.node.visible: continue
		var near := Geometry3D.get_closest_point_to_segment(a.node.position, start, end)
		if near.distance_squared_to(a.node.position) > 36: continue
		var box:AABB = live.body_bounds(a)
		var point:Variant = start if box.has_point(start) else box.intersects_segment(start, end)
		if point != null:
			end = point
			victim = a
	var wall:Variant = _cover(live, start, end)
	if wall == null and not victim.is_empty():
		wall = _cover(live, end, live.body_bounds(victim).get_center())
	if wall != null:
		Audio.emit(live.field, "magic.fizzle", wall)
		Fx.burst(live, wall, bolt.spell.color)
		return true
	if not victim.is_empty():
		Fx.burst(live, end, bolt.spell.color)
		if victim.get("title", "") == "Child": return true
		live.hit(victim, bolt.power, true, false)
		if victim.hp > 0 and victim.group in ["enemy","boss"]:
			if bolt.id in [574,580]:
				burns[victim.key] = {"actor":victim, "next":.75, "ticks":3, "creative":bolt.creative}
			elif bolt.id in [575,581]:
				_chill(live, victim)
		return true
	bolt.fx.rotate_object_local(Vector3.BACK, dt * 3)
	bolt.fx.position = end
	bolt.left -= distance
	bolt.fx.visible = bolt.left < 23.0
	# Grow away from the camera to keep the reticle clear at launch.
	bolt.fx.scale = Vector3.ONE * lerpf(1.0, 1.6, smoothstep(1, 3, 24 - bolt.left))
	return bolt.left <= 0

func _shape(fx:Node3D, color:Color) -> void:
	# The standard bolt trail is edge-on in first person. Fan it around
	# a light core so a falling cinder and a snow crystal read differently.
	if color == STAR:
		for i in 2:
			Fx._shard(fx, STAR, Vector3(.025,.33,.04), Vector3.ZERO).rotation.z = i * PI/2
	elif color == ICE:
		for i in 6:
			var angle := TAU * i / 6
			var axis := Vector3.UP.rotated(Vector3.BACK, angle)
			var ray := Fx._shard(fx, ICE, Vector3(.033,.13,.05), axis * .135)
			ray.rotation.z = angle
			Fx._shard(ray, Color.WHITE, Vector3.ONE * .035, Vector3.UP * .07).rotation.z = PI/4
	else:
		for i in 10:
			var axis := Vector3.UP.rotated(Vector3.BACK, TAU * i / 10)
			var mote := Fx._shard(fx, FIRE if i%2 else Color("ffb231"), Vector3.ONE * (.05 + .012 * (i%3)), axis * .11)
			mote.position.z = .1 * (i%5)
			mote.rotation.z = i * .7

func _chill(live, a:Dictionary) -> void:
	a.frost_until = live.clock + 3.0
	if chills.has(a.key): chills[a.key].fx.queue_free()
	var ring := Node3D.new()
	live.add_child(ring)
	ring.position = a.node.position
	var radius := clampf(live.body_bounds(a).size.x * .46, .38, 1.2)
	for i in 10:
		var angle := TAU * i / 10
		var offset := Vector3.RIGHT.rotated(Vector3.UP, angle) * radius
		var shard := Fx._shard(ring, ICE.lightened(.15 * (i%3)), Vector3(.08,.27,.08), offset + Vector3.UP * .2)
		shard.rotation = Vector3(0, angle, -.42)
	chills[a.key] = {"actor":a, "fx":ring}

func _mend(cam:Camera3D) -> void:
	var leaves := Node3D.new()
	cam.add_child(leaves)
	var rise := leaves.create_tween().set_parallel()
	for i in 8:
		var angle := TAU * i / 8
		var pos := Vector3(.36 * cos(angle), .23 * sin(angle) - .1, -.8)
		var sprig := Fx._shard(leaves, LEAF, Vector3(.012,.048,.012), pos)
		Fx._shard(sprig, LEAF, Vector3(.037,.012,.012), Vector3.ZERO)
		rise.tween_property(sprig, "position:y", pos.y + .21, .58)
		rise.tween_property(sprig, "scale", Vector3.ONE * .01, .32).set_delay(.26)
	rise.chain().tween_callback(leaves.queue_free)
