extends SceneTree
## Production boot, generated coast, bounded camera window and real stream workers.
const I := Blocks.Id
const Y := WorldGen.SEA_LEVEL
var world := WorldRoot.new()

func _initialize() -> void:
	run.call_deferred()

func shore(data: Dictionary) -> Vector3i:
	for z in range(20, 236):
		for x in range(20, 236):
			if WorldGen.block_at(data, x, Y, z) == I.SAND and WorldGen.block_at(data, x, Y+1, z) == I.AIR and WorldGen.block_at(data, x-1, Y, z) == I.WATER:
				return Vector3i(x, Y, z)
	return Vector3i.ZERO

func settle() -> bool:
	for i in 240:
		await process_frame
		if world._col_q.is_empty() and world._col_inflight.is_empty() and world._col_ready.is_empty():
			return true
	return false

func capture(stage: String) -> bool:
	if DisplayServer.get_name() == "headless":
		return true
	await RenderingServer.frame_post_draw
	var path := OS.get_user_data_dir().path_join("water_flow_shore_" + stage + ".png")
	print(path)
	return root.get_texture().get_image().save_png(path) == OK

func run() -> void:
	world.streaming = true
	world.world_seed = 1338
	world.make_player = false
	world.show_hud = false
	world.load_radius = 0
	world.mesh_radius_blocks = 28
	world.save_root = "user://water_shore_%d" % OS.get_process_id()
	world.rd = WorldGen.generate_region(world.world_seed, 0, 0)
	var pos := shore(world.rd)
	if pos == Vector3i.ZERO:
		push_error("No coast found")
		world.free()
		quit(1)
		return
	world.position = Vector3(pos)
	root.add_child(world)
	var camera := Camera3D.new()
	root.add_child(camera)
	var focus := world.to_global(Vector3(pos) + Vector3(0.5, 1, 0.5))
	camera.look_at_from_position(focus + Vector3(-3, 4, 2), focus, Vector3.UP)
	var ok := await settle()
	ok = await capture("before") and ok
	world._break_mine(pos, I.SAND)
	var stamp := Time.get_ticks_usec()
	for i in 60:
		await physics_frame
		if world.get_block_world(pos.x, pos.y, pos.z) == I.WATER:
			break
	var elapsed := Time.get_ticks_usec() - stamp
	ok = await settle() and ok
	ok = await capture("after") and ok
	ok = ok and world.get_block_world(pos.x, pos.y, pos.z) == I.WATER and world.regions.size() == 1
	print("SHORE seed=", world.world_seed, " pos=", pos, " threaded=", world._thr_resolved, " fill_us=", elapsed, " cols=", world._cols.size())
	world._join_inflight()
	world.free()
	if ok:
		print("WATER_FLOW_SHORE_OK")
	quit(int(not ok))