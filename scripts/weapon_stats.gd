extends RefCounted

const Magic = preload("res://scripts/player_magic.gd")

## Direct damage before attributes, gear, skill paths and critical hits.
## Full draw for bows; excludes ongoing spell effects. Zero means no damage stat.
static func base_damage(id:int) -> int:
	if id == 576: return 0 # Mend heals, it never hits a target.
	if Magic.SPELLS.has(id): return Magic.SPELLS[id].power
	match id:
		101,102,103,104,105: return 7 # Pickaxes
		106,107,108,109,110: return 5 + (id - 106) # Wood through Diamond axes
		200,201,202,203,204: return 6 + (id - 200) # Wood through Diamond swords
		205: return 6
		571: return 8
		562,563,564,565,567: return 6
		566: return dagger_damage(0)
		582: return 11 # Rune Blade
		661,663,665,666: return int(Items.prop(id,"weapon").damage)
	return 0

# Scale the whole jab once, not a rounded base plus a rounded bonus.
static func dagger_damage(bonus:int) -> int:
	return roundi((6 + bonus) * .65)
