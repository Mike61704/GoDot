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
	for id in [Blocks.Id.DIRT,103,104,105,108,110,113,115,204]:
		w._inventory.add(id)
	w.player = preload("res://scenes/player.tscn").instantiate()
	w.player.external_drive = true
	w.player.position = Vector3(8.5,8.75,9.5)
	root.add_child(w.player)
	w._lmb_held = true
	w._swing.begin_swing()
	var ok := true
	for pair in [[Blocks.Id.DIRT,Blocks.Id.DIRT],[Blocks.Id.STONE,Blocks.Id.DIRT],
			[Blocks.Id.STONE,103],[Blocks.Id.STONE,104],[Blocks.Id.STONE,105],
			[Blocks.Id.STONE,110],[Blocks.Id.STONE,204],[Blocks.Id.DIRT,105],
			[Blocks.Id.DIRT,113],[Blocks.Id.DIRT,115],[Blocks.Id.LOG,108],[Blocks.Id.LOG,110],
			[Blocks.Id.DIAMOND_ORE,103],[Blocks.Id.DIAMOND_ORE,104],[Blocks.Id.DIAMOND_ORE,105]]:
		var id: int = pair[0]
		WorldGen.set_block(w.rd,8,9,6,id)
		if not w._inventory.select_item(pair[1]):
			ok = false
		var frames := 0
		var prev := w.breaks
		while prev == w.breaks and frames < 600:
			w._m9_tick(1.0/60)
			frames += 1
		var expected := Items.mining_seconds(id,pair[1])
		if id == Blocks.Id.STONE:
			match pair[1]:
				103: ok = ok and frames == 93
				104: ok = ok and frames in [51,52]
				105: ok = ok and frames >= 30 and frames <= 33
				110,204: ok = ok and frames == 288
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
	# Switching to diamond and then a sword changes only future work.
	for tool in [105,204]:
		var before := w._mine_progress
		w._inventory.select_item(tool)
		w._m9_tick(1.0/60)
		var seconds := Items.mining_seconds(Blocks.Id.STONE,tool) if tool == 105 else 4.8
		ok = ok and is_equal_approx(w._mine_progress, before + 1.0/60/seconds)
	w._lmb_held = false
	w._m9_tick(1.0/60)
	ok = ok and w._mine_progress == 0 and w._crack_stage == 0
	# Read the actual interaction line without overriding urgent messages.
	var line := Label.new()
	for ore in [Blocks.Id.COAL_ORE, Blocks.Id.IRON_ORE, Blocks.Id.GOLD_ORE, Blocks.Id.DIAMOND_ORE, Blocks.Id.STONE]:
		WorldGen.set_block(w.rd,8,9,6,ore)
		w._lmb_held = true
		w._m9_tick(1.0/60)
		w._living = {"label":line,"until":0.0,"clock":1.0,"decor":{"ghost":null}}
		line.text = ""
		w._process(0.0)
		var expected_label := "" if ore == Blocks.Id.STONE else Blocks.NAMES[ore].capitalize()
		if not line.text.ends_with(expected_label) or (expected_label.is_empty() and not line.text.is_empty()):
			print("Wrong mining label: ", line.text, " wanted ", expected_label)
			ok = false
		line.text = "Take cover"
		w._living.until = 2.0
		w._process(0.0)
		ok = ok and line.text == "Take cover"
		w._living = null
		w._lmb_held = false
		w._m9_tick(1.0/60)
	line.free()
	w._inventory.set_creative(true)
	w._lmb_held = true
	w._m9_tick(1.0/60)
	ok = ok and w.breaks == prev+1
	w._inventory.free()
	w.free()
	print("HOLD_OK" if ok else "HOLD_FAIL")
	quit(0 if ok else 1)
