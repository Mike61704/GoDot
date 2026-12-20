extends RefCounted
## UI-only ordering. Keep tools on the first page of All, without changing Recipes.
const FIRST := [Blocks.Id.PLANKS, 100, 505, 116, 500, 504, 102, 508]
const SHELTER := [Blocks.Id.PLANKS, 100, 505, 116, 500, 504, 508, 510, 514, 507, 516, 502, 598,
	Blocks.Id.LOG_WALL, Blocks.Id.HEWN_OAK, Blocks.Id.TIMBER_FRAME, Blocks.Id.OAK_SHINGLES]
const TABS := ["shelter", "building", "structures", "furniture", "decorations", "workshop", "outdoors"]
const Fittings = preload("res://scripts/furnishings.gd")
const LIGHTS := [116, 524, 525, 530, 617, 735, 897, 935, 992]

# Each building piece has one home. Shelter is a shortcut across those sections.
static func section(id: int) -> String:
	if id > 0 and id < Blocks.COUNT:
		return "structures"
	if id in LIGHTS:
		return "decorations"
	if id not in Fittings.IDS:
		return ""
	if id >= 1000 and id not in [1133, 1156]:
		return "outdoors"
	if id in [507, 615, 734, 900, 901, 919, 920, 922, 931, 932, 934, 936, 958, 959, 969, 980, 982, 988, 991, 1133, 1156] \
			or (id >= 516 and id <= 523) or (id >= 940 and id <= 948):
		return "furniture"
	if (id >= 504 and id <= 506) or (id >= 531 and id <= 536) or (id >= 548 and id <= 551) \
			or (id >= 628 and id <= 630) or (id >= 960 and id <= 979) or id in [904, 905, 987]:
		return "workshop"
	if (id >= 610 and id <= 627) or id in [538, 539, 540]:
		return "outdoors"
	if id >= 900 or id in [526, 527, 528, 529, 608, 609, 732, 733]:
		return "decorations"
	return "structures"

static func ordered() -> Array:
	var front := {}
	var rest := []
	for recipe in Recipes.all_recipes():
		var id := int(recipe.output.id)
		if id in FIRST and not front.has(id):
			front[id] = recipe
		else:
			rest.append(recipe)
	var result := []
	for id in FIRST:
		if front.has(id):
			result.append(front[id])
	return result + rest

static func label(output: Dictionary) -> String:
	if int(output.id) == Blocks.Id.PLANKS:
		return "Oak Planks"
	if int(output.id) < Blocks.COUNT:
		return String(output.label).capitalize()
	return String(output.label)

static func keywords(recipe: Dictionary) -> String:
	var id := int(recipe.output.id)
	var words := label(recipe.output) + " " + String(recipe.recipe) + " " + section(id)
	if id == Blocks.Id.PLANKS:
		words += " logs wood wooden building blocks walls floors"
	elif id < Blocks.COUNT:
		words += " building blocks"
	elif id == 504:
		words += " workbench work bench"
	elif id == 505:
		words += " stone furnace charcoal wood fuel cook food"
	elif id in LIGHTS:
		words += " lighting"
	return words.to_lower()

static func includes(tab: String, recipe: Dictionary) -> bool:
	var id := int(recipe.output.id)
	if tab == "shelter":
		return id in SHELTER
	if tab == "building":
		return id in Fittings.IDS or (id > 0 and id < Blocks.COUNT)
	if tab in TABS:
		return tab == section(id)
	return tab == String(recipe.get("station", "hand"))