extends RefCounted

const Audio = preload("res://scripts/play_audio.gd")
const Tell = preload("res://scripts/enemy_tactics_fx.gd")

# Local coordinates are locked at commitment. Neither circling nor hitting
# the monster can drag the warning after the player.
static func tick(sim, a:Dictionary, p:Vector3, active:bool, enraged:bool) -> bool:
	if a.has("tell"):
		if not active:
			cancel(a)
			return false
		var tell = a.tell
		var elapsed:float = sim.clock - a.special_start
		if elapsed >= tell.delay and not tell.released:
			tell.released = true
			a.attack = sim.clock + a.recovery * (.78 if enraged else 1.0)
			a.special_ready = sim.clock + (4.2 if enraged else 6.5)
			Audio.emit(sim.field, tell.impact(), tell.global_position, .4)
			var local:Vector3 = tell.to_local(p)
			if tell.contains(local) and clear(sim, a.node.position, p):
				sim.damage(a.power + 2 + int(enraged), a.title, a.node.position, tell.style in ["breath","reprisal"])
		if elapsed >= tell.delay + .62:
			cancel(a)
		return true
	if not active or a.special.is_empty() or a.has("aim") or sim.clock < maxf(a.attack, a.get("special_ready",0)):
		return false
	# A Warden responds to an interrupted cast, never replaces the opening
	# projectile or a cast in flight. Backing out forces a normal spell instead.
	if a.special[0] == "reprisal" and sim.clock >= a.get("braced_until",0): return false
	var from:Vector3 = a.node.position
	var dir := p - from
	dir.y = 0
	if dir.length() > a.special[1] or absf(p.y-from.y) > .65 or not clear(sim, from, p): return false
	a.node.rotation.y = atan2(dir.x,dir.z)
	a.special_start = sim.clock
	a.tell = Tell.new()
	if a.node.has_meta("swing_start"): a.node.remove_meta("swing_start")
	a.tell.style = a.special[0]
	a.tell.delay = a.special[2]
	a.node.add_child(a.tell)
	a.tell.global_transform = Transform3D(Basis(Vector3.UP,a.node.rotation.y), from)
	Audio.emit(sim.field,"combat.warning",from + Vector3.UP,.45)
	return true

static func clear(sim, from:Vector3, to:Vector3) -> bool:
	return sim.unobstructed(from + Vector3.UP,to + Vector3.UP) and sim.unobstructed(from + Vector3.UP*.25,to + Vector3.UP*.25)

static func cancel(a:Dictionary) -> void:
	if not a.has("tell"): return
	a.tell.finish()
	a.erase("tell")

# React to landed blows, not input. No free damage, invulnerability or
# animation cancel. Ordinary counters and caster interruption still apply.
static func pressure(sim, a:Dictionary, weapon:int) -> void:
	if weapon in [0,205,571,574,575,576,584] or a.heavy: return
	var repeated:bool = sim.clock - a.get("last_melee",-INF) < .68
	a.last_melee = sim.clock
	if repeated and sim.clock >= a.get("evade_ready",0):
		a.retreat = sim.clock + .84
		a.evade_ready = sim.clock + 4.5
		a.flank *= -1

static func maneuver(sim, a:Dictionary, p:Vector3, dt:float) -> bool:
	# Follow a committed tunnel detour before circling again at a corner.
	if a.kind=='silex_mite' and not a.get('waypoints',[]).is_empty(): return false
	var retreat:bool = sim.clock < a.get("retreat",0)
	var flank:bool = a.kind in ["bandit","goblin","giant_spider","silex_mite"]
	if not retreat and not flank: return false
	var pos:Vector3 = a.node.position
	var dir := p-pos
	if absf(dir.y) > .65 or a.has("aim"): return false
	dir.y = 0
	var d := dir.length()
	if d > 6 or d < .01 or (d < 2.35 and not retreat): return false
	if not clear(sim,pos,p): return false
	dir /= d
	var side:Vector3 = dir.cross(Vector3.UP)*a.flank
	var arc := .35 if a.kind == "giant_spider" else .72
	var step := (-dir + side*.55) if retreat else (dir + side*arc)
	# A short steering probe must not consume or poison pursuit waypoints.
	var probe := {"node":a.node,"group":a.group,"goal":pos+step,"replan":INF}
	var speed:float = a.pursuit
	if a.get("frost_until",0) > sim.clock: speed *= .5
	var next:Vector3 = sim.advance(probe,speed*dt)
	if next == pos or next.y != pos.y: return false
	a.node.position = next
	a.node.rotation.y = lerp_angle(a.node.rotation.y,atan2(dir.x,dir.z),minf(1,dt*9))
	a.node.scale = a.base_scale
	return true
