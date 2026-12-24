extends RefCounted

const Audio = preload("res://scripts/play_audio.gd")
const Tell = preload("res://scripts/enemy_tactics_fx.gd")
const ContractTell=preload('res://scripts/charter_beast_tell.gd')
const Recorded=preload('res://scripts/writ_audio.gd')

# Local coordinates are locked at commitment. Neither circling nor hitting
# the monster can drag the warning after the player.
static func tick(sim, a:Dictionary, p:Vector3, active:bool, enraged:bool) -> bool:
	if a.has("tell"):
		if not active or (a.tell is ContractTell and sim.world._inventory.is_creative()):
			cancel(a)
			return false
		var tell = a.tell
		# A hit on the other flank must not hide a committed attack.
		if tell is ContractTell and not tell.released: sim.focused_enemy=a
		var elapsed:float = sim.clock - a.special_start
		if elapsed >= tell.delay and not tell.released:
			tell.released = true
			a.attack = sim.clock + a.recovery * (.78 if enraged else 1.0)
			a.special_ready = sim.clock + (4.2 if enraged or a.get('drilled',false) else 6.5)
			var caught:=impact(sim, a, p, a.power + 2 + int(enraged),tell.style in ['breath','reprisal','briar','knell'])
			if tell is ContractTell:
				if tell.style=='briar': a.special_ready=a.attack
				tell.sound(sim.field)
				if not caught: opening(sim,a)
			elif not caught and a.get('drilled',false):
				opening(sim,a)
			elif a.kind in ['silex_mite','chimejaw']:
				Recorded.effect(sim,tell.style,a.kind,tell.global_position,tell.impact(),.4)
			elif tell.style=='reprisal' and a.group=='boss':
				Recorded.effect(sim,tell.style,'warden',tell.global_position,tell.impact(),.4)
			else: Audio.emit(sim.field, tell.impact(), tell.global_position, .4)
		if elapsed >= tell.delay + .62 and sim.clock>=a.get('open_until',0):
			cancel(a)
		return true
	if active and a.has('writ_peer'):
		if sim.world._inventory.is_creative(): return true
		# Only one telegraph owns the bar. Respect the other attack's opening
		# too, without freezing a pursuing Revenant outside striking range.
		if not a.has('aim') and sim.clock>=a.attack and sim.actors.get(a.writ_peer,{}).has('tell'):
			return a.kind=='wicker_wisp' or a.node.position.distance_to(p)<=a.special[1]
	if active and a.kind=='wicker_wisp':
		# A committed patch of briars, never a tracking strike. Float back
		# between casts rather than chasing the player into melee.
		var pos:Vector3=a.node.position
		var delta:=p-pos
		if delta.length()>a.special[1] or absf(delta.y)>1.25 or not clear(sim,pos,p): return false
		if sim.clock<a.attack:
			if delta.length()>=4.5: return true
			a.retreat=sim.clock+.1
			return false
		begin(sim,a,delta,'briar',a.special[2])
		a.tell.center=a.tell.to_local(p)
		return true
	if not active or a.special.is_empty() or a.has("aim") or sim.clock < maxf(a.attack, a.get("special_ready",0)):
		return false
	# A Warden responds to an interrupted cast, never replaces the opening
	# projectile or a cast in flight. Backing out forces a normal spell instead.
	if a.special[0] == "reprisal" and not a.get('drilled',false) and sim.clock >= a.get("braced_until",0): return false
	var from:Vector3 = a.node.position
	var dir := p - from
	dir.y = 0
	if dir.length() > a.special[1] or absf(p.y-from.y) > .65 or not clear(sim, from, p): return false
	begin(sim,a,dir,a.special[0],a.special[2])
	return true

const OPEN_TIME:=1.16
static func opening(sim,a:Dictionary):
	a.punished=false
	a.open_until=sim.clock+OPEN_TIME
	a.tell.exposed=true
	if a.tell is ContractTell: return
	Audio.emit(sim.field,'mining.stone_break',a.tell.global_position,.25)

static func begin(sim,a:Dictionary,dir:Vector3,style:String,delay:float,cue:='combat.warning'):
	var from:Vector3=a.node.position
	a.node.rotation.y = atan2(dir.x,dir.z)
	a.special_start = sim.clock
	a.tell = ContractTell.new() if style in ['briar','knell'] else Tell.new()
	if a.node.has_meta("swing_start"): a.node.remove_meta("swing_start")
	a.tell.style = style
	a.tell.delay = delay
	a.node.add_child(a.tell)
	a.tell.global_transform = Transform3D(Basis(Vector3.UP,a.node.rotation.y), from)
	if a.tell is ContractTell or (a.get('drilled',false) and not sim.focused_enemy.has('tell')):
		sim.focused_enemy=a
		sim.focus_until=sim.clock+delay+1.5
	if a.tell is ContractTell:
		preload('res://scripts/charter_sound.gd').play(sim,'wisp' if style=='briar' else 'revenant',from+Vector3.UP)
	else:
		Audio.emit(sim.field,cue,from + Vector3.UP,.45)

