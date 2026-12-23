extends "res://tests/touch_controls_test.gd"

enum Case { WINDOW_CLOSE, GROUNDED_EDGE, LIVING_EDGE, EDGE_JUMP, JUMP }
var folder: String

func boot():
	world.streaming = true
	world.show_hud = true
	world.load_radius = 0
	world.mesh_radius_blocks = 48
	world.world_seed = 1337
	world.save_root = folder
	root.add_child(world)
	current_scene = world
	return world._living

func wait_ready() -> bool:
	for frame in 300:
		await physics_frame
		if not world.player_held_by_stream and world._inv_loaded: return true
	return false

func _run() -> void:
	for scenario in Case.values():
		if not is_instance_valid(world): world = WorldRoot.new()
		await roundtrip(scenario)
		if failures: break
	if failures == 0: print("HORSE_RESUME_OK")
	quit(1 if failures else 0)

func roundtrip(scenario: Case) -> void:
	var edge := scenario in [Case.GROUNDED_EDGE, Case.LIVING_EDGE, Case.EDGE_JUMP]
	var jump := scenario not in [Case.GROUNDED_EDGE, Case.LIVING_EDGE]
	folder = "user://horse_resume_%d" % Time.get_ticks_usec()
	var live = boot()
	if not await wait_ready():
		check(false,"Land startup failed")
		return
	# Raised runway ending at a drop deeper than the startup ground probe.
	for x in range(118,123):
		for z in range(112,125):
			for y in range(48,61):
				var runway := y == 54 and z >= 118
				WorldRoot.apply_edit_static(world.rd,x,y,z,Blocks.Id.STONE if runway else Blocks.Id.AIR)
	world.edit_block(120,53,120,Blocks.Id.STONE)
	var start := Vector3(120.5,55,121.5)
	var ride = live.horse_ride
	if not ride.buy(live,start):
		check(false,"Horse purchase failed")
		return
	var key = live.state.steeds.keys().back()
	live.state.steeds[key].saddle = true
	world.player.position = start + Vector3(0,.85,1.45)
	world.player.camera().look_at(start + Vector3.UP*1.25)
	ride.hint(live,world.player.position - ride.HIP,true)
	world.player.view_yaw = 0
	Input.action_press("move_forward")
	# Hooves can still have footing just past the edge, but the player's
	# vertical startup ray needs solid ground under the body centre.
	for frame in (35 if edge else 20): await physics_frame
	var launch := world.player.position
	check((launch.z < 118) == edge,"Unexpected takeoff point: %s" % launch)
	check(ride.mounted and not ride.motion.flying,"Expected grounded mount")
	if jump:
		Input.action_press("jump")
		await physics_frame
		Input.action_release("jump")
	Input.action_release("move_forward")
	if jump:
		for frame in 20: await physics_frame
		check(ride.mounted and ride.motion.flying and world.player.position.z < 118 and world.player.position.y > launch.y+1,"Did not jump over the gap")
	var before := world.player.position
	var path := world._seed_save_dir().path_join("player_save.json")
	if scenario == Case.WINDOW_CLOSE:
		check(not world._inventory._dirty,"Window close must not rely on a dirty inventory")
		world.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	else:
		world._inventory.mark_dirty()
		if scenario == Case.LIVING_EDGE:
			# LivingWorld writes the horse before it flushes dirty inventory.
			live.save()
		else:
			world._inventory_save_if_dirty()
	var saved: Vector3 = PlayerInventory.read_saved_transform(path).get("pos",Vector3.INF)
	check(saved.z >= 118 and saved.distance_to(launch) < (.8 if edge else .001),"Unsafe mounted checkpoint: %s" % saved)
	var feet = JSON.parse_string(FileAccess.get_file_as_string(live.path)).steeds[key].feet
	check(Vector3(feet[0],feet[1],feet[2]).is_equal_approx(saved - ride.HIP),"Horse checkpoint %s differs from player %s" % [feet,saved])
	check(world.player.position == before and ride.motion.flying == jump,"Saving interrupted the ride")
	if scenario == Case.WINDOW_CLOSE:
		# Teardown must not write another player checkpoint.
		world.player.position = start
	else:
		world.return_to_menu()
		await scene_changed
		check(current_scene.scene_file_path == WorldRoot.MENU_SCENE,"Did not return to menu")
	unload_current_scene()
	world = WorldRoot.new()
	live = boot()
	check(world.player.position.is_equal_approx(saved),"Reload restored %s instead of %s" % [world.player.position,saved])
	if scenario == Case.WINDOW_CLOSE:
		await physics_frame
		check(world._inv_loaded and world.player_held_by_stream,"Expected startup hold")
		world.player.position = start
		# A living-state flush can also trigger an inventory write.
		live.mana_dirty = true
		world._inventory.mark_dirty()
		world.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
		check(PlayerInventory.read_saved_transform(path).get("pos") == saved,"Close during loading overwrote checkpoint")
		world.player.position = saved
	var ready := await wait_ready()
	check(ready and world.player.is_physics_processing(),"Reload stuck in stream hold over gap")
	if ready:
		await physics_frame
		check(live.actors.has(key) and live.actors[key].node.position.is_equal_approx(saved - ride.HIP),"Horse did not resume with player")
		Input.action_press("move_back")
		for frame in 20: await physics_frame
		Input.action_release("move_back")
		check(world.player.position.z > saved.z+.5,"Cannot move after reload")
	world.queue_free()
	await process_frame
	await process_frame
