extends "res://tests/boat_resume.gd"

# A real disk reload must restart swimming/falling, not just restore coordinates.
func _run() -> void:
	for medium in [Blocks.Id.WATER, Blocks.Id.AIR, Blocks.Id.STONE]:
		await roundtrip(medium, "close")
	for mode in ["dirty_close", "autosave", "menu"]:
		await roundtrip(Blocks.Id.WATER, mode)
		await roundtrip(Blocks.Id.AIR, mode)
	if failures == 0: print("UNMOUNTED_RESUME_OK")
	quit(1 if failures else 0)

func roundtrip(medium: int, mode: String) -> void:
	folder = "user://unmounted_%d" % Time.get_ticks_usec()
	if not is_instance_valid(world): world = WorldRoot.new()
	boot()
	current_scene = world
	if not await wait_ready():
		check(false, "Starting position not ready")
		return
	for x in range(117,124):
		for z in range(117,124):
			for y in range(48,59):
				var block := Blocks.Id.STONE if y == 48 else (medium if y < 55 else Blocks.Id.AIR)
				WorldRoot.apply_edit_static(world.rd,x,y,z,block)
	world.edit_block(120,47,120,Blocks.Id.STONE)
	world._inventory.mark_dirty()
	world._inventory_save_if_dirty()
	var path := world._seed_save_dir().path_join("player_save.json")
	var pos := Vector3(120.5,54.95 if medium == Blocks.Id.WATER else 55.86,120.5)
	world.player.position = pos
	if mode in ["autosave","dirty_close"]: world._inventory.add(Blocks.Id.DIRT,3)
	var inventory = world._inventory.save_data().slots
	check(world._inventory._dirty == (mode in ["autosave","dirty_close"]),"Wrong starting inventory state")
	match mode:
		"close", "dirty_close": world.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
		"autosave": world._inventory_save_if_dirty()
		"menu":
			world.return_to_menu()
			await scene_changed
	unload_current_scene()
	await process_frame
	var saved: Vector3 = PlayerInventory.read_saved_transform(path).get("pos",Vector3.INF)
	check(saved.is_equal_approx(pos),"Unexpected rollback: %s" % saved)
	world = WorldRoot.new()
	boot()
	var column := Vector2i(7,7)
	var entry = world._cols.get(column)
	world._cols.erase(column)
	for i in 70: world._hold_tick()
	check(world.player_held_by_stream,"Unloaded column released physics")
	if entry != null: world._cols[column] = entry
	var ready: bool = await wait_ready()
	print("RESUME ",mode," medium=",medium," ready=",ready," position=",world.player.position)
	check(ready and world.player.is_physics_processing(),"Frozen %s medium=%d" % [mode,medium])
	check(world._inventory.save_data().slots == inventory,"Inventory changed on reload")
	if ready:
		for frame in 65: await physics_frame
		if medium == Blocks.Id.AIR:
			check(world.player.is_on_floor() and absf(world.player.position.y-49.85)<.1,"Did not land on the bottom")
		elif medium == Blocks.Id.WATER:
			check(world.player._water_depth()>.65 and world.player.position.y>54,"Did not resume swimming")
		else: check(world.player.is_on_floor(),"Land resume failed")
	await close_world()
