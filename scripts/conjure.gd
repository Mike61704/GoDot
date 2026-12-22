extends RefCounted
## One temporary ally outside the actor registry: no targeting, loot or daily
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
	KNIGHT: {kind='knight', tint=Color('53dbff'), speed=4.4, reach=1.5, rest=1.1, damage=5, cue='combat.blade'},
	BEAST: {kind='wolf', tint=Color('54ffb2'), speed=6.5, reach=1.61, rest=.64, damage=3, cue='wolf.alarm'},
	GHOST: {kind='ghost', tint=Color('cb90ff'), speed=3.6, reach=6.0, rest=1.45, damage=6, cue='ghost.attack'},
}
const CAP := 5
const RECOVERY := 30.0
var ally := {}
var last := 0.0

func _whole(value, low:int, high:int) -> int:
	if (value is float or value is int) and value >= low and value <= high and value == int(value):
		return int(value)
	return low

func _remaining(data:Dictionary) -> float:
	var wait = data.get('cooldown')
	if not (wait is float or wait is int) or not is_finite(wait): return 0.0
	return clampf(wait,0,RECOVERY)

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
	return {joined=joined, level=level, xp=xp, threshold=threshold, selected=selected,
		cooldown=_remaining(saved), mana_cost=Skills.mana_cost(live,35),
		duration=14+level*2, unlocked=unlocked}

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
		return q
	return Vector3.INF

func cast(live) -> bool:
	if live.health<=0 or live.guarding or live.world.player_held_by_stream: return false
	var p := profile(live)
	if not p.joined:
		live.say('Join the Mages Guild at the wizard first')
		return false
	if p.cooldown>0 or not ally.is_empty():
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
	ally = {node=node,form=p.selected,kind=style.kind,group='animal',goal=spot,
		style=style,facing=facing,start=live.clock,end=live.clock+p.duration,scan=0.0,
		attack=live.clock+.4,target={},creative=creative,earned=0,power=style.damage+p.level,
		protection=live.hurt_until,look=Look.new(node,style.tint)}
	last = live.clock
	live.state.conjuration.cooldown = RECOVERY
	live.save()
	Audio.emit(live.field,'trail.summon',spot,1.0)
	live.say('%s   •   %ds' % [p.selected,p.duration])
	return true

func dismiss() -> void:
	if not ally.is_empty() and is_instance_valid(ally.node): ally.node.queue_free()
	ally = {}

func tick(live, p:Vector3) -> void:
	var elapsed := maxf(0,live.clock-last)
	last = live.clock
	var data = live.state.get('conjuration')
	if data is Dictionary and data.has('cooldown'):
		var remaining := _remaining(data)-elapsed
		if remaining > .00001:
			data.cooldown = remaining
			if elapsed > 0: live.mana_dirty = true
		else:
			data.erase('cooldown')
			live.mana_dirty = true
	if ally.is_empty(): return
	# Defeat restores HP immediately, even when home is the current tile.
	# Only a new respawn grants protection longer than the normal hurt window.
	var respawn:bool = live.hurt_until>ally.protection and live.hurt_until-live.clock>2
	if respawn or not is_instance_valid(ally.node) or ally.node.is_queued_for_deletion() or live.health<=0 \
		or live.clock>=ally.end or p.distance_to(ally.node.position)>22 or not data is Dictionary or not data.get('joined',false):
		dismiss()
		return
	var dt := minf(.1,elapsed)
	var node:Node3D = ally.node
	if live.clock>=ally.scan:
		ally.scan = live.clock+.22
		var next := _closest(live,p)
		if not is_same(next,ally.target): ally.erase('aim')
		ally.target = next
	var foe:Dictionary = ally.target
	if not _hostile(live,foe,p):
		ally.erase('aim')
		if node.position.distance_to(p)>2.1: _move(live,p,dt,5.2)
	elif node.position.distance_to(foe.node.position)<ally.style.reach and _clear(live,foe):
		ally.goal = foe.node.position
		if live.clock>=ally.attack:
			var landed:bool = live.contact(ally,foe.key)
			node.rotation.y += ally.facing
			if landed: _strike(live,foe)
	else:
		ally.erase('aim')
		_move(live,foe.node.position,dt,ally.style.speed)
	preload('res://scripts/stride.gd').track(node,dt)
	ally.look.animate(live.clock-ally.start,ally.end-live.clock)
	ally.look.pose(node,live.clock)

func _move(live, goal:Vector3, dt:float, speed:float):
	var node:Node3D = ally.node
	ally.goal = goal
	var start := node.position
	node.position = live.advance(ally,dt*speed)
	var dir := node.position-start
	if dir.length_squared()>0:
		node.rotation.y = lerp_angle(node.rotation.y,atan2(dir.x,dir.z)+ally.facing,minf(1,dt*10))

func _closest(live,p:Vector3) -> Dictionary:
	var best := INF
	var candidate := {}
	for a in live.actors.values():
		if not _hostile(live,a,p): continue
		var distance:float = ally.node.position.distance_to(a.node.position)
		if distance<best and _clear(live,a):
			best = distance
			candidate = a
	return candidate

func _clear(live, foe:Dictionary) -> bool:
	var height := .68 if ally.form==BEAST else 1.0
	return live.unobstructed(ally.node.position+Vector3.UP*height,foe.node.position+Vector3.UP*.8)

func _strike(live,foe:Dictionary):
	ally.attack = live.clock+ally.style.rest
	Audio.emit(live.field,ally.style.cue,ally.node.position+Vector3.UP,.65)
	if ally.form==GHOST: ally.look.ray(ally.node,foe.node.position+Vector3.UP*.8,live.clock)
	var before:int = foe.hp
	Watch.guard_hit(live,foe,ally.power)
	_train(live,foe,before-maxi(0,foe.hp))

func _hostile(live, a:Dictionary, p:Vector3) -> bool:
	return not a.is_empty() and a.group in ['enemy','boss'] and a.hp>0 \
		and is_same(live.actors.get(a.key),a) and is_instance_valid(a.node) and a.node.is_visible_in_tree() \
		and not a.node.is_queued_for_deletion() and a.node.position.distance_to(p)<12 \
		and (a.group!='boss' or a.hp>1 or a.get('guard_assist',false))

func _train(live, foe:Dictionary, damage:int) -> void:
	if foe.get('bond_trained',false) or foe.get('no_reward',false) or ally.earned>=3: return
	if ally.creative or live.world._inventory.is_creative(): return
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
	ally.earned += 1
	data.xp = p.xp+1
	if data.xp>=p.threshold:
		data.level = p.level+1
		data.xp = 0
		var note:String = '   •   '+FORMS[data.level-1] if data.level<=FORMS.size() else ''
		live.say('Conjuration   •   Level %d' % data.level + note)
		Audio.pickup(live.field,true)
	else: live.say('Conjuration   +1 XP   •   %d/%d' % [data.xp,p.threshold])
	live.save()
