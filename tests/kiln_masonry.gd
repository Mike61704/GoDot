extends SceneTree

const Kiln = preload("res://scripts/kiln.gd")
const Hearth = preload("res://tests/furnace_panel_test.gd").Hearth

func _initialize():
	var live := Hearth.new()
	var inv: PlayerInventory = live.world._inventory
	inv.ensure_ready()
	for pair in [[Blocks.Id.SAND, Blocks.Id.GLASS], [313, Blocks.Id.BRICK], [Blocks.Id.COBBLESTONE, 37]]:
		var ingredient: int = pair[0]
		var product: int = pair[1]
		assert(inv.add(ingredient) == 1)
		assert(Kiln.start(live, "a", ingredient, 300) != "" and inv.has(ingredient))
		inv.add(300)
		assert(Kiln.start(live, "a", ingredient, 300) == "", "Cannot fire ingredient %d" % ingredient)
		assert(not inv.has(ingredient) and not inv.has(300))
		Kiln.tick(live, 3.0)
		inv.load_data(JSON.parse_string(JSON.stringify(inv.save_data())))
		var job := Kiln.status(live, "a")
		assert(job.output == product and job.remaining == 5.0 and job.duration == 8.0)
		assert(Kiln.claim(live, "a") != "" and not inv.has(product))
		Kiln.tick(live, 5.0)
		assert(Kiln.claim(live, "a") == "" and inv.count_of(product) == 1)
		assert(Kiln.claim(live, "a") != "" and inv.count_of(product) == 1)
	inv.free()
	print("KILN_MASONRY_OK")
	quit()