# The chosen foe only steers the windup. At release, test current feet against
# the original warning, including anyone who walked in after commitment.
static func impact(sim, a:Dictionary, p:Vector3, power:int,magic:bool) -> bool:
	var tell = a.tell
	var origin:Vector3 = tell.global_position
	var feet := p
	if "world" in sim and "player" in sim.world:
		feet = sim.world.player.global_position - Vector3.UP*.84
	var caught:bool=tell.contains(tell.to_local(feet)) and clear(sim, origin, feet)
	if caught:
		var ground:bool=tell.style in ['brand','hollow','briar']
		sim.damage(power, a.title, Vector3.INF if ground else origin,magic)
	if not "aggro" in sim: return caught
	var seen := {}
	for node in sim.aggro.defenders(sim):
		if not is_instance_valid(node) or node.is_queued_for_deletion() or seen.has(node): continue
		seen[node] = true
		var at:Vector3 = node.global_position
		if tell.contains(tell.to_local(at)) and clear(sim, origin, at):
			sim.aggro.harm(sim, node, power)
	return caught

static func clear(sim, from:Vector3, to:Vector3) -> bool:
	return sim.unobstructed(from + Vector3.UP,to + Vector3.UP) and sim.unobstructed(from + Vector3.UP*.25,to + Vector3.UP*.25)

static func cancel(a:Dictionary) -> void:
	if not a.has("tell"): return
	a.tell.finish()
	a.erase("tell")

# React to landed blows, not input. No free damage, invulnerability or
# animation cancel. Ordinary counters and caster interruption still apply.
static func pressure(sim, a:Dictionary, weapon:int) -> void:
	if a.kind=='wicker_wisp' and a.has('tell') and not a.tell.released and sim.clock>=a.get('braced_until',0):
		cancel(a)
		a.attack=sim.clock+1.05
		a.braced_until=sim.clock+3.0
		Audio.emit(sim.field,'magic.cancel',a.node.position+Vector3.UP,.4)
	if weapon in [0,205,571,574,575,576,584] or a.heavy: return
	var repeated:bool = sim.clock - a.get("last_melee",-INF) < .68
	a.last_melee = sim.clock
	if repeated and sim.clock >= a.get("evade_ready",0):
		if a.kind == "bandit":
			# Stagger first, then a short committed sidestep and planted recovery.
			a.retreat = sim.clock + .55 # Window to start after stagger, not extra movement.
			a.erase("dodge_dir")
		else:
			a.retreat = sim.clock + .84
		a.evade_ready = sim.clock + 4.5
		a.flank *= -1

static func maneuver(sim, a:Dictionary, p:Vector3, dt:float) -> bool:
	# Follow a committed tunnel detour before circling again at a corner.
	if a.kind=='silex_mite' and not a.get('waypoints',[]).is_empty(): return false
	var retreat:bool = sim.clock < a.get("retreat",0)
	if not retreat and sim.clock < a.get("planted_until",0): return true
	var flank:bool = a.kind in ["bandit","goblin","giant_spider","silex_mite"]
	# Armoured foes angle into reach; spellcasters reposition between casts.
	var caster:bool = a.kind in ["witch","sorcerer","necromancer"]
	if a.group == "enemy" and (a.kind == "dark_knight" or (caster and sim.clock < a.attack)):
		flank = true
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
	if a.kind == "bandit": arc = .95
	elif a.kind == "dark_knight": arc = .45
	var step := (-dir + side*.55) if retreat else (dir + side*arc)
	var dodge:bool = retreat and a.kind == "bandit"
	if dodge:
		if not a.has("dodge_dir"):
			a.dodge_dir = side - dir*.65
			a.retreat = sim.clock + .36
			a.planted_until = a.retreat + .32
		step = a.dodge_dir
	# A short steering probe must not consume or poison pursuit waypoints.
	var probe := {"node":a.node,"group":a.group,"goal":pos+step,"replan":INF}
	var speed:float = a.pursuit
	if dodge: speed = minf(5.8,speed*1.25)
	if a.get("frost_until",0) > sim.clock: speed *= .5
	var next:Vector3 = sim.advance(probe,speed*dt)
	if next == pos or next.y != pos.y:
		if not dodge: return false
		# Blocked lane: stop here rather than snapping onto a curb or trying
		# a new direction every frame. Keep the same punishable pause.
		a.retreat = sim.clock
		a.planted_until = sim.clock + .32
		return true
	a.node.position = next
	a.node.rotation.y = lerp_angle(a.node.rotation.y,atan2(dir.x,dir.z),minf(1,dt*9))
	a.node.scale = a.base_scale
	return true
