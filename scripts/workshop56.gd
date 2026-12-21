extends RefCounted
## Station recipes are separate from the exported hand-craft registry.
const TABLE := 504
const ANVIL := 506
const MARKET := 610
const WELL := 616
const B := Blocks.Id
const Kiln = preload("res://scripts/kiln.gd")
const BATCH := {206:8, 406:3, 543:3, 546:2}
const JOINERY := {
	# Bowstrings, fletching and leathers
	205: {100:3, 311:1}, 206: {100:2, B.GRAVEL:1},
	250: {311:3}, 251: {311:5}, 252: {311:4}, 253: {311:2},
	562: {100:3, B.STONE:1}, 568: {B.PLANKS:4, 311:1},
	572: {311:3, 100:2}, 573: {311:5, 547:2}, 636: {311:3, 547:3, 407:1},
	# Grind, bind and weave
	404: {405:1, 407:1}, 405: {311:1, B.PLANKS:2, 407:1},
	406: {312:1}, 407: {B.FLOWER_RED:2},
	542: {540:1}, 543: {542:1}, 541: {542:2, B.STONE:1},
	544: {B.GRASS_TUFT:4, B.FLOWER_BLUE:1}, 546: {544:2}, 547: {546:3},
	552: {B.LOG:1, 100:2}, 553: {B.PLANKS:2},
	356: {1018:1, 301:1, B.PLANKS:1}, 558: {350:2, 541:1, 358:1, 301:1},
	560: {1060:1, 1062:1, 301:1},
	# Bind turf and foliage, then assemble the mill from separate working parts.
	B.GRASS: {B.DIRT:1, B.GRASS_TUFT:2}, B.LEAF: {B.SAPLING:2, 100:1},
	537: {B.PLANKS:8, B.LOG:2, 302:2}, 633: {B.PLANKS:6, 302:1},
	631: {B.TIMBER_FRAME:8, 547:2, 536:1},
	632: {B.TIMBER_FRAME:8, 536:1, 537:1, 633:1},
	577: {B.GLASS:1, B.FLOWER_RED:3, 357:1}, 578: {B.GLASS:1, B.FLOWER_BLUE:3, 306:1},
	579: {B.GLASS:1, 301:1, B.FLOWER_YELLOW:2},
	# Enchantments: books consume a matching staff as well as gems and a binding.
	574: {100:3, 303:2, 306:2, 301:3}, 575: {100:3, 304:2, 306:2, B.GLASS:3},
	576: {100:3, 305:1, B.SAPLING:3}, 584: {100:2, 303:2, 304:1},
	580: {405:1, 574:1, 304:3, 303:6}, 581: {405:1, 575:1, 304:4, 305:2},
}
const FORGE := {
	304: {B.DIAMOND_ORE:1},
	B.IRON_BLOCK: {302:9}, B.GOLD_BLOCK: {303:9}, B.DIAMOND_BLOCK: {304:9},
	B.OBSIDIAN: {B.STONE:2, B.GLASS:2, 301:2, B.WATER:1},
	# Copper fittings on forged tools; steel backs diamond edges and armor.
	103: {302:3, 309:1, 100:2}, 104: {303:3, 309:1, 100:2}, 105: {304:3, 310:1, 309:1, 100:2},
	108: {302:3, 309:1, 100:2}, 109: {303:3, 309:1, 100:2}, 110: {304:3, 310:1, 309:1, 100:2},
	113: {302:1, 309:1, 100:2}, 114: {303:1, 309:1, 100:2}, 115: {304:1, 310:1, 309:1, 100:2},
	202: {302:2, 309:1, 100:1}, 203: {303:2, 309:1, 100:1}, 204: {304:2, 310:1, 309:1, 100:1},
	254: {302:5}, 255: {302:8}, 256: {302:7}, 257: {302:4},
	258: {303:5}, 259: {303:8}, 260: {303:7}, 261: {303:4},
	262: {304:5, 310:1}, 263: {304:8, 310:1}, 264: {304:7, 310:1}, 265: {304:4, 310:1},
	400: {302:3}, 402: {310:1, B.GRAVEL:1}, 403: {302:4, 306:1},
	554: {302:2, 100:1}, 555: {302:3, 100:3},
	563: {302:4, 100:3}, 564: {310:3, 100:2}, 565: {310:2, 100:2},
	566: {302:1, 311:1}, 567: {302:4, 100:1}, 569: {568:1, 302:2, 407:1},
	570: {302:5, 311:2}, 571: {205:1, 310:2, B.PLANKS:3},
	582: {204:1, 305:2, 306:4, 310:1}, 583: {570:1, 304:2, 305:2, 310:1},
	585: {303:3, 306:2}, 634: {303:2, 306:2}, 635: {303:2, 304:1},
}

