extends RefCounted
## Defenders outside the actor registry: no player targeting, loot or daily
## respawn record for a spirit. Only the bond and remaining recovery are saved.
const Audio = preload('res://scripts/play_audio.gd')
const Skills = preload('res://scripts/skill_paths.gd')
const Watch = preload('res://scripts/town_life.gd')
const Look = preload('res://scripts/conjure_fx.gd')
const KNIGHT := 'Spirit Knight'
const BEAST := 'Spectral Beast'
const GHOST := 'Ghost Monster'
const FORMS := [KNIGHT,BEAST,GHOST]
const STYLE := {
	KNIGHT: {kind='knight', hp=40, tint=Color('53dbff'), speed=6.6, reach=1.5, rest=.78, damage=8, cue='combat.blade'},
	BEAST: {kind='wolf', hp=20, tint=Color('54ffb2'), speed=7.45, reach=1.61, rest=.57, damage=5, cue='wolf.alarm'},
	GHOST: {kind='ghost', hp=14, tint=Color('cb90ff'), speed=3.6, reach=6.0, rest=1.45, damage=6, cue='ghost.attack'},
}
const CAP := 5
const RECOVERY := 30.0
const RECAST := 2.0
var allies:Array[Dictionary] = []
# Legacy callers inspect the most recently summoned surviving spirit.
var ally:Dictionary:
	get: return allies.back() if not allies.is_empty() else {}
var last := 0.0

func _whole(value, low:int, high:int) -> int:
	if (value is float or value is int) and value >= low and value <= high and value == int(value):
		return int(value)
	return low

func _remaining(live,data:Dictionary) -> float:
	var wait = data.get('cooldown')
	if not (wait is float or wait is int) or not is_finite(wait): return 0.0
	# A newly learned slot can be used on an existing bond. Reduce the
	# pending wait once, without restoring or extending old-save timers.
	if wait>RECAST and _rank(live,'cohort',2)>0: return RECAST
	return clampf(wait,0,RECOVERY)

func _rank(live,key:String,cap:int) -> int:
	var arcana = live.get('arcana')
	if not arcana is Object or not arcana.has_method('rank'): return 0
	return _whole(arcana.rank(live,key),0,cap)

func profile(live) -> Dictionary:
	var saved = live.state.get('conjuration')
	if not saved is Dictionary: saved = {}
	var joined:bool = saved.get('joined') is bool and saved.joined
	var level := _whole(saved.get('level'),1,CAP) if joined else 1
	var threshold := level+1 if level<CAP else 0
	var xp := _whole(saved.get('xp'),0,threshold-1) if level < CAP else 0
	var unlocked := FORMS.slice(0,level) if joined else []
	var selected = saved.get('selected')
	if not selected is String or selected not in unlocked: selected = KNIGHT
	var capacity := 1+_rank(live,'cohort',2) if joined else 1
	var bonus := 10*_rank(live,'duration',3) if joined else 0
	var recovery := RECAST if capacity>1 else RECOVERY
	return {joined=joined, level=level, xp=xp, threshold=threshold, selected=selected,
		cooldown=_remaining(live,saved), mana_cost=Skills.mana_cost(live,35),
		active=allies.size(), capacity=capacity, recovery=recovery,
		duration=14+level*2+bonus, unlocked=unlocked}

func join(live) -> bool:
	if profile(live).joined or live.health<=0: return false
	live.state.conjuration = {joined=true,level=1,xp=0,selected=KNIGHT}
	live.save()
	live.say('Mages Guild   •   Spirit Knight learned')
	Audio.pickup(live.field,true)
	return true

func choose(live, key:String) -> bool:
	var p := profile(live)
	if key not in p.unlocked: return false
	if key != p.selected:
		live.state.conjuration.selected = key
		live.save()
	return true

