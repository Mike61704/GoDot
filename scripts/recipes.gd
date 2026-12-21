class_name Recipes
extends RefCounted
## Phase 1 (issue #31): read-only recipe registry. One JSON per recipe in
## res://recipes/ — a data dir PARALLEL to res://items/ (items.gd scans
## items/ only and keys by item id; recipes key by output, and the
## one-file-per-entry convention keeps parallel workers off each other's
## toes). Validation is strict: a bad file logs RECIPES_ERR and is
## SKIPPED, never crash-loaded. RECIPES_LOAD n= prints the shipped count
## at boot — the export smoke asserts that exact line, because "0
## recipes in an exported build" (missing include_filter, 12-19) hides
## from every source-tree test.

static var _list: Array = []
static var _done := false


static func ensure_loaded() -> Array:
	if _done:
		return _list
	_list = _scan()
	_done = true
	print("RECIPES_LOAD n=%d" % _list.size())
	return _list


static func all_recipes() -> Array:
	return ensure_loaded()


# Preserve all_recipes() as the validated hand set. The menu also includes stations.
static func menu_recipes() -> Array:
	return all_recipes() + preload("res://scripts/workshop56.gd").recipes()


static func hand_recipes() -> Array:
	var out: Array = []
	for r in ensure_loaded():
		if String(r.get("station", "hand")) == "hand":
			out.append(r)
	return out


## Display name for any id: lowercase block slug or item json name.
static func _display(id: int) -> String:
	if id >= 1 and id < Blocks.COUNT:
		return String(Blocks.NAMES[id])
	if Items.exists(id):
		return Items.item_name(id)
	return ""


## "" when valid, else the first defect. Shared by _scan and the gate so
## a recipe that loads is a recipe the gate audited (no second standard).
static func error_for(r: Dictionary) -> String:
	if String(r.get("recipe", "")).is_empty():
		return "missing recipe name"
	var out = r.get("output")
	if not (out is Dictionary):
		return "output is not a dictionary"
	var oid := int(out.get("id", -1))
	if _display(oid).is_empty():
		return "output id %d resolves to nothing" % oid
	if String(out.get("label", "")) != _display(oid):
		return "output label '%s' != real name '%s'" % [out.get("label"), _display(oid)]
	if int(out.get("count", 0)) < 1:
		return "output count must be >= 1"
	var ins = r.get("inputs")
	if not (ins is Array) or (ins as Array).is_empty():
		return "inputs must be a non-empty array"
	for inp in (ins as Array):
		if not (inp is Dictionary):
			return "input entry is not a dictionary"
		var d: Dictionary = inp
		if int(d.get("count", 0)) < 1:
			return "input count must be >= 1"
		if d.has("any_of"):
			var opts = d["any_of"]
			if not (opts is Array) or (opts as Array).size() < 2:
				return "any_of needs >= 2 options"
			for o in (opts as Array):
				if not (o is Dictionary):
					return "any_of entry is not a dictionary"
				var oid2 := int(o.get("id", -1))
				if _display(oid2).is_empty():
					return "any_of id %d resolves to nothing" % oid2
				if String(o.get("label", "")) != _display(oid2):
					return "any_of label mismatch id %d" % oid2
		elif d.has("id"):
			var iid := int(d.get("id", -1))
			if _display(iid).is_empty():
				return "input id %d resolves to nothing" % iid
			if String(d.get("label", "")) != _display(iid):
				return "input label '%s' != real name '%s'" % [d.get("label"), _display(iid)]
		else:
			return "input needs id or any_of"
	return ""


# Additional hand-built pieces. Ingredients: planks, stone, iron ore, sand, coal ore.
# All are gathered directly or made without a station. Keep the original file recipes.
const BUILD_COSTS:={
	Blocks.Id.LOG_WALL: [2], Blocks.Id.HEWN_OAK: [2],
	Blocks.Id.TIMBER_FRAME: [1], Blocks.Id.OAK_SHINGLES: [1],
	700:[2],701:[0,2],702:[3],703:[0,3],704:[1],705:[0,1],706:[2],707:[0,2],708:[2],709:[0,2],
	710:[1,1],711:[1],712:[1,1],713:[1],714:[1,1],715:[1],716:[2,1],717:[2],718:[2],719:[2],720:[0,3],
	730:[4,48],731:[0,16],732:[2,0,0,1],733:[2],734:[1,6,0,0,1],735:[1,0,1,1,1],
	500:[4],501:[1,0,4],502:[1,0,1,2],503:[2],504:[4],505:[0,8],506:[0,2,5],507:[6],
	512:[2],513:[3],514:[2],515:[3],516:[5],517:[3],518:[6],519:[4],520:[6],521:[4,0,1],522:[4],523:[2],
	524:[0,0,1,1,1],525:[1,0,0,0,1],526:[3],527:[2],528:[0,1,0,1],529:[0,0,1],530:[0,2,2,0,1],531:[2,0,0,2],
	532:[3,0,1],533:[2,3],534:[5],535:[7],536:[2,6],538:[6,0,1],539:[2],540:[2],548:[0,0,3],549:[1,5,0,0,1],550:[4],551:[0,2],
	586:[0,6],587:[0,4],588:[0,3],589:[0,2],590:[0,2],591:[0,5],592:[0,8],593:[0,0,6],594:[9,0,2],595:[8,0,2],
	596:[0,3,0,2],597:[0,2,0,4],601:[4],602:[2,6],603:[0,4],604:[0,3],605:[0,6],606:[0,4],607:[0,4],608:[0,2],609:[0,1,1],
	610:[7],611:[7],612:[2],613:[3],614:[2,0,1],615:[5,0,2],616:[4,6],617:[3,0,1,1,1],618:[2],619:[4],620:[0,8],621:[7],
	622:[10,0,2],623:[10],624:[2],625:[4],626:[3],627:[3],628:[0,8,2,0,2],629:[4,0,1],630:[3,0,2]}

