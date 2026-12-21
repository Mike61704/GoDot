extends RefCounted

const PATHS := ['Warrior', 'Ranger', 'Mage']
const TIERS := [2, 4]

# JSON keys are strings. Ignore invalid or premature picks independently.
static func choice(live, tier:int) -> String:
	if tier not in TIERS or live.level < tier: return ''
	var picks = live.state.get('skill_paths')
	if picks is not Dictionary: return ''
	var pick = picks.get(str(tier))
	return pick if pick is String and pick in PATHS else ''

static func select(live, tier:int, path:String) -> bool:
	if live.world._inventory.is_creative() or tier not in TIERS or live.level < tier: return false
	if path not in PATHS or choice(live, tier) == path: return false
	if live.state.get('skill_paths') is not Dictionary: live.state.skill_paths = {}
	live.state.skill_paths[str(tier)] = path
	live.save()
	return true

# Add after attribute and weapon scaling; don't multiply Strength or Intelligence.
static func damage_bonus(live, id:int) -> int:
	var path := choice(live, 2)
	if id in [574,575,576,580,581,584]: return int(path == 'Mage')
	if id in [205,571]: return int(path == 'Ranger')
	return int(path == 'Warrior')

static func physical_resist(live) -> int:
	return 6 if choice(live, 4) == 'Warrior' else 0

static func draw_speed(live) -> float:
	return 1.2 if choice(live, 4) == 'Ranger' else 1.0

static func mana_cost(live, base:int) -> int:
	return maxi(1, base - 5) if base > 0 and choice(live, 4) == 'Mage' else base