# Use a fresh sand/charcoal filter for loose water, or fill an iron bucket directly.
const WELL_COSTS := {B.WATER: {B.SAND:1, 301:1}, 401: {400:1}}
# Barter farm goods at a placed stall; no simulated milk, beehive or shearing drops.
const BARTER := {
	545: {311:1, 542:1}, 556: {543:2}, 557: {542:2, 358:1},
	559: {542:1, 358:1}, 561: {B.GLASS:1, B.FLOWER_YELLOW:3},
}
const STATIONS := {TABLE:JOINERY, ANVIL:FORGE, MARKET:BARTER, WELL:WELL_COSTS}

const GATHER := {
	B.DIRT:"Dig soil or grass blocks.", B.SAND:"Dig sand on a beach.",
	B.LOG:"Chop a tree trunk.", B.SAPLING:"Break leaves for a chance of a sapling.",
	B.GRAVEL:"Dig a gravel bank.", B.COAL_ORE:"Mine coal ore. The block also works for torches.",
	B.IRON_ORE:"Mine iron veins with a pickaxe. Smelt the ore in a Bloomery.",
	B.GOLD_ORE:"Mine gold with a pickaxe at Y 8–56. Smelt the ore in a Bloomery.",
	B.DIAMOND_ORE:"Mine at Y 2–30 with a pickaxe. Cut the ore at a Smithing Anvil.",
	638:"Mine iron veins with a pickaxe. Some drop Copper Ore alongside loose iron.",
}
const HUNT := {305:"witches", 306:"slimes", 311:"cows or deer", 312:"skeletons",
	352:"cows", 354:"pigs", 358:"chickens"}
const TRADE := {300:"blacksmith", 350:"farmer", 357:"farmer"}


static func _source(id: int, kind: String, hint: String) -> Dictionary:
	return {"recipe":"source_%d" % id, "station":kind, "source":hint, "inputs":[],
		"output":{"id":id, "label":Items.item_name(id), "count":1}}

static func sources() -> Array:
	var result := []
	for input in Kiln.PRODUCTS:
		result.append(_source(Kiln.PRODUCTS[input], "kiln",
			"Use a placed furnace: one %s plus separate fuel (wood, coal or charcoal)." % Items.item_name(input).capitalize()))
	for id in [307, 308]:
		var hint := "Buy from a blacksmith or mine iron veins for loose ore." if id == 307 else "Buy from a blacksmith or mine gold ore blocks instead."
		result.append(_source(id, "trade", hint + " Smelt in a Bloomery."))
	for id in [302, 303, 309, 310]:
		var input := Items.item_name(Kiln.METALS.find_key(id)).capitalize()
		var hint := "Bloomery: smelt %s with coal ore, coal or charcoal." % input
		if id == 309: hint += " Goblins also drop ingots."
		if id == 310: hint = "Bloomery: refine 1 Iron Ingot with 1 coal ore, coal or charcoal."
		result.append(_source(id, "bloomery", hint))
	for id in GATHER: result.append(_source(id, "gather", GATHER[id]))
	for id in range(B.GRASS_TUFT, B.FLOWER_ORANGE + 1):
		result.append(_source(id, "gather", "Break the plant in a meadow."))
	for id in HUNT: result.append(_source(id, "hunt", "Hunt %s for this drop." % HUNT[id]))
	for id in TRADE: result.append(_source(id, "trade", "Buy from a %s." % TRADE[id]))

	return result

# The product determines the station, not a nullable field on a copied card.
static func requirement(id: int) -> int:
	for station in STATIONS:
		if STATIONS[station].has(id): return station
	return 0

static func recipes() -> Array:
	var result := []
	for station in STATIONS:
		var catalog: Dictionary = STATIONS[station]
		for id in catalog:
			var inputs := []
			for mat in catalog[id]:
				inputs.append({"id":mat, "label":Items.item_name(mat), "count":catalog[id][mat]})
			var label := Items.item_name(id)
			result.append({"recipe":label.to_snake_case(), "station":Items.item_name(station).to_snake_case(),
				"requires":station, "inputs":inputs, "output":{"id":id, "label":label, "count":BATCH.get(id, 1)}})
	return result

# Use exactly the chest interaction ray: nearest mounted piece before terrain, within four blocks.
static func target(world, inv: PlayerInventory) -> int:
	if not is_instance_valid(world) or world._inventory != inv or not is_instance_valid(world.player):
		return 0
	if not is_instance_valid(world._living) or not is_instance_valid(world._living.decor):
		return 0
	var decor = world._living.decor
	var cam := world.player.get_node_or_null("Camera3D") as Camera3D
	if not cam or not cam.is_inside_tree(): return 0
	var limit: float = WorldRoot.raycast_voxel(cam.global_position, -cam.global_basis.z, 4).get("dist", 4.0)
	# Dismantling also tests scene colliders, e.g. a wall of a generated home.
	var key: String = world._dismantle.aim(decor, cam, limit).get("key", "")
	var record: Array = decor.records.get(key, [])
	if key.is_empty() or record.is_empty() or not STATIONS.has(int(record[0])):
		return 0
	return int(record[0])
