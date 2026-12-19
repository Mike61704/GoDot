extends SceneTree
func _initialize():
	var w := WorldRoot.new()
	w.rd = preload("res://tests/mesher_test.gd")._blank_rd()
	w._inventory = PlayerInventory.new()
	w.add_child(w._inventory)
	w._inventory.ensure_ready()
	WorldGen.set_block(w.rd,10,10,10,Blocks.Id.GRASS)
	w.edit_block(10,11,10,Blocks.Id.SAPLING)
	w._tick_garden(25)
	var save := JSON.parse_string(JSON.stringify(w._inventory.save_data())) as Dictionary
	w._inventory.load_data(save)
	WorldGen.set_block(w.rd,10,12,10,Blocks.Id.BRICK)
	w._tick_garden(60)
	var ok := w.get_block_world(10,11,10) == Blocks.Id.SAPLING and w.get_block_world(10,12,10) == Blocks.Id.BRICK
	WorldGen.set_block(w.rd,10,12,10,Blocks.Id.AIR)
	w._tick_garden(11)
	ok = ok and w.get_block_world(10,11,10) == Blocks.Id.LOG
	w.edit_block(10,11,10,Blocks.Id.AIR)
	var count := w._inventory.garden.size()
	ok = ok and count > 5 and w._drops.size() == 2 and w._drops[1].item_id == Blocks.Id.SAPLING
	w._tick_garden(9)
	var left := w._inventory.garden.size()
	ok = ok and left > 0 and left < count
	w._tick_garden(9)
	ok = ok and w.rd.blocks.count(Blocks.Id.LEAF) == 0
	w.free()
	print("GARDEN_OK leaves=%d midway=%d" % [count,left] if ok else "GARDEN_FAIL")
	quit(int(not ok))
