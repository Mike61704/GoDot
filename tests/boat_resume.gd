extends "res://tests/touch_controls_test.gd"

var folder := "user://boat_resume_%d" % Time.get_ticks_usec()

func boot():
	world.streaming = true
	world.show_hud = true
	world.load_radius = 0
	world.mesh_radius_blocks = 48
	world.world_seed = 1337
	world.save_root = folder
	root.add_child(world)
	return world._living

func wait_ready():
	for frame in 300:
		await physics_frame
		if not world.player_held_by_stream and world._inv_loaded: return true
	return false

func close_world():
	world.queue_free()
	await process_frame
	await process_frame

func _run() -> void:
	var live = boot()
	if not await wait_ready():
		push_error("Land startup failed")
		quit(1)
		return
	# Persist a six-block-deep pool, well outside the ground ray's reach.
	for x in range(117,124):
		for z in range(114,125):
			for y in range(49,58):
				WorldRoot.apply_edit_static(world.rd,x,y,z,Blocks.Id.WATER if y<55 else Blocks.Id.AIR)
	world.edit_block(120,48,120,Blocks.Id.STONE)
	var boat = live.rowboat
	boat.tick(live,world.player.position)
	boat._spawn(Vector3(120.5,55,120.5),0,true)
	boat._board(world.player,true)
	var seat := world.player.position
	var path:String = live.path
	world.flush_dirty()
	await close_world()
	var saved = JSON.parse_string(FileAccess.get_file_as_string(path))
	var invalid = saved.duplicate(true)
	invalid.rowboat.aboard = "true"
	write_state(path,invalid)
	world = WorldRoot.new()
	live = boot()
	for frame in 30: await physics_frame
	check(world.player_held_by_stream and not live.rowboat.mounted,"Malformed aboard flag released hold")
	check(await wait_ready() and not live.rowboat.mounted and world.player.is_physics_processing(),"Malformed seat prevented swimming recovery")
	await close_world()
	write_state(path,saved)
	world = WorldRoot.new()
	live = boot()
	boat = live.rowboat
	check(world.player.position.distance_to(seat)<.01,"Saved seat not restored")
	world._hold_tick() # Pin before the streamer has run.
	var region = world.regions[Vector2i.ZERO]
	world.regions.erase(Vector2i.ZERO)
	world._hold_tick()
	check(world.player_held_by_stream and not boat.mounted,"Unloaded region released hold")
	world.regions[Vector2i.ZERO] = region
	check(world.get_block_world(120,54,120)==Blocks.Id.WATER,"Pool did not reload")
	var column := Vector2i(120 >> 4,121 >> 4)
	var entry = world._cols.get(column)
	world._cols.erase(column)
	world._hold_tick()
	check(world.player_held_by_stream and not boat.mounted,"Unmounted column released hold")
	if entry != null: world._cols[column] = entry
	WorldRoot.apply_edit_static(region,120,55,119,Blocks.Id.STONE)
	for frame in 20: await physics_frame
	check(world.player_held_by_stream and not boat.mounted,"Blocked hull released hold")
	WorldRoot.apply_edit_static(region,120,55,119,Blocks.Id.AIR)
	if not await wait_ready():
		push_error("Deep-water reload stuck: held=%s mounted=%s" % [world.player_held_by_stream,boat.mounted])
		await close_world()
		quit(1)
		return
	check(boat.mounted and world.player.is_physics_processing(),"Release before remount")
	Input.action_press("move_forward")
	for frame in 30: await physics_frame
	Input.action_release("move_forward")
	check(boat.mounted and world.player.position.z<seat.z-.5 and absf(world.player.position.y-seat.y)<.01,"Cannot row after reload")
	print("BOAT_RESUME travel=",seat.z-world.player.position.z)
	await create_timer(.8).timeout
	await shallow_boundary(boat)
	await close_world()
	if failures==0: print("BOAT_RESUME_OK")
	quit(1 if failures else 0)

func shallow_boundary(boat):
	# The seat is in region zero, but the starboard edge needs x=256.
	var east := WorldGen.generate_region(1337,1,0)
	for x in range(254,257):
		var region = world.rd if x<256 else east
		for z in range(118,123):
			WorldRoot.apply_edit_static(region,x & 255,53,z,Blocks.Id.STONE)
			WorldRoot.apply_edit_static(region,x & 255,54,z,Blocks.Id.WATER)
			for y in range(55,58): WorldRoot.apply_edit_static(region,x & 255,y,z,Blocks.Id.AIR)
	world.edit_block(255,53,121,Blocks.Id.STONE)
	boat.hull.position = Vector3(255.5,55,120.5)
	boat._board(world.player,true)
	var seat := world.player.position
	world.flush_dirty()
	await close_world()
	world = WorldRoot.new()
	boat = boot().rowboat
	# Radius zero keeps the neighbor out until we explicitly deliver it.
	for frame in 20: await physics_frame
	var feet := seat - Vector3.UP*.85
	var ray := PhysicsRayQueryParameters3D.create(feet+Vector3.UP*.5,feet-Vector3.UP*3.5,1,[world.player.get_rid()])
	check(not world.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(),"Missing shallow ground hit")
	check(world.player_held_by_stream and not boat.mounted and boat.hull!=null,"Ground hit discarded pending seat")
	world.regions[Vector2i.RIGHT] = east
	check(await wait_ready() and boat.mounted and world.player.position.distance_to(seat)<.01,"Shallow boundary reload lost remount")
	await close_world()
	world = WorldRoot.new()
	boat = boot().rowboat
	for frame in 20: await physics_frame
	check(world.player_held_by_stream and not boat.mounted,"Missing neighbor should initially hold")
	# Advance the hold alone: a missing neighbor must not strand a grounded player.
	for tick in 360:
		if not world.player_held_by_stream: break
		world._hold_tick()
	check(not world.player_held_by_stream and not boat.mounted and world.player.is_physics_processing(),"Ground fallback stalled")

func write_state(path:String,data:Dictionary):
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
