extends RefCounted
## Scene-local only. Tick once before AI; renew each active windup via cast.
const Audio = preload("res://scripts/play_audio.gd")
const Fx = preload("res://scripts/spell_duel_fx.gd")
const Life = preload("res://scripts/town_life.gd")
# Cue suffix, tint, speed (blocks per second), windup (seconds).
const STYLES := {
	"necromancer": ["ember", Color("cc59ff"), 9.0, .85],
	"witch": ["grove", Color("92ef46"), 8.0, .75],
	"sorcerer": ["frost", Color("39caff"), 11.0, .8],
}
const FOES := ["enemy", "boss"]
const FOLK := ["town", "citizen"]
var charges := {}
var bolts: Array[Dictionary] = []
var frame := 0

func _alive(sim, actor:Dictionary) -> bool:
	return actor.hp > 0 and is_same(sim.actors.get(actor.key), actor) and is_instance_valid(actor.node) and not actor.node.is_queued_for_deletion()

func _valid_target(sim, hostile:bool, target:Variant) -> bool:
	if target is Dictionary:
		return not target.is_empty() and target.group in (FOLK if hostile else FOES) and _alive(sim, target)
	if not hostile or sim.world._inventory.is_creative(): return false
	if target is String: return target == "player"
	return typeof(target) == TYPE_OBJECT and is_instance_valid(target) and target is Node3D and not target.is_queued_for_deletion() \
		and "aggro" in sim and target in sim.aggro.defenders(sim)

# Spirits carry orbiting motes and beams. Keep those out of the hurtbox.
func _companion_body(sim, node:Node3D) -> AABB:
	var wolf:bool = "wolf_friend" in sim and node == sim.wolf_friend.defender(sim)
	# A Spectral Beast uses the wolf rig at 120% scale; bolts can pass overhead.
	var height := .9 * node.scale.y if wolf or node.get_meta('predator','')=='wolf' else 1.7
	return AABB(node.position - Vector3(.37,0,.37), Vector3(.74,height,.74))

func _ready_to_cast(sim, a:Dictionary) -> bool:
	return _alive(sim, a) and not a.get("sleeping", false) and sim.clock >= maxf(a.attack, a.get("stagger_until", 0)) and sim.clock >= a.get("hit", 0)

func _cancel(sim, key:String) -> void:
	if not charges.has(key): return
	var c:Dictionary = charges[key]
	charges.erase(key)
	c.fx.queue_free()
	var a:Dictionary = c.actor
	if not _alive(sim, a): return
	a.erase("aim")
	a.node.remove_meta("swing_start")
	a.attack = maxf(a.attack, sim.clock + .45)
	Audio.emit(sim.field, "magic.cancel", c.fx.position, .4)

func tick(sim, dt:float) -> void:
	frame += 1
	for key in charges.keys():
		var c:Dictionary = charges[key]
		var lost_target := not _valid_target(sim, c.actor.group in FOES, c.target)
		if lost_target or c.frame < frame - 1 or not _ready_to_cast(sim, c.actor) or c.actor.get("aim") != c.aim:
			_cancel(sim, key)
	for i in range(bolts.size() - 1, -1, -1):
		var b := bolts[i]
		if not _alive(sim, b.actor) or _travel(sim, b, dt):
			b.fx.queue_free()
			bolts.remove_at(i)

