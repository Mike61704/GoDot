extends RefCounted
## UI-only ordering. Keep tools on the first page of All, without changing Recipes.
const FIRST := [Blocks.Id.PLANKS, 100, 505, 116, 500, 504, 102, 508, 525, 518]
const SHELTER := [Blocks.Id.PLANKS, 100, 505, 116, 500, 504, 508, 525, 518, 510, 514, 507, 516, 502, 598,
	Blocks.Id.LOG_WALL, Blocks.Id.HEWN_OAK, Blocks.Id.TIMBER_FRAME, Blocks.Id.OAK_SHINGLES]
const TABS := {
	"shelter": "Shelter", "blocks": "Building Blocks", "stairs": "Stairs & Slabs",
	"roofing": "Roofing", "walls": "Walls & Foundations", "doors": "Doors & Windows",
	"furniture": "Furniture", "lighting": "Lighting", "decorations": "Decorations",
	"workshop": "Workshop", "outdoors": "Outdoors", "building": "Building",
	"structures": "Structures", "gear": "Gear", "sources": "Sources", "hand": "Hand", "all": "All",
}
const STRUCTURES := ["blocks", "stairs", "roofing", "walls", "doors"]
const Fittings = preload("res://scripts/furnishings.gd")
const LIGHTS := [116, 524, 525, 530, 617, 735, 897, 935, 992]

# Each building piece has one home. Shelter is a shortcut across those sections.
static func section(id: int) -> String:
	if id > 0 and id < Blocks.COUNT:
		return "blocks"
	if id >= 1200 and id < 1280:
		match id % 10:
			0, 1, 2, 3, 4: return "stairs"
			5, 6, 7: return "walls"
			_: return "roofing"
	if id in LIGHTS:
		return "lighting"
	if (id >= 101 and id <= 115) or (id >= 200 and id <= 206) or (id >= 250 and id <= 265) \
			or (id >= 562 and id <= 585) or (id >= 634 and id <= 636) or id in [554,555]:
		return "gear"
	if id >= 640 and id <= 644:
		return "outdoors"
	if id not in Fittings.IDS:
		return ""
	if id >= 1000 and id not in [1133, 1156]:
		return "outdoors"
	if id in [507, 615, 734, 900, 901, 919, 920, 922, 931, 932, 934, 936, 958, 959, 969, 980, 982, 988, 991, 1133, 1156] \
			or (id >= 516 and id <= 523) or (id >= 940 and id <= 948):
		return "furniture"
	if (id >= 504 and id <= 506) or (id >= 531 and id <= 536) or (id >= 548 and id <= 551) \
			or (id >= 628 and id <= 630) or (id >= 960 and id <= 979) or id in [637, 639, 904, 905, 987]:
		return "workshop"
	if (id >= 610 and id <= 627) or id in [538, 539, 540]:
		return "outdoors"
	if id >= 900 or id in [526, 527, 528, 529, 608, 609, 732, 733]:
		return "decorations"
	if (id >= 508 and id <= 511) or (id >= 700 and id <= 705) or (id >= 800 and id <= 811) or id in [514, 604, 605, 731]:
		return "stairs"
	if id == 721 or (id >= 598 and id <= 603) or (id >= 710 and id <= 719) or (id >= 824 and id <= 843) \
			or (id >= 876 and id <= 879) or id >= 892:
		return "roofing"
	if id in [500, 501, 502, 503, 513, 515, 587, 593, 595, 596, 597, 720] or (id >= 866 and id <= 875):
		return "doors"
	return "walls"

static func ordered() -> Array:
	var front := {}
	var rest := []
	var stations := []
	for recipe in Recipes.menu_recipes():
		var id := int(recipe.output.id)
		if id in FIRST and not front.has(id):
			front[id] = recipe
		elif recipe.has("requires"):
			stations.append(recipe)
		else:
			rest.append(recipe)
	var result := []
	for id in FIRST:
		if front.has(id):
			result.append(front[id])
	# List smelting before forged products so "steel" opens the ingot guide,
	# not Flint and Steel. Keep the starter page and other source cards in place.
	var smelting := []
	var sources := []
	for source in preload("res://scripts/workshop56.gd").sources():
		if source.station == "bloomery": smelting.append(source)
		else: sources.append(source)
	return result + rest + smelting + stations + sources

static func label(output: Dictionary) -> String:
	if int(output.id) == Blocks.Id.PLANKS:
		return "Oak Planks"
	if int(output.id) < Blocks.COUNT:
		return String(output.label).capitalize()
	return String(output.label)

const TRAVEL := {
	312: "wolf tame companion skeleton",
	624: "horse stable tie tether hitch",
	625: "horse stable bucket water",
	626: "horse stable feed fodder bale",
	627: "horse stable leather saddle",
	640: "horse leather ride riding mount",
	641: "horse rope tame capture",
	642: "horse fodder speed riding",
	643: "boat row boat water river oars",
	644: "wolf armour companion pet barding protection",
}

static func keywords(recipe: Dictionary) -> String:
	var id := int(recipe.output.id)
	var group := section(id)
	var words := label(recipe.output) + " " + String(recipe.recipe) + " " + group
	if recipe.has("source"):
		words += " " + recipe.station + (" furnace" if recipe.station == "kiln" else "")
	if recipe.has("requires"):
		words += " " + Items.item_name(recipe.requires)
	if id in [574,580]: words += " fire magic spell"
	if id in [575,581]: words += " ice magic spell"
	if recipe.get("station") == "bloomery": words += " smelt smelting metal refine"
	if id in [Blocks.Id.IRON_ORE, Blocks.Id.GOLD_ORE, Blocks.Id.DIAMOND_ORE, 638]: words += " mine mining vein"
	if id in TRAVEL: words += " travel " + TRAVEL[id]
	if id in [516,940,945,1152,507,615]: words += " home spawn respawn"
	if id in [945,507,615]: words += " footlocker foot locker"
	if id == 721: words += " regular slate eaves plain slate eaves slate eves roof overhang"
	if id == 525: words += " wall candles sconce table light shelter"
	if id == 518: words += " dining regular table wooden table candle tabletop"
	if id == 524: words += " mining hip belt lamp cave automatic"
	if id == 639: words += " mining ore cart storage chest"
	if id == 637: words += " metal smelter smelting forge"
	if id == 206: words += " arrows ammunition"
	if group in STRUCTURES:
		words += " building structures"
	if group == "walls":
		words += " foundations"
	if id == Blocks.Id.PLANKS:
		words += " logs wood wooden building blocks walls floors"
	elif id < Blocks.COUNT:
		words += " building blocks"
	elif id == 504:
		words += " workbench work bench"
	elif id == 505:
		words += " stone furnace charcoal wood fuel cook food"

	return words.to_lower()

static func includes(tab: String, recipe: Dictionary) -> bool:
	var id := int(recipe.output.id)
	if tab == "all": return true
	if tab == "sources": return recipe.has("source")
	if tab == "shelter":
		return id in SHELTER
	if tab == "building":
		return id in Fittings.IDS or (id > 0 and id < Blocks.COUNT)
	if tab == "structures":
		return section(id) in STRUCTURES
	if tab in TABS and tab != "hand":
		return tab == section(id)
	return tab == String(recipe.get("station", "hand"))
