extends SceneTree
# Issue #31 crafting transaction gate. This is where the "hand-crafting
# cannot corrupt a save" guarantee lives: success is exact, EVERY
# refusal leaves every slot byte-for-byte identical (total-matching is
# not enough — a shuffle that keeps counts but moves stacks between
# slots would pass a totals check and still fail Mike on next load),
# stacking follows the real MAX_STACK=64 implementation (item JSON
# "stack" metadata is decorative — verified 12-19), any_of substitution
# consumes concrete droppable blocks, Creative never decrements, and
# repeated crafts with enough materials fire EXACTLY once per click
# (Codex fix 7: short-supply refusal alone proves nothing).

var _fails := 0


func _chk(cond: bool, msg: String) -> void:
	if not cond:
		_fails += 1
		print("CRAFT_FAIL %s" % msg)


func _initialize() -> void:
	run.call_deferred()


func _eq(a: Array[Dictionary], b: Array[Dictionary]) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if a[i] != b[i]:   # Dictionary == is deep value equality
			return false
	return true


func _inv_with(pairs: Array) -> PlayerInventory:
	var inv := PlayerInventory.new()
	inv.ensure_ready()
	for p in pairs:
		var got := inv.add(int(p[0]), int(p[1]))
		if got != int(p[1]):
			print("CRAFT_FAIL seed %d of id %d -> %d" % [p[1], p[0], got])
			_fails += 1
	return inv


