extends "res://tests/break_feedback_test.gd"
## Let each pickup settle before mining the next support, out of magnet range.
func run() -> void:
	w.save_root = "user://drop_gravity_%s" % Time.get_ticks_usec()
	w.streaming = false
	w.scripted_drive = false
	w.make_player = true
	w.show_hud = true
	w.walk_window = [0,1,0,1]
	w.spawn_valid = true
	w.spawn_point = Vector3(8.5,9.85,9.2)
	w.rd = preload("res://tests/mesher_test.gd")._blank_rd()
	for x in 16:
		for z in 16: WorldGen.set_block(w.rd,x,8,z,Blocks.Id.STONE)
	for y in [9,10,11]: WorldGen.set_block(w.rd,8,y,6,Blocks.Id.DIRT)
	WorldRoot.set_ray_world(w.rd)
	root.add_child(w)
	w.set_physics_process(false)
	w.player.external_drive = true
	w.player.set_physics_process(false)
	w.set_meta("audio_probe", true)
	tick(1)
	var before := w._inventory.count_of(Blocks.Id.DIRT)
	for y in [11,10,9]:
		w._break_mine(Vector3i(8,y,6), Blocks.Id.DIRT)
		for frame in 45: w._tick_drops(1.0/60)
		check(w._drops.size() == 12 - y, "all mined items accounted for")
		var heights := []
		for drop in w._drops:
			heights.append(snappedf(drop.position.y, .01))
			check(is_equal_approx(drop.position.y, y + ItemDrop.REST_OFFSET), "pickup suspended at %s above layer %s" % [drop.position.y,y])
		print("MINED y=", y, " pickup heights=", heights)
	w.player.position = Vector3(8.5,9.85,6.5)
	for frame in 30: w._tick_drops(1.0/60)
	check(w._drops.is_empty() and w._inventory.count_of(Blocks.Id.DIRT) == before + 3, "collect all three once")
	await create_timer(.8).timeout
	w.free()
	print("DROP_GRAVITY_FAIL" if failed else "DROP_GRAVITY_OK")
	quit(1 if failed else 0)