func _space(live, feet:Vector3) -> Vector3:
	var facing:Basis = live.world.player.global_basis
	for offset in [Vector3(1,0,-1),Vector3(-1,0,-1),Vector3(0,0,-1.6),Vector3(1,0,1),Vector3(-1,0,1)]:
		var q:Vector3 = feet + facing*offset
		q.y = live.floor_at(floori(q.x),roundi(feet.y),floori(q.z),true)
		if q.y == -9999 or not live.clear_body(q,.36): continue
		if not live.unobstructed(feet+Vector3.UP,q+Vector3.UP): continue
		if live.actors.values().any(func(a): return a.node.position.distance_to(q)<.9): continue
		if allies.any(func(a): return is_instance_valid(a.node) and a.node.position.distance_to(q)<.9): continue
		return q
	return Vector3.INF

func cast(live) -> bool:
	if live.health<=0 or live.guarding or live.world.player_held_by_stream: return false
	var p := profile(live)
	if not p.joined:
		live.say('Join the Mages Guild at the wizard first')
		return false
	if p.active>=p.capacity:
		live.say('Conjuration   •   %d/%d spirits active' % [p.active,p.capacity])
		return false
	if p.cooldown>0:
		live.say('Conjuration   •   %ds remaining' % ceili(p.cooldown))
		return false
	var spot := _space(live,live.world.player.global_position-Vector3.UP*.84)
	if not spot.is_finite():
		live.say('Need clear ground nearby')
		return false
	var creative:bool = live.world._inventory.is_creative()
	if not creative and not live.spend_mana(p.mana_cost):
		live.say('Need %d mana' % p.mana_cost)
		Audio.emit(live.field,'magic.fizzle',Vector3.INF,.6)
		return false
	var style:Dictionary = STYLE[p.selected]
	var node:Node3D
	match p.selected:
		BEAST:
			node = preload('res://scripts/fauna.gd').create('wolf')
			node.scale = Vector3.ONE*1.2
		GHOST:
			node = preload('res://scripts/monsters.gd').create('ghost',live.gen._seed,513)
		_:
			node = preload('res://scripts/townsfolk.gd').create('knight',live.gen._seed,513)
			node.resident_key = '@spirit'
	node.name = 'GuildSpirit'
	live.add_child(node)
	node.set_process(false)
	node.position = spot
	var facing := -PI/2 if p.selected==BEAST else 0.0
	node.rotation.y = live.world.player.rotation.y+PI+facing
	# Reuse ground navigation (including one-block steps and closed doors),
	# not the resident, wildlife or hostile AI. No registration in live.actors.
	var slot := 0
	while allies.any(func(s): return s.slot==slot): slot+=1
	var hp:int = style.hp+4*p.level
	allies.append({hp=hp,max_hp=hp,hurt=0.0,node=node,form=p.selected,kind=style.kind,group='animal',goal=spot,
		slot=slot,anchor=live.world.player.global_position-Vector3.UP*.84,
		heading=Vector3.FORWARD,follow=0.0,pause=live.clock+.85+.18*slot,
		style=style,facing=facing,start=live.clock,end=live.clock+p.duration,scan=0.0,
		attack=live.clock+.4,target={},creative=creative,earned=0,power=style.damage+p.level,
		protection=live.hurt_until,look=Look.new(node,style.tint)})
	last = live.clock
	live.state.conjuration.cooldown = p.recovery
	live.save()
	Audio.emit(live.field,'trail.summon',spot,1.0)
	live.say('%s   •   %ds' % [p.selected,p.duration])
	return true

func defenders() -> Array:
	return allies.filter(func(s): return s.hp>0 and is_instance_valid(s.node) and not s.node.is_queued_for_deletion())