func cast(sim, a:Dictionary, target:Variant, dt:float) -> bool:
	if not STYLES.has(a.kind) or (a.group not in FOES and a.group not in FOLK): return false
	var hostile:bool = a.group in FOES
	var valid := _valid_target(sim, hostile, target)
	var c:Dictionary = charges.get(a.key, {})
	if not valid or not _ready_to_cast(sim, a) or (not c.is_empty() and not is_same(c.target, target)):
		_cancel(sim, a.key)
		return false
	var origin:Vector3 = a.node.position + Vector3.UP * 1.16
	var point:Vector3 = sim.world.player.global_position + Vector3.UP * .18
	if target is Dictionary: point = sim.body_bounds(target).get_center()
	elif target is Node3D:
		point = c.point if c.has("point") else _companion_body(sim, target).get_center()
	var delta := point - origin
	if delta.length_squared() > 144 or delta.length_squared() < .36 or not sim.unobstructed(origin, point):
		_cancel(sim, a.key)
		return false
	var style:Array = STYLES[a.kind]
	# The fan rotates around UP, so only horizontal range separates its lanes.
	var lanes_clear := Vector2(delta.x, delta.z).length() >= 4
	if c.is_empty():
		var enraged:bool = a.group == "boss" and a.hp * 2 <= a.max_hp
		var spread:bool = a.group == "enemy" and a.kind == "witch" and lanes_clear
		var fan := enraged or spread
		var aim:String = target.key if target is Dictionary else "player"
		c = {"actor":a, "target":target, "aim":aim, "time":0.0, "fan":fan, "duration":1.2 if enraged else style[3],
			"fx":Fx.charge(sim, style[1], a.kind, fan)}
		if target is Node3D:
			c.aim = "@ally:" + str(target.get_instance_id())
			c.point = point
		charges[a.key] = c
		a.aim = c.aim
		a.node.set_meta("windup", c.duration)
		a.node.set_meta("swing_start", sim.clock)
		Audio.emit(sim.field, "magic.cast_start", origin, .35)
	elif c.frame == frame:
		return true
	else:
		c.time += dt
	c.frame = frame
	a.node.rotation.y = atan2(delta.x, delta.z)
	var direction := delta.normalized()
	Fx.focus(c.fx, origin, direction, minf(1, c.time / c.duration))
	if c.time < c.duration: return true
	var muzzle:Vector3 = c.fx.position
	# Preserve the full warning (including the longer fan). Faster
	# hostile casts come from flight and recovery, never skipped frames.
	var steps := clampi(int(a.get("rank",1))-1,0,4) if hostile else 0
	var speed := float(style[2]) + .4 * steps
	var recovery := 2.3 - .13 * steps
	if a.group == "boss": recovery -= .55 if c.fan else .25
	# Reuse the windup, not a timer: the second shot can still be
	# interrupted, lose sight or miss a player who dodges again.
	if a.group == "enemy" and a.kind == "sorcerer" and not c.get("repeat", false):
		c.repeat = true
		if target is Node3D: c.point = _companion_body(sim, target).get_center()
		c.time = 0.0
		a.node.set_meta("swing_start", sim.clock)
		Fx.focus(c.fx, origin, direction, 0)
		Audio.emit(sim.field, "magic.cast_start", origin, .35)
	else:
		charges.erase(a.key)
		c.fx.queue_free()
		a.erase("aim")
		a.attack = sim.clock + recovery
	Audio.emit(sim.field, "magic." + style[0], origin, .25)
	var wide:bool = c.fan and (a.group == "boss" or lanes_clear)
	for angle in ([-.25, 0.0, .25] if wide else [0.0]):
		var heading := direction.rotated(Vector3.UP, angle)
		var fx := Fx.bolt(sim, style[1], muzzle, heading)
		bolts.append({"actor":a, "fx":fx, "velocity":heading * speed, "left":15.0})
	return true

func _travel(sim, b:Dictionary, dt:float) -> bool:
	var start:Vector3 = b.fx.position
	var distance := minf(b.left, b.velocity.length() * dt)
	var end:Vector3 = start + b.velocity.normalized() * distance
	var a:Dictionary = b.actor
	var hostile:bool = a.group in FOES
	var victim:Variant = null
	if hostile and not sim.world._inventory.is_creative():
		var body := AABB(sim.world.player.global_position - Vector3(.37,.84,.37), Vector3(.74,1.68,.74))
		var player_hit:Variant = body.intersects_segment(start, end)
		if player_hit != null:
			end = player_hit
			victim = "player"
		# Clip the same segment at each contact: a closer body always wins,
		# even if the intended target dodged or vanished after release.
		if "aggro" in sim:
			for node in sim.aggro.defenders(sim):
				if not is_instance_valid(node) or node.is_queued_for_deletion(): continue
				var hit:Variant = _companion_body(sim, node).intersects_segment(start, end)
				if hit != null:
					end = hit
					victim = node
	for other in sim.actors.values():
		if other.group not in (FOLK if hostile else FOES) or not _alive(sim, other): continue
		var closest := Geometry3D.get_closest_point_to_segment(other.node.position, start, end)
		if closest.distance_squared_to(other.node.position) > 16: continue
		var contact:Variant = sim.body_bounds(other).intersects_segment(start, end)
		if contact != null:
			end = contact
			victim = other
	if not sim.unobstructed(start, end):
		Audio.emit(sim.field, "magic.fizzle", start)
		return true
	if victim != null:
		var power := int(a.get("power", 1 + int(a.get("tier", 1)))) + 1
		if not hostile: Life.guard_hit(sim, victim, power)
		elif victim is Dictionary: sim.hit(victim, power)
		elif victim is Node3D: sim.aggro.harm(sim, victim, power)
		else: sim.damage(power, a.kind.capitalize(), end - b.velocity, true)
		Fx.burst(sim, end, STYLES[a.kind][1])
		return true
	b.fx.position = end
	b.left -= distance
	return b.left <= 0