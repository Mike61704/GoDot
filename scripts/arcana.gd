extends RefCounted
## The guild teaches spells independently of adventurer talents. Store ranks,
## not a second point balance: members from older worlds get full credit.
const Skills = preload('res://scripts/skill_paths.gd')
const Audio = preload('res://scripts/play_audio.gd')
const SPELLS := {
	'duration': {school='Conjuration', name='Long Bond', cap=3, cost=1, hint='Each rank keeps every new spirit here for 10s longer.'},
	'cohort': {school='Conjuration', name='Spirit Cohort', cap=2, cost=2, hint='One extra spirit per rank. Cast again to fill each slot.'},
	'blade': {school='Binding', name='Bound Blade', mana=12, recovery=1.8, hint='Summon a sweeping sword. 10 / 14 / 18 damage.'},
	'bow': {school='Binding', name='Bound Bow', mana=16, recovery=2.5, hint='Conjure a bow and fire a spirit arrow. 12 / 17 / 22 damage.'},
	'armor': {school='Binding', name='Bound Armor', mana=25, recovery=22.0, hint='Reduce damage by 25 / 35 / 45% for 15s.'},
	'trap': {school='Binding', name='Rune Trap', mana=20, recovery=6.0, hint='Lay a rune on the ground. Foes trigger 15 / 22 / 29 damage.'},
	'heal': {school='Restoration', name='Healing Light', mana=20, recovery=5.0, hint='Restore 6 / 10 / 14 health immediately.'},
	'ward': {school='Restoration', name='Sanctuary', mana=30, recovery=15.0, hint='You and your wolf heal 1 / 2 / 3 HP every 2s inside for 8s.'},
	'fire': {school='Elements', name='Flame Fan', mana=24, recovery=4.0, hint='Scorch enemies in front of you for 10 / 15 / 20 damage.'},
	'frost': {school='Elements', name='Frost Nova', mana=26, recovery=7.0, hint='Slow nearby foes and deal 6 / 10 / 14 damage.'},
}

# Conjure.profile also queries our duration and capacity. Read the underlying
# membership directly here so neither profile needs the other to initialize.
func joined(live) -> bool:
	var bond = live.state.get('conjuration')
	return bond is Dictionary and bond.get('joined') is bool and bond.joined

func _budget(live) -> int:
	if not joined(live): return 0
	var bond = live.state.conjuration.get('level')
	var training := 1
	if (bond is int or bond is float) and bond >= 1 and bond <= 5 and bond == int(bond):
		training = int(bond)
	return 3 + maxi(0,live.level - 1) + 2 * (training - 1)

func _ranks(live) -> Dictionary:
	var saved = live.state.get('arcana')
	var result := {}
	if saved is not Dictionary: return result
	var left := _budget(live)
	for key in SPELLS:
		var value = saved.get(key)
		if not (value is float or value is int): continue
		if not (value >= 1 and value <= SPELLS[key].get('cap',3) and value == int(value)): continue
		var price:int = SPELLS[key].get('cost',1) * int(value)
		if price > left: continue
		result[key] = int(value)
		left -= price
	return result

func rank(live, key:String) -> int:
	return _ranks(live).get(key,0)

func points(live) -> int:
	var left := _budget(live)
	var trained := _ranks(live)
	for key in trained: left -= int(SPELLS[key].get('cost',1)) * int(trained[key])
	return left

func learn(live, key:String) -> bool:
	if not SPELLS.has(key) or live.health <= 0: return false
	var spell:Dictionary = SPELLS[key]
	var trained := _ranks(live)
	var owned:int = trained.get(key,0)
	if owned >= spell.get('cap',3) or points(live) < spell.get('cost',1): return false
	trained[key] = owned + 1
	live.state.arcana = trained
	live.save()
	Audio.emit(live.field,'magic.grove')
	return true