func harm(live,spirit:Dictionary,amount:int) -> bool:
	if amount<=0: return false
	var index := allies.find_custom(func(s): return is_same(spirit,s))
	if index<0 or not is_instance_valid(spirit.node) or spirit.node.is_queued_for_deletion(): return false
	if spirit.hp<=0 or live.clock>=spirit.end: return false
	spirit.hp = maxi(0,spirit.hp-amount)
	spirit.hurt = live.clock+.24
	var at:Vector3 = spirit.node.position+Vector3.UP
	if spirit.hp==0:
		allies.remove_at(index)
		spirit.node.queue_free()
		Look.Fx.burst(live,at,spirit.style.tint)
		Audio.emit(live.field,'ghost.death',at,.4)
	else:
		spirit.look.injury(spirit)
		Audio.emit(live.field,'combat.plate' if spirit.form==KNIGHT else 'combat.flesh',at,.4)
	return true

func dismiss() -> void:
	for spirit in allies:
		if is_instance_valid(spirit.node): spirit.node.queue_free()
	allies.clear()

func tick(live, p:Vector3) -> void:
	var elapsed := maxf(0,live.clock-last)
	last = live.clock
	var data = live.state.get('conjuration')
	if data is Dictionary and data.has('cooldown'):
		var remaining := _remaining(live,data)-elapsed
		if remaining > .00001:
			data.cooldown = remaining
			if elapsed > 0: live.mana_dirty = true
		else:
			data.erase('cooldown')
			live.mana_dirty = true
	if allies.is_empty(): return
	if live.health<=0 or not data is Dictionary or not data.get('joined',false):
		dismiss()
		return
	for i in range(allies.size()-1,-1,-1):
		var spirit := allies[i]
		if not is_instance_valid(spirit.node) or spirit.node.is_queued_for_deletion():
			allies.remove_at(i)
			continue
		# Defeat restores HP immediately. Respawn grants longer protection than a hit.
		var respawn:bool = live.hurt_until>spirit.protection and live.hurt_until-live.clock>2
		if respawn or spirit.hp<=0 or live.clock>=spirit.end or p.distance_to(spirit.node.position)>22:
			spirit.node.queue_free()
			allies.remove_at(i)
			continue
		_update(live,spirit,p,minf(.1,elapsed))

func _update(live,spirit:Dictionary,p:Vector3,dt:float):
	var node:Node3D = spirit.node
	if live.clock>=spirit.scan:
		spirit.scan = live.clock+.12
		# Don't swap opponents at a crossing, especially mid-swing.
		if not _hostile(live,spirit.target,p) or not _clear(live,spirit,spirit.target):
			spirit.erase('aim')
			spirit.target = _closest(live,spirit,p)
	var foe:Dictionary = spirit.target
	if not _hostile(live,foe,p):
		spirit.erase('aim')
		_escort(live,spirit,p,dt)
		_separate(live,spirit,dt)
	else:
		spirit.erase('patrol')
		spirit.pause = live.clock+.5
		_engage(live,spirit,foe,dt)
	preload('res://scripts/stride.gd').track(node,dt)
	spirit.look.animate(live.clock-spirit.start,spirit.end-live.clock)
	spirit.look.pose(node,live.clock)
	spirit.look.recoil(node,spirit.hurt-live.clock)

