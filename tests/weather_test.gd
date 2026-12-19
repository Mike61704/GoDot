extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var w := WorldRoot.new()
	w.rd = preload("res://tests/mesher_test.gd")._blank_rd()
	w._inventory = PlayerInventory.new()
	w._inventory.ensure_ready()
	w._inventory.add(Blocks.Id.SAPLING,3)
	w.player = preload("res://scenes/player.tscn").instantiate()
	w.player.external_drive = true
	root.add_child(w.player)
	var ok := true
	for i in 3:
		var x := 20+i
		var soil := [Blocks.Id.GRASS,Blocks.Id.DIRT,Blocks.Id.STONE][i] as int
		WorldGen.set_block(w.rd,x,5,20,soil)
		if i == 0: WorldGen.set_block(w.rd,x,6,20,Blocks.Id.GRASS_TUFT)
		w.player.position = Vector3(x+.5,8,20.5)
		w.player.camera().rotation.x = -PI/2
		w._apply_ray_edit(Blocks.Id.SAPLING)
		ok = ok and w.get_block_world(x,6,20) == (Blocks.Id.SAPLING if i < 2 else Blocks.Id.AIR)
	ok = ok and w._inventory.selected_count() == 1 and w._inventory.garden.size() == 2
	var arm := ArmView.new()
	w.player.camera().add_child(arm)
	arm.setup()
	arm.set_held_item(Blocks.Id.SAPLING)
	ok = ok and arm._held.visible and arm._held.get_child_count() == 1
	var weather := WorldRoot.Weather.new()
	root.add_child(weather)
	weather.setup(1337)
	var eye := Vector3(20,9,20)
	var data := {Vector2i.ZERO:w.rd}
	var clear := false
	var raining := false
	for i in 60:
		weather.forecast(i/60.0)
		clear = clear or weather.cover < .01
		raining = raining or weather.wet > .99
	weather.wet = 1
	weather.update(.1,eye,1,data)
	var x0 := weather.drift.x
	ok = ok and clear and raining and weather.rain.multimesh.visible_instance_count > 0
	w.rd.heightmap.fill(24)
	weather.update(1,eye,1,data)
	ok = ok and weather.rain.multimesh.visible_instance_count == 0 and x0 != weather.drift.x
	weather.free()
	w.player.free()
	w._inventory.free()
	w.free()
	print("WEATHER_OK planting=2 stone=denied clouds=moving shelter=dry" if ok else "WEATHER_FAIL")
	quit(int(not ok))
