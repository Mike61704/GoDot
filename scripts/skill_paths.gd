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
	if base <= 0: return base
	var saving:int = live.world._inventory.mana_saving()
	if choice(live, 4) == 'Mage': saving += 5
	return maxi(1, base - saving)

# Only ranks persist. Old worlds earn the same budget as new ones, without
# a migration or a second XP counter. Purchases are permanent; paths aren't.
const TALENTS := {
	'double_jump': {'title':'Double Jump', 'cost':3, 'limit':1, 'hint':'Press Jump again in midair.'},
	'stride': {'title':'Long Stride', 'cost':1, 'limit':2, 'hint':'+10% sprint speed per rank.'},
	'efficiency': {'title':'Efficiency', 'cost':1, 'limit':3, 'hint':'+15% pickaxe speed per rank.'},
	'fieldwork': {'title':'Fieldwork', 'cost':2, 'limit':1, 'hint':'+30% axe and shovel speed.'},
	'hardy': {'title':'Hardy', 'cost':1, 'limit':2, 'hint':'+2 max HP per rank.'},
	'reservoir': {'title':'Reservoir', 'cost':1, 'limit':2, 'hint':'+10 max mana per rank.'},
	'second_wind': {'title':'Second Wind', 'cost':1, 'limit':1, 'hint':'+25% stamina recovery.'},
}

static func ranks(live) -> Dictionary:
	var saved = live.state.get('talents')
	var valid := {}
	if saved is not Dictionary: return valid
	var budget:int = live.level - 1
	for key in TALENTS:
		var n = saved.get(key)
		if not (n is int or n is float): continue
		if not (n >= 1 and n <= TALENTS[key].limit and n == int(n)): continue
		var cost:int = int(n) * TALENTS[key].cost
		if cost <= budget:
			valid[key] = int(n)
			budget -= cost
	return valid

static func rank(live, key:String) -> int:
	return ranks(live).get(key,0)

static func available(live) -> int:
	var owned := ranks(live)
	var left:int = live.level - 1
	for key in owned: left -= TALENTS[key].cost * owned[key]
	return maxi(0,left)

static func can_buy(live, key:String) -> bool:
	if live.world._inventory.is_creative() or not TALENTS.has(key): return false
	return rank(live,key) < TALENTS[key].limit and available(live) >= TALENTS[key].cost

static func buy(live, key:String) -> bool:
	if not can_buy(live,key): return false
	var owned := ranks(live)
	owned[key] = owned.get(key,0) + 1
	live.state.talents = owned
	live.save()
	return true

# Use the same affinity as Items.mining_seconds. Never reward a wrong tool.
static func mining_rate(live, tool_id:int, block_id:int) -> float:
	if live == null or live.world._inventory.is_creative(): return 1.0
	if not Items.is_item(tool_id) or Items.category(tool_id) != 'tool': return 1.0
	var affinity := Blocks.required_tool(block_id)
	var tool:Dictionary = Items.prop(tool_id,'tool',{})
	if tool.get('target','') != affinity: return 1.0
	if affinity == 'pickaxe': return 1.0 + .15 * rank(live,'efficiency')
	if affinity in ['axe','shovel']: return 1.0 + .30 * rank(live,'fieldwork')
	return 1.0