# Changing schools is free at the Archmage. Never let a reset refresh an
# ability or erase the spirit bond, including XP earned before this release.
func retrain(live) -> bool:
	if live.health <= 0 or _ranks(live).is_empty() or not live.mage_hall.near_master(live): return false
	var p:Dictionary = live.conjure.profile(live)
	if p.cooldown > 0 or p.get('active',0) > 0: return false
	for key in SPELLS:
		if _remaining(live,key)>0: return false
	live.bound_magic.clear()
	live.school_magic.clear()
	live.state.erase('arcana')
	live.save()
	Audio.emit(live.field,'magic.grove')
	return true

func _remaining(live, key:String) -> float:
	var times = live.state.get('arcana_recovery')
	if times is not Dictionary: return 0.0
	var wait = times.get(key)
	if not (wait is int or wait is float) or not is_finite(wait): return 0.0
	return clampf(wait,0.0,SPELLS[key].get('recovery',0.0))

func tick(live, dt:float) -> void:
	var times = live.state.get('arcana_recovery')
	if times is not Dictionary or times.is_empty() or dt <= 0: return
	for key in times.keys():
		var left := _remaining(live,key) - dt if SPELLS.has(key) else 0.0
		if left <= 0: times.erase(key)
		else: times[key] = left
	live.mana_dirty = true

func catalog(live) -> Array:
	var p:Dictionary = live.conjure.profile(live)
	var learned := _ranks(live)
	var rows := [{id='summon', school='Conjuration', name='Conjure Spirit',
		description='%s · %ds · %d/%d active. Train by fighting.' % [p.selected,p.duration,p.get('active',0),p.get('capacity',1)],
		rank=p.level if p.joined else 0, cap=5, cost=0, mana=p.mana_cost, cooldown=p.cooldown,
		recovery=p.get('recovery',30.0), passive=false, binding='summon'}]
	for key in SPELLS:
		var spell:Dictionary = SPELLS[key]
		var passive := not spell.has('mana')
		rows.append({id=key, school=spell.school, name=spell.name, description=spell.hint,
			rank=learned.get(key,0), cap=spell.get('cap',3), cost=spell.get('cost',1),
			mana=Skills.mana_cost(live,spell.get('mana',0)), cooldown=_remaining(live,key),
			recovery=spell.get('recovery',0.0), passive=passive, binding='' if passive else key})
	return rows

func _deny(live, reason:String) -> bool:
	live.say(reason)
	Audio.emit(live.field,'magic.fizzle',Vector3.INF,.6)
	return false

func shortcut(code:int) -> String:
	for action in Bindings.ACTIONS:
		if action not in ['summon','grimoire'] and not SPELLS.has(action): continue
		if Bindings.key(action)==code and Bindings.conflict(action,code).is_empty(): return action
	return ''

func cast(live, key:String) -> bool:
	if live.health<=0 or live.guarding or live.world.player_held_by_stream: return false
	if key == 'summon': return live.conjure.cast(live)
	if not SPELLS.has(key) or not SPELLS[key].has('mana'): return false
	if not joined(live): return _deny(live,'Join the Mages Guild at the Archmage first')
	var spell:Dictionary = SPELLS[key]
	var learned := rank(live,key)
	if learned == 0: return _deny(live,'Learn %s in the Grimoire first' % spell.name)
	var wait := _remaining(live,key)
	if wait > 0: return _deny(live,'%s · %.1fs remaining' % [spell.name,wait])
	var price := Skills.mana_cost(live,spell.mana)
	var free:bool = live.world._inventory.is_creative()
	if not free and live.mana < price: return _deny(live,'Need %d mana' % price)
	var effect = live.bound_magic if spell.school=='Binding' else live.school_magic
	# A hit can synchronously trigger a world save. Include the debit and
	# recovery in that snapshot, rolling back only if no effect was started.
	var mana:float = live.mana
	var delay:float = live.regen_delay
	if not free and not live.spend_mana(price): return false
	if live.state.get('arcana_recovery') is not Dictionary: live.state.arcana_recovery = {}
	live.state.arcana_recovery[key] = spell.recovery
	if not effect.cast(live,key,learned):
		live.state.arcana_recovery.erase(key)
		live.mana = mana
		live.regen_delay = delay
		return false
	live.mana_dirty = true
	if not free and live.world is WorldRoot:
		live.writs.field.Trials.cast(live.writs.field,live,key)
	return true
