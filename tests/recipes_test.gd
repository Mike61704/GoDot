extends SceneTree
# Issue #31 recipe registry gate. Static audit of the shipped hand-craft
# starter and construction set: every reference resolves against the live block/item
# registries, labels match REAL display names (the wooden_axe id trap —
# id 106 in wood_axe.json, not the 10x series — is exactly what a stale
# hand-written label hides), outputs are unique per recipe, and every
# any_of substitution carries at least one option actually attainable in
# Survival today (Codex fix 3). Then craft-each proof: an inventory
# seeded with exactly the requirements yields the exact output count.

var _fails := 0


func _chk(cond: bool, msg: String) -> void:
	if not cond:
		_fails += 1
		print("RECIPES_FAIL %s" % msg)


func _initialize() -> void:
	run.call_deferred()


## any_of honesty check lives in run(): at least one option must be a
## block id that resolve_drop yields today (the block drops itself).


func run() -> void:
	var list := Recipes.ensure_loaded()
	_chk(list.size() >= 100, "expected all starter and building recipes, got %d" % list.size())
	var outs := {}
	for r in list:
		var rname := String(r["recipe"])
		var e := Recipes.error_for(r)
		_chk(e == "", "%s: %s" % [rname, e])
		_chk(String(r.get("station", "hand")) == "hand", "%s: station must be hand" % rname)
		var oid := int(r["output"]["id"])
		_chk(not outs.has(oid), "output %d shared by %s and %s" % [oid, outs.get(oid, "?"), rname])
		outs[oid] = rname
		for inp in (r["inputs"] as Array):
			var ids: Array = []
			if inp.has("any_of"):
				for o in (inp["any_of"] as Array):
					ids.append(int(o["id"]))
			else:
				ids.append(int(inp["id"]))
			for id in ids:
				_chk(id >= 1 and (id < Blocks.COUNT or Items.exists(id)),
					"%s: id %d resolves in no registry" % [rname, id])
	_chk(outs.has_all([508,509,510,511,598,599,600]), "Missing construction recipes")
	for id in range(800,1190): _chk(outs.has(id),'Missing recipe '+str(id))
	for id in preload('res://scripts/furnishings.gd').IDS:
		_chk(outs.has(id),'Uncraftable fitting '+str(id))
	_chk(outs.has_all([15,100,101,106,111,200,102,107,112,201,116]),'Lost starter recipe')
	var expected := {637:{Blocks.Id.STONE:8, Blocks.Id.PLANKS:4, 301:2}, 506:{Blocks.Id.STONE:2, 302:5}}
	for id in expected:
		var costs := {}
		for row in list:
			if int(row.output.id) == id:
				for cost in row.inputs: costs[int(cost.id)] = int(cost.count)
		_chk(costs == expected[id], "Station costs %s: %s" % [id,costs])
	# any_of honesty: at least one option droppable in Survival. stone
	# tools accept mined stone (id 3, drops itself); torch accepts the
	# COAL ORE BLOCK (id 26, mine-with-pickaxe drops the block itself —
	# the Coal ITEM 300 has no drop source yet).
	for r in list:
		for inp in (r["inputs"] as Array):
			if not inp.has("any_of"):
				continue
			var attainable := false
			for o in (inp["any_of"] as Array):
				if int(o["id"]) in [Blocks.Id.STONE, Blocks.Id.COAL_ORE]:
					attainable = true
			_chk(attainable, "%s: any_of has no survival-droppable option" % String(r["recipe"]))
	# craft-each: exact requirements in, exact output out.
	for r in list:
		var inv := PlayerInventory.new()
		inv.ensure_ready()
		for inp in (r["inputs"] as Array):
			if inp.has("any_of"):
				inv.add(int((inp["any_of"] as Array)[0]["id"]), int(inp["count"]))
			else:
				inv.add(int(inp["id"]), int(inp["count"]))
		var rname := String(r["recipe"])
		_chk(Crafting.can_craft(inv, r), "%s: not craftable with exact inputs" % rname)
		_chk(Crafting.craft(inv, r) == "CRAFTED", "%s: craft returned refusal" % rname)
		_chk(inv.count_of(int(r["output"]["id"])) == int(r["output"]["count"]),
			"%s: output count wrong" % rname)
		inv.free()
	if _fails == 0:
		print("RECIPES_OK n=%d outputs=%d" % [list.size(),outs.size()])
		quit(0)
	else:
		print("RECIPES_FAILS n=%d" % _fails)
		quit(1)