func run() -> void:
	var R := {}
	for r in Recipes.hand_recipes():
		R[String(r["recipe"])] = r
	_chk(R.size() == Recipes.all_recipes().size() and R.size()>=100, "registry handed %d recipes" % R.size())
	if R.size()<100:
		print("CRAFT_FAILS n=%d" % _fails); quit(1); return

	# 1. exact success accounting: 10 logs, 3 plank crafts => 7 logs, 12 planks.
	var inv := _inv_with([[Blocks.Id.LOG, 10]])
	for i in 3:
		_chk(Crafting.craft(inv, R["planks"]) == "CRAFTED", "1.%d refused" % i)
	_chk(inv.count_of(Blocks.Id.LOG) == 7, "1 logs=%d want 7" % inv.count_of(Blocks.Id.LOG))
	_chk(inv.count_of(Blocks.Id.PLANKS) == 12, "1 planks=%d want 12" % inv.count_of(Blocks.Id.PLANKS))
	inv.free()

	# 2. insufficient-materials refusal: empty pack, slots identical.
	inv = _inv_with([])
	var before := inv.snapshot_slots()
	_chk(Crafting.craft(inv, R["stone_pickaxe"]) == "REFUSED_INPUT", "2 want REFUSED_INPUT")
	_chk(_eq(before, inv.snapshot_slots()), "2 refused craft mutated slots")
	inv.free()

	# 3. NO_SPACE refusal: a 63-log stack (consuming 1 leaves it
	# OCCUPIED, so no slot opens) plus 39 full plank stacks = every one
	# of 40 slots at capacity. Correct order matters: craft consumes
	# BEFORE inserting, so only a non-emptying input exposes NO_SPACE.
	inv = _inv_with([[Blocks.Id.LOG, 63]])
	_chk(inv.add(Blocks.Id.PLANKS, 64 * 39) == 64 * 39, "3 fill")
	before = inv.snapshot_slots()
	_chk(Crafting.can_craft(inv, R["planks"]), "3 can_craft should be true")
	_chk(Crafting.craft(inv, R["planks"]) == "NO_SPACE", "3 want NO_SPACE")
	_chk(_eq(before, inv.snapshot_slots()), "3 NO_SPACE did not restore exact slots")
	# 3b. and the boundary: freeing FOUR plank slots (output is x4)
	# opens exactly enough room — same craft now succeeds, proving the
	# refusal was capacity, not a stuck guard.
	_chk(inv.remove(Blocks.Id.PLANKS, 4), "3b free")
	_chk(Crafting.craft(inv, R["planks"]) == "CRAFTED", "3b want CRAFTED after freeing space")
	inv.free()

	# 4. MAX_STACK merge (real stacking): 63 planks + 1 log => 64|3 split.
	inv = _inv_with([[Blocks.Id.PLANKS, 63], [Blocks.Id.LOG, 1]])
	_chk(Crafting.craft(inv, R["planks"]) == "CRAFTED", "4 craft")
	_chk(inv.count_of(Blocks.Id.PLANKS) == 67, "4 planks=%d want 67" % inv.count_of(Blocks.Id.PLANKS))
	inv.free()

	# 5. any_of substitution through a real drop: COAL ORE BLOCK feeds torch.
	inv = _inv_with([[Blocks.Id.COAL_ORE, 1], [100, 2]])
	_chk(Crafting.craft(inv, R["torch"]) == "CRAFTED", "5 torch via ore block")
	_chk(inv.count_of(Blocks.Id.COAL_ORE) == 0, "5 ore not consumed")
	_chk(inv.count_of(116) == 4, "5 torch x4 missing")
	inv.free()

	# 5b. MIXED any_of sources pay a material class (Qwen critic 12-18):
	# 2 stone + 1 cobblestone == the x3 stone line; can_craft and the
	# click must agree (no false "Ready" that refuses on press).
	inv = _inv_with([[Blocks.Id.STONE, 2], [Blocks.Id.COBBLESTONE, 1], [100, 2]])
	_chk(Crafting.can_craft(inv, R["stone_pickaxe"]), "5b mixed sum not Ready")
	_chk(Crafting.craft(inv, R["stone_pickaxe"]) == "CRAFTED", "5b mixed refused")
	_chk(inv.count_of(Blocks.Id.STONE) == 0 and inv.count_of(Blocks.Id.COBBLESTONE) == 0,
		"5b mixed consumption wrong")
	_chk(inv.count_of(102) == 1, "5b pickaxe missing")
	inv.free()

	# 6. Creative: output granted, zero consumed.
	inv = _inv_with([])
	inv.set_creative(true)
	_chk(Crafting.craft(inv, R["stone_pickaxe"]) == "CRAFTED", "6 creative craft")
	_chk(inv.count_of(102) == 1, "6 pickaxe missing")
	_chk(inv.count_of(Blocks.Id.STONE) == 0 and inv.count_of(100) == 0, "6 creative decremented")
	inv.free()

	# 7. rapid repeated crafts with enough materials: exactly one craft
	# per call, and the (N+1)th is the FIRST refusal (proves crafts are
	# not double-firing AND not deduped away).
	inv = _inv_with([[Blocks.Id.LOG, 4]])
	for i in 4:
		_chk(Crafting.craft(inv, R["planks"]) == "CRAFTED", "7.%d craft" % i)
		_chk(inv.count_of(Blocks.Id.PLANKS) == 4 * (i + 1), "7.%d planks=%d" % [i, inv.count_of(Blocks.Id.PLANKS)])
	_chk(Crafting.craft(inv, R["planks"]) == "REFUSED_INPUT", "7.5 5th craft ran")
	_chk(inv.count_of(Blocks.Id.LOG) == 0, "7 logs=%d want 0" % inv.count_of(Blocks.Id.LOG))
	inv.free()

	# 8. full Survival chain from starter loot: 10 logs + 12 stone +
	# 1 coal ore block => the original 11 recipes craftable in a
	# legal order (planks->sticks->wood tools->stone tools->torch), no
	# Creative grants anywhere (Codex fix 3 end-to-end proof).
	inv = _inv_with([[Blocks.Id.LOG, 10], [Blocks.Id.STONE, 12], [Blocks.Id.COAL_ORE, 1]])
	for i in 7:
		_chk(Crafting.craft(inv, R["planks"]) == "CRAFTED", "8 planks %d" % i)
	for i in 4:
		_chk(Crafting.craft(inv, R["stick"]) == "CRAFTED", "8 sticks %d" % i)
	for nm in ["wooden_pickaxe", "wooden_axe", "wooden_shovel", "wooden_sword",
			"stone_pickaxe", "stone_axe", "stone_shovel", "stone_sword", "torch"]:
		_chk(Crafting.craft(inv, R[nm]) == "CRAFTED", "8 %s refused" % nm)
	for oid in [101, 106, 111, 200, 102, 107, 112, 201, 116]:
		_chk(inv.count_of(oid) >= 1, "8 output %d missing" % oid)
	_chk(inv.count_of(Blocks.Id.LOG) == 3, "8 logs left %d want 3" % inv.count_of(Blocks.Id.LOG))
	_chk(inv.count_of(Blocks.Id.STONE) == 3, "8 stone left %d want 3" % inv.count_of(Blocks.Id.STONE))
	inv.add(Blocks.Id.STONE,5)
	inv.add(Blocks.Id.SAND,2)
	for i in 2: _chk(Crafting.craft(inv,R['planks'])=='CRAFTED','Extra wood')
	for nm in ['oak_stairs','stone_stairs','oak_slab','stone_slab','slate_roof','tile_roof','slate_ridge']:
		_chk(Crafting.craft(inv,R[nm])=='CRAFTED','Build '+nm)
	inv.free()

	if _fails == 0:
		print("CRAFT_OK stacking=MAX64 starter_chain=11 construction=7")
		quit(0)
	else:
		print("CRAFT_FAILS n=%d" % _fails)
		quit(1)