# Patrol in short arcs while the player rests. Hold each destination; never
# start a path search for an optional stroll, or follow a stale detour to it.
func _escort(live,spirit:Dictionary,p:Vector3,dt:float):
	var start:Vector3 = spirit.node.position
	var delta:Vector3 = p-spirit.anchor
	delta.y = 0
	if delta.length_squared()>.000025:
		spirit.anchor = p
		spirit.heading = delta.normalized()
		spirit.follow = live.clock+.38
	if live.clock<spirit.follow or start.distance_to(p)>3.8:
		spirit.erase('patrol')
		spirit.pause = live.clock+.38
		var dir:Vector3 = spirit.heading
		var wing:float = [1.2,-1.2,0.0][spirit.slot]
		var goal := p-dir*(2.1 if wing==0 else 1.25)+dir.cross(Vector3.UP)*wing
		if start.distance_to(goal)>.16: _move(live,spirit,goal,dt*6.4)
	elif live.clock>=spirit.pause:
		if not spirit.has('patrol'):
			var offset := start-p
			var angle := atan2(offset.z,offset.x)
			for turn in [1.12,-1.12,.76,-.76]:
				var target := p+Vector3(cos(angle+turn),0,sin(angle+turn))*(2.1+.36*int(spirit.slot))
				if live.floor_at(floori(target.x),roundi(start.y),floori(target.z),false)!=roundi(start.y): continue
				target.y=start.y
				if not live.clear_body(target,.36) or not live.unobstructed(start+Vector3.UP*.5,target+Vector3.UP*.5): continue
				spirit.patrol=target
				break
			if not spirit.has('patrol'):
				spirit.pause=live.clock+.65
				return
		var probe := {node=spirit.node,group='animal',goal=spirit.patrol,replan=INF}
		var next:Vector3 = live.advance(probe,dt*1.85)
		if next.y==start.y and (next.distance_to(p)>1.0 or next.distance_to(p)>start.distance_to(p)):
			spirit.node.position=next
		if spirit.node.position==start or next.distance_to(spirit.patrol)<.08:
			spirit.erase('patrol')
			spirit.pause=live.clock+.45+.13*spirit.slot
	_face(spirit,spirit.node.position-start,dt)

func _engage(live,spirit:Dictionary,foe:Dictionary,dt:float):
	var node:Node3D = spirit.node
	var point:Vector3 = foe.node.position
	var gap := node.position.distance_to(point)
	# Keep moving through the windup. Stopping at the reach boundary made
	# every step by a fleeing opponent restart the same swing indefinitely.
	var spacing:float = spirit.style.reach - .28
	var travel:float = dt*spirit.style.speed
	if gap>spacing:
		_move(live,spirit,point,minf(travel,gap-spacing))
	elif gap<.87 and gap>.01 and spirit.form!=GHOST:
		var away := (node.position-point).normalized()
		_move(live,spirit,node.position+away,minf(travel,.87-gap))
	_separate(live,spirit,dt)
	var delta := point-node.position
	var aligned := _face(spirit,delta,dt)
	if delta.length()>spirit.style.reach or not _clear(live,spirit,foe):
		spirit.erase('aim')
		return
	if live.clock<spirit.attack or not aligned: return
	spirit.goal = point
	var landed:bool = live.contact(spirit,foe.key)
	node.rotation.y += spirit.facing
	if landed: _strike(live,spirit,foe)

func _face(spirit:Dictionary,dir:Vector3,dt:float) -> bool:
	if dir.x==0 and dir.z==0: return false
	var node:Node3D = spirit.node
	var yaw:float = atan2(dir.x,dir.z)+spirit.facing
	node.rotation.y = rotate_toward(node.rotation.y,yaw,dt*13)
	return absf(angle_difference(node.rotation.y,yaw))<.01

# Small lateral steps let several allies surround the same foe. Don't let
# a blocked sidestep consume the pursuit path or trigger its own detour.
func _separate(live,spirit:Dictionary,dt:float):
	for other in allies:
		if is_same(spirit,other) or not is_instance_valid(other.node): continue
		var pos:Vector3 = spirit.node.position
		var away:Vector3 = pos-other.node.position
		var gap := away.length()
		if gap>=1.06: continue
		if gap<.001: away = Vector3.RIGHT
		var probe := {node=spirit.node,group='animal',goal=pos+away.normalized(),replan=INF}
		var next:Vector3 = live.advance(probe,minf(1.06-gap,dt*3.5))
		if next.y==pos.y: spirit.node.position = next

func _move(live,spirit:Dictionary,goal:Vector3,travel:float):
	spirit.goal = goal
	# advance caps individual ground probes at .18, even on slow frames.
	while travel>0:
		var next:Vector3 = live.advance(spirit,travel)
		if next==spirit.node.position: break
		spirit.node.position = next
		travel -= .18

