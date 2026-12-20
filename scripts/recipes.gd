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
	if errs > 0:
		print("RECIPES_ERRORS n=%d" % errs)
	# Keep the starter recipes together and the construction kit directly after them.
	out.sort_custom(func(a, b) -> bool:
		var kit_a := Items.category(int(a.output.id)) in ['fitting','castle']
		var kit_b := Items.category(int(b.output.id)) in ['fitting','castle']
		if kit_a != kit_b: return kit_b
		return String(a.recipe) < String(b.recipe))
	return out
