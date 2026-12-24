extends SceneTree
## Rebuild with -- --write-audit. Without it, fail on a stale or absent catalog.
const PATH := "res://docs/CRAFT_AUDIT_513.json"
const Group = preload("res://scripts/craft_groups.gd")
const Workshop = preload("res://scripts/workshop56.gd")
const Props = preload("res://scripts/prop_use.gd")
const Store = preload("res://scripts/chest_store.gd")
const Kiln = preload("res://scripts/kiln.gd")
const Meals = preload("res://scripts/sustenance.gd")
const Mechanism = preload("res://scripts/build_mechanisms.gd")
const Fire = preload("res://scripts/open_flames.gd")
const Candles = preload("res://scripts/candle_fx.gd")
var inv := PlayerInventory.new()
var panel := CraftPanel.new()
var errors := []

func _initialize() -> void:
	SettingsStore.current()["keys/interact"] = KEY_F
	panel._touch = false
	inv.ensure_ready()
	var rows := {}
	for r in Group.ordered():
		var id := int(r.output.id)
		if rows.has(id): errors.append("duplicate output %s" % id)
		rows[id] = r
	var ids := Items.common_ids()
	for id in Items.catalog_ids():
		if Items.royal(id) and rows.has(id): errors.append("writ in workshop %d" % id)
	if not rows.has_all(ids) or rows.size() != ids.size(): errors.append("catalog mismatch")
	var available := _reachable(rows, true)
	var independent := _reachable(rows, false)
	if not independent.has_all([312,644,625,626,627]): errors.append("stable or wolf gear gated by trade")
	var functions := {}
	var stations := {}
	var entries := PackedStringArray()
	var craftable := 0
	for id in ids:
		if not rows.has(id): continue
		var r: Dictionary = rows[id]
		var craft := not r.has("source")
		var use := panel._recipe_benefit(id).replace("\n", " • ")
		var role := _role(id)
		if not available.has(id) or role == "": errors.append("unreachable or unknown %d" % id)
		if not Items.is_block(id) and not Items.icon(id): errors.append("no icon %d" % id)
		if craft:
			craftable += 1
			functions[role] = functions.get(role, 0) + 1
			if use.is_empty() or Recipes.error_for(r) != "": errors.append("bad recipe or benefit %d" % id)
		stations[r.station] = stations.get(r.station, 0) + 1
		var entry := {"id":id, "name":Group.label(r.output), "station":r.station, "craft":craft,
			"function":role, "use":use, "without_trade":independent.has(id)}
		if craft:
			entry.yield_count = int(r.output.count)
			entry.inputs = []
			for cost in r.inputs:
				entry.inputs.append({"count":int(cost.count), "ids":_options(cost)})
			if r.has("requires"): entry.requires = r.requires
		else:
			entry.source = r.source
			if use.is_empty(): entry.use = _source_use(id, rows)
			if entry.use.is_empty(): errors.append("missing source use %d" % id)
		if id in Props.JOBS: entry.exchange = Props.JOBS[id]
		entries.append(JSON.stringify(entry))
	inv.free()
	panel.free()
	var body := "[\n" + ",\n".join(entries) + "\n]\n"
	if errors.is_empty() and "--write-audit" in OS.get_cmdline_user_args():
		var file := FileAccess.open(PATH, FileAccess.WRITE)
		if file:
			file.store_string(body)
			file.close()
	if not FileAccess.file_exists(PATH) or FileAccess.get_file_as_string(PATH).replace("\r\n", "\n") != body:
		errors.append("missing or stale " + PATH)
	if errors:
		printerr("CRAFT_AUDIT_FAIL ", errors)
		quit(1)
		return
	print("CRAFT_AUDIT_OK catalog=",entries.size()," craft=",craftable," reachable=",available.size()," without_trade=",independent.size())
	print("STATIONS ", stations, " FUNCTIONS ", functions)
	quit()

