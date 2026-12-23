extends RefCounted
## The final warden (not a cache sentinel or a chest) owns the cooldown.
## Old saves recorded its day but not the fraction of the day.
const Vault = preload('res://scripts/deep_vault.gd')
const DAYS = 7

static func prefix(cell: Vector2i) -> String:
	return 'vault/'+str(cell)+'/'

static func death_day(state: Dictionary, key: String) -> int:
	var day: Variant = state.get('dead/'+key+'warden')
	if (day is int or day is float) and day >= 1 and day <= 2147483647 and int(day) == day:
		return int(day)
	return 0

static func completed_at(state: Dictionary, point: Vector2) -> bool:
	return death_day(state,prefix(Vector2i((point/256).floor()))) > 0

static func record(live, v: Dictionary) -> void:
	if v.cleared or live.state.has(v.key+'hour'): return
	if death_day(live.state,v.key) != live.world._day: return
	live.state[v.key+'hour'] = live.world._time
	live.save()

# Include jumps, broken crossings and the entire descent, not just surveyed floor.
static func occupied(plan: Dictionary, pos: Vector3) -> bool:
	var delta := pos - Vector3(plan.entry)
	if absf(delta.x) > 2*Vault.STRIDE+8 or delta.z < .5 or pos.z > plan.boss.z+11: return false
	return delta.y < 1 and pos.y < plan.boss.y+10+maxf(0,Vault.DEPTH-delta.z)

static func reopen(live, cell: Vector2i, plan: Dictionary, p: Vector3) -> bool:
	var key := prefix(cell)
	var day := death_day(live.state,key)
	if not day:
		# Actor spawning and the victory trial also check key presence.
		if live.state.erase('dead/'+key+'warden'):
			live.state.erase(key+'hour')
			live.save()
		return false
	if live.world._day < day+DAYS: return false
	var hour: Variant = live.state.get(key+'hour',0)
	if not (hour is int or hour is float) or not (hour >= 0 and hour < 1): hour = 0
	if live.world._day == day+DAYS and live.world._time < hour: return false
	var base := Vector3(cell.x*256,0,cell.y*256)
	if occupied(plan,p-base) or occupied(plan,live.world.player.global_position-base): return false
	for actor in live.actors.keys():
		if actor.begins_with(key):
			live.remove_actor(actor)
			live.spells._cancel(live,actor)
	for bolt in live.spells.bolts.duplicate():
		if bolt.actor.key.begins_with(key):
			bolt.fx.queue_free()
			live.spells.bolts.erase(bolt)
	if live.focused_enemy.get('key','').begins_with(key):
		live.focused_enemy = {}
		live.focus_until = 0
	for field in live.state.keys():
		if field is String and (field.begins_with(key) or field.begins_with('dead/'+key)):
			live.state.erase(field)
	var inv = live.world._inventory
	inv.rewards.erase('crypt_bounty/'+key+'warden')
	inv.mark_dirty()
	live.save()
	return true
