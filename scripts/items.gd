class_name Items
extends RefCounted

## M13l item registry — the superset of "things the player can hold."
##
## Two id spaces share one integer:
##   * blocks: 1 .. Blocks.COUNT-1  (auto-registered from Blocks; placeable voxels)
##   * items:  Items.ITEM_BASE ..   (authored as res://items/<name>.json)
##
## The inventory already stores plain ints, so it holds either kind unchanged.
## Every non-block item is ONE json file + ONE icon png — adding an item never
## edits shared code, which keeps parallel workers off each other's toes.
##
## Item json schema (all keys optional except id/name):
##   { "id": 100, "name": "Stick", "category": "material",
##     "icon": "res://assets/icons/stick.png", "stack": 64,
##     "props": { ... },            # tool:{speed,durability,target} weapon:{damage}
##                                  # armor:{points,slot} placeable:{entity}
##     "model": [ {pos,size,color,tex}, ... ] }   # held-view boxes (local, +Y up)

const ITEM_BASE := 100

static var _loaded := false
static var _meta := {}          # id -> Dictionary (the json, or a synthesized block row)
static var _icon_cache := {}    # id -> Texture2D (or null)

static func _ensure() -> void:
	if _loaded:
		return
	_loaded = true
	# Blocks are items too (category "block"); icon comes from the atlas, not a png.
	for b in range(1, Blocks.COUNT):
		_meta[b] = {
			"id": b, "name": String(Blocks.NAMES[b]), "category": "block",
			"icon": null, "stack": 64, "props": {}, "model": null,
		}
	# Non-block items: every res://items/*.json.
	var dir := DirAccess.open("res://items")
	if dir == null:
		return
	dir.list_dir_begin()
	var f := dir.get_next()
	while f != "":
		if not dir.current_is_dir() and f.ends_with(".json"):
			var fa := FileAccess.open("res://items/" + f, FileAccess.READ)
			if fa != null:
				var d = JSON.parse_string(fa.get_as_text())
				if d is Dictionary and d.has("id"):
					_meta[int(d["id"])] = d
		f = dir.get_next()
	dir.list_dir_end()


static func catalog_ids() -> Array:
	_ensure()
	var ids := _meta.keys()
	ids.sort()
	return ids


static func royal(id: int) -> bool:
	return bool(prop(id, "royal", false))


# Keep the complete registry for equipment, visual audits and old saves.
# Only ordinary goods belong in acquisition menus.
static func common_ids() -> Array:
	return catalog_ids().filter(func(id): return not royal(id))


static func exists(id: int) -> bool:
	_ensure()
	return _meta.has(id)


static func is_block(id: int) -> bool:
	return id > 0 and id < Blocks.COUNT


static func is_item(id: int) -> bool:
	_ensure()
	return _meta.has(id) and id >= ITEM_BASE


static func item_name(id: int) -> String:
	_ensure()
	return String(_meta.get(id, {}).get("name", "?"))


static func category(id: int) -> String:
	_ensure()
	return String(_meta.get(id, {}).get("category", ""))


static func stack_size(id: int) -> int:
	_ensure()
	return int(_meta.get(id, {}).get("stack", 64))


static func props(id: int) -> Dictionary:
	_ensure()
	var p = _meta.get(id, {}).get("props", {})
	return p if p is Dictionary else {}


static func prop(id: int, key: String, dflt = null):
	var p := props(id)
	return p[key] if p.has(key) else dflt


static func model(id: int):
	_ensure()
	return _meta.get(id, {}).get("model", null)


# Icon for a non-block item (null for blocks — those use the atlas tile).
static func icon(id: int) -> Texture2D:
	_ensure()
	if _icon_cache.has(id):
		return _icon_cache[id]
	var tex: Texture2D = null
	var path = String(_meta.get(id, {}).get("icon", ""))
	if path != "" and ResourceLoader.exists(path):
		tex = load(path)
	_icon_cache[id] = tex
	return tex


# M13l-G (t_897290ff): the entity a "placeable" item spawns when RMB places it
# ("" = not an entity placer). Data-driven so no script hardcodes an item id:
# the torch rig + world_root placement both key on place_entity(id) == "torch".
static func place_entity(id: int) -> String:
	_ensure()
	var p: Variant = _meta.get(id, {}).get("props", null)
	if not (p is Dictionary):
		return ""
	var pl: Variant = (p as Dictionary).get("place", null)
	if not (pl is Dictionary):
		return ""
	return String((pl as Dictionary).get("entity", ""))


# Reverse lookup: item id whose props.place.entity == ename (-1 if none).
static func find_entity(ename: String) -> int:
	_ensure()
	for k in _meta:
		if place_entity(int(k)) == ename:
			return int(k)
	return -1


## Matching tools get diminishing returns; swapping tools only changes future work.
static func mining_seconds(block: int, held: int) -> float:
	var base := Blocks.break_time(block)
	var affinity := Blocks.required_tool(block)
	if base <= 0 or affinity.is_empty() or not is_item(held) or category(held) != "tool":
		return base
	var tool: Dictionary = prop(held, "tool", {})
	if tool.get("target", "") != affinity:
		return base
	var speed := maxf(1.0, float(tool.get("speed", 1.0)))

	var rate := 1.0 + .42 * (speed - 1.0)
	# Keep soft blocks readable without tying fast shovels at a fixed minimum.
	return maxf(.5 / sqrt(rate), base / rate)
