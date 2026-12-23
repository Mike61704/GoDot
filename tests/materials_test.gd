extends "res://tests/shelter_test.gd"

func run() -> void:
	var hud := GameHUD.new()
	var smooth := hud.icon_for(Blocks.Id.SMOOTH_STONE) as AtlasTexture
	var ashlar := hud.icon_for(Blocks.Id.ASHLAR) as AtlasTexture
	check(smooth.region != ashlar.region, "smooth stone icon duplicates ashlar")
	hud.free()
	var models := preload("res://scripts/block_model.gd")
	for chip in [-1, 0]:
		var a := models.cube(Blocks.Id.SMOOTH_STONE,chip)
		var b := models.cube(Blocks.Id.ASHLAR,chip)
		check(a.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV] != b.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV], "smooth stone pickup/chip duplicates ashlar")
	for rec in Recipes.hand_recipes(): recipes[int(rec.output.id)] = rec
	var batches := {3:1,16:1,19:4,20:1,33:4,34:2,36:4,313:2}
	for id in batches.keys()+[17,18,37]:
		var inv := PlayerInventory.new()
		inv.ensure_ready()
		inv.set_creative(false)
		if batches.has(id):
			check(recipes.has(id), "missing material %d" % id)
			if not recipes.has(id):
				inv.free()
				continue
			for input in recipes[id].inputs:
				inv.add(int(input.id),int(input.count))
			check(Crafting.craft(inv,recipes[id]) == "CRAFTED" and inv.count_of(id)==batches[id], "batch %d" % id)
		else:
			check(not recipes.has(id), "bypasses furnace")
			inv.add(id,1)
		if Items.is_block(id):
			inv.add(116,4)
			check_build(inv,id)
		inv.free()
	if not failures: print("MATERIALS_OK")
	quit(1 if failures else 0)