func _options(cost: Dictionary) -> Array:
	return cost.get("any_of", [cost]).map(func(o): return int(o.id))

# A source card is not a recipe. Processing needs the built station AND separate fuel.
func _reachable(rows: Dictionary, trade: bool) -> Dictionary:
	var known := {}
	for id in rows:
		var station: String = rows[id].station
		if station in ["gather", "hunt"] or (trade and station == "trade"): known[id] = true
	var last := -1
	while last != known.size():
		last = known.size()
		for batch in [[505,Kiln.PRODUCTS,Kiln.FUELS], [637,Kiln.METALS,Kiln.METAL_FUELS]]:
			if not known.has(batch[0]) or not batch[2].any(func(x): return known.has(x)): continue
			for input in batch[1]:
				if known.has(input): known[batch[1][input]] = true
		for id in rows:
			var r: Dictionary = rows[id]
			if known.has(id) or r.has("source"): continue
			if r.has("requires") and not known.has(r.requires): continue
			if r.inputs.all(func(c): return _options(c).any(func(x): return known.has(x))): known[id] = true
	return known

func _source_use(id: int, rows: Dictionary) -> String:
	if id in Kiln.FUELS or id in Kiln.METAL_FUELS: return "Fuel for processing."
	if id in Kiln.PRODUCTS: return "Fire into " + Items.item_name(Kiln.PRODUCTS[id]) + "."
	if id in Kiln.METALS: return "Smelt into " + Items.item_name(Kiln.METALS[id]) + "."
	if not Items.prop(id, "food", {}).is_empty(): return "Eat to restore hunger."
	for r in rows.values():
		if r.inputs.any(func(cost): return id in _options(cost)):
			return "Ingredient for " + Group.label(r.output) + "."
	if Items.is_block(id): return "Place as terrain or garden decoration."
	return ""

# Primary role only. Keep real station recipes separate from menu shortcuts and scenery.
func _role(id: int) -> String:
	if id in [Blocks.Id.COAL_ORE,Blocks.Id.IRON_ORE,Blocks.Id.GOLD_ORE,Blocks.Id.DIAMOND_ORE]: return "ore block"
	if Items.is_block(id): return "terrain" if id <= Blocks.PLANT_MAX or id == Blocks.Id.GRAVEL else "building block"
	if id in Props.JOBS: return "stable exchange"
	if id in Store.IDS: return "storage"
	if id in Mechanism.IDS: return "moving mechanism"
	if id in Workshop.STATIONS or id in [505,637,548,549,628,734]: return "station"
	if id in [531,532,533,534,535,536,550,551]: return "craft shortcut"
	if id in [516,940,1152]: return "sleep and home"
	if id in [624,640,641,642,643]: return "travel"
	if id in [312,644]: return "wolf care"
	if id in [116,524,525,530,617,735]: return "light"
	if id in Group.Fittings.IDS:
		if id in Fire.FIRES or id in Candles.CENTRES or id in [603,992,1115]: return "animated scenery"
		if id in [539,540,1018,1060,1062]: return "placeable ingredient"
		if id in [514,621,730,731,1175] or Group.section(id) in Group.STRUCTURES: return "construction"
		return "scenery"
	if id in [402,403,404,406,545,552,553,554,555,572,573,579,631,632]: return "held prop"
	if id in [400,401]: return "water handling"
	if id in [205,206,571]: return "archery"
	if id >= 101 and id <= 115: return "gathering tool"
	if id in preload("res://scripts/player_magic.gd").SPELLS: return "spell"
	if id in Meals.MEALS or id in Meals.POTIONS or not Items.prop(id, "food", {}).is_empty(): return "consumable"
	var slot := inv.gear_slot(id)
	if slot != "": return "melee" if slot == "weapon" else "wearable"
	if id in [100,300,301,302,303,304,305,306,307,308,309,310,311,313,358,405,407,537,541,542,543,544,546,547,633,638]: return "material"
	return ""