func _closest(live,spirit:Dictionary,p:Vector3) -> Dictionary:
	var best := INF
	var candidate := {}
	for a in live.actors.values():
		if not _hostile(live,a,p): continue
		var distance:float = spirit.node.position.distance_to(a.node.position)
		if distance<best and _clear(live,spirit,a):
			best = distance
			candidate = a
	return candidate

func _clear(live,spirit:Dictionary, foe:Dictionary) -> bool:
	var height := .68 if spirit.form==BEAST else 1.0
	return live.unobstructed(spirit.node.position+Vector3.UP*height,foe.node.position+Vector3.UP*.8)

func _strike(live,spirit:Dictionary,foe:Dictionary):
	spirit.attack = live.clock+spirit.style.rest
	Audio.emit(live.field,spirit.style.cue,spirit.node.position+Vector3.UP,.65)
	if spirit.form==GHOST: spirit.look.ray(spirit.node,foe.node.position+Vector3.UP*.8,live.clock)
	var before:int = foe.hp
	var amount := mini(spirit.power,_allowance(foe))
	if foe.group=='animal': live.hit(foe,amount,false)
	else: Watch.guard_hit(live,foe,amount)
	var damage := before-maxi(0,foe.hp)
	if damage<=0: return
	if 'aggro' in live and live.aggro: live.aggro.provoke(live,foe,spirit.node,damage)
	if foe.group=='animal': return
	if foe.group=='boss': foe.spirit_damage = foe.get('spirit_damage',0)+damage
	_train(live,spirit,foe,damage)

# One shared limit per Warden, not per cast. A single player tag must not
# allow three spirits to collect the entire bounty. Preserve quest kills too.
func _allowance(foe:Dictionary) -> int:
	var limit:int = foe.hp
	var boss:bool = foe.group=='boss'
	if not foe.get('guard_assist',false) and (boss or foe.get('quest',false) or foe.key.begins_with('vault/') or foe.key.begins_with('briar/')):
		limit -= 1
	if boss: limit = mini(limit,floori(foe.max_hp*.5)-foe.get('spirit_damage',0))
	return limit

func _hostile(live, a:Dictionary, p:Vector3) -> bool:
	if a.is_empty(): return false
	if a.group=='animal':
		var quarry = a.get('quarry')
		if not quarry is String or (quarry!='@player' and not quarry.begins_with('@ally')): return false
	elif a.group not in ['enemy','boss']: return false
	return a.hp>0 and not a.get('sleeping',false) \
		and is_same(live.actors.get(a.key),a) and is_instance_valid(a.node) and a.node.is_visible_in_tree() \
		and not a.node.is_queued_for_deletion() and a.node.position.distance_to(p)<12 \
		and _allowance(a)>0

func _train(live,spirit:Dictionary, foe:Dictionary, damage:int) -> void:
	if foe.get('bond_trained',false) or foe.get('no_reward',false) or spirit.earned>=3: return
	if spirit.creative or live.world._inventory.is_creative(): return
	var p := profile(live)
	if p.level>=CAP: return
	# Require a substantial contribution, not a cast, graze or last-hit tag.
	foe.bond_damage = foe.get('bond_damage',0)+damage
	if foe.bond_damage<8: return
	foe.bond_trained = true
	var data:Dictionary = live.state.conjuration
	if data.get('day')!=live.world._day or not data.get('trained') is Array:
		data.day = live.world._day
		data.trained = []
	if foe.key in data.trained: return
	data.trained.append(foe.key)
	spirit.earned += 1
	data.xp = p.xp+1
	if data.xp>=p.threshold:
		data.level = p.level+1
		data.xp = 0
		var note:String = '   •   '+FORMS[data.level-1] if data.level<=FORMS.size() else ''
		live.say('Conjuration   •   Level %d' % data.level + note)
		Audio.pickup(live.field,true)
	else: live.say('Conjuration   +1 XP   •   %d/%d' % [data.xp,p.threshold])
	live.save()
