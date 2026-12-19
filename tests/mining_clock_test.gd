extends SceneTree
## Drive production ray targeting, the actual inventory and hold-to-mine clock.
## Only intercept the final edit, so this test never mounts or saves a world.
class Bench extends WorldRoot:
	var breaks := 0
	func _break_mine(_cell: Vector3i, _id: int) -> void:
		breaks += 1
		_mine_cancel()

func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var w := Bench.new()
	w.rd = preload("res://tests/mesher_test.gd")._blank_rd()
	WorldRoot.set_ray_world(w.rd)
	w._inv_loaded = true
	w._inventory = PlayerInventory.new()
	w._inventory.ensure_ready()
	for id in [Blocks.Id.DIRT,103,113,108]:
		w._inventory.add(id)
	w.player = preload("res://scenes/player.tscn").instantiate()
	w.player.external_drive = true
	w.player.position = Vector3(8.5,8.75,9.5)
	root.add_child(w.player)
	w._lmb_held = true
	w._swing.begin_swing()
	var ok := true
	for pair in [[Blocks.Id.DIRT,Blocks.Id.DIRT],[Blocks.Id.STONE,Blocks.Id.DIRT],
			[Blocks.Id.STONE,103],[Blocks.Id.DIRT,113],[Blocks.Id.LOG,108],[Blocks.Id.DIAMOND_ORE,103]]:
		var id: int = pair[0]
		WorldGen.set_block(w.rd,8,9,6,id)
		w._inventory.select_item(pair[1])
		var frames := 0
		var prev := w.breaks
		while prev == w.breaks and frames < 600:
			w._m9_tick(1.0/60)
			frames += 1
		var expected := Items.mining_seconds(id,pair[1])
		print("HOLD ",Blocks.NAMES[id]," held=",pair[1]," frames=",frames)
		ok = ok and w.breaks == prev+1 and absf(frames/60.0-expected) < .017
	WorldGen.set_block(w.rd,8,9,6,Blocks.Id.STONE)
	w._inventory.select_item(Blocks.Id.DIRT)
	for i in 120:
		w._m9_tick(1.0/60)
	var prev := w.breaks
	w._inventory.select_item(103)
	w._m9_tick(1.0/60)
	ok = ok and prev == w.breaks and w._mine_progress > .41 and w._mine_progress < .44
	w._lmb_held = false
	w._m9_tick(1.0/60)
	ok = ok and w._mine_progress == 0 and w._crack_stage == 0
	w._inventory.set_creative(true)
	w._lmb_held = true
	w._m9_tick(1.0/60)
	ok = ok and w.breaks == prev+1
	w._inventory.free()
	w.free()
	print("HOLD_OK" if ok else "HOLD_FAIL")
	quit(0 if ok else 1)