static func building_recipe(id:int,costs:Array) -> Dictionary:
	var inputs:=[]
	for i in costs.size():
		if not costs[i]: continue
		var mat:int=[Blocks.Id.PLANKS,Blocks.Id.STONE,Blocks.Id.IRON_ORE,Blocks.Id.SAND,Blocks.Id.COAL_ORE][i]
		inputs.append({'id':mat,'count':costs[i],'label':_display(mat)})
	return {'recipe':_display(id).to_snake_case(),'station':'hand','inputs':inputs,'output':{'id':id,'count':1,'label':_display(id)}}

const FAMILY_MATERIALS := [Blocks.Id.PLANKS, Blocks.Id.STONE, Blocks.Id.COBBLESTONE,
	Blocks.Id.STONE_BRICKS, Blocks.Id.SANDSTONE, Blocks.Id.ASHLAR, Blocks.Id.BRICK, Blocks.Id.SMOOTH_STONE]
# Stairs, lower/upper slabs, inside/outside corners, wall, pillar, header, roof, trim.
const FAMILY_COST := [3,1,1,3,3,4,2,2,2,1]
const FAMILY_YIELD := [4,2,2,4,4,4,1,1,2,4]

static func family_recipe(id: int) -> Dictionary:
	var mat: int = FAMILY_MATERIALS[floori((id-1200)/10.0)]
	return {"recipe":"family_%d" % id, "station":"hand",
		"inputs":[{"id":mat,"count":FAMILY_COST[id%10],"label":_display(mat)}],
		"output":{"id":id,"count":FAMILY_YIELD[id%10],"label":_display(id)}}

static func _scan() -> Array:
	var out: Array = []
	var seen := {}
	var dir := DirAccess.open("res://recipes")
	if dir == null:
		print("RECIPES_ERR dir_missing res://recipes")
		return out
	var files: Array[String] = []
	for f in dir.get_files():
		if String(f).ends_with(".json"):
			files.append(String(f))
	files.sort()
	var errs := 0
	for f in files:
		var data = JSON.parse_string(FileAccess.get_file_as_string("res://recipes/" + f))
		if not (data is Dictionary):
			errs += 1
			print("RECIPES_ERR %s bad_json" % f)
			continue
		var r: Dictionary = data
		r["file"] = f
		var e := error_for(r)
		if e != "":
			errs += 1
			print("RECIPES_ERR %s %s" % [f, e])
			continue
		var key := String(r["recipe"])
		if seen.has(key):
			errs += 1
			print("RECIPES_ERR %s duplicate_recipe_name" % f)
			continue
		seen[key] = true
		out.append(r)
	var costs:=BUILD_COSTS.duplicate()
	for pack in preload('res://scripts/frontier_assets.gd').PACKS:
		var rows:Dictionary=pack.catalog()
		for id in rows: costs[id]=rows[id][1]
	for id in costs.keys() + range(1200,1280):
		var extra := family_recipe(id) if id >= 1200 else building_recipe(id,costs[id])
		if seen.has(extra.recipe) or error_for(extra)!='':
			errs+=1
			push_error('Conflicting or invalid construction recipe '+str(id))
			continue
		seen[extra.recipe]=true
		out.append(extra)
	if errs > 0:
		print("RECIPES_ERRORS n=%d" % errs)
	# Keep the starter recipes together and the construction kit directly after them.
	out.sort_custom(func(a, b) -> bool:
		var kit_a := int(a.output.id)>=500
		var kit_b := int(b.output.id)>=500
		if kit_a != kit_b: return kit_b
		return String(a.recipe) < String(b.recipe))
	return out
