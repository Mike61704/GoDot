extends "res://tests/touch_controls_test.gd"
## --fixed-fps 60 --resolution 1280x720; headless also checks production wiring.
func _run() -> void:
	world.streaming = true
	world.show_hud = true
	world.load_radius = 0
	world.mesh_radius_blocks = 40
	world.world_seed = 1337
	world.save_root = "user://dive_%d" % Time.get_ticks_usec()
	root.add_child(world)
	world._cycle_on = false
	for i in 300:
		await physics_frame
		if not world.player_held_by_stream and world._inv_loaded: break
	check(not world.player_held_by_stream,"Startup stalled")
	var player = world.player
	player.external_drive = true
	player.position = Vector3(232.5,88.8,232.5)
	player.velocity = Vector3.ZERO
	for i in 90: await physics_frame
	var cam:Camera3D = player.camera()
	check(cam == root.get_camera_3d(),"Wrong camera")
	check(world.get_block_world(232,88,232) == Blocks.Id.WATER,"Not a natural bay")
	for i in 80:
		player.move_and_turn(1.0/60,Vector2.ZERO,0,-.26,false,false,true)
		await physics_frame
	check(player.underwater and player.position.y<86,"Did not dive")
	player.velocity = Vector3.ZERO
	var shoal = world._living.get_node_or_null("SeaReef")
	check(shoal != null and shoal.is_visible_in_tree(),"No visible school in natural sea")
	if shoal:
		var reef = world._living.sea_reef
		var seen := 0
		for group in reef.schools.values():
			for f in group.fish:
				if cam.is_position_in_frustum(f.q) and cam.global_position.distance_to(f.q)<8: seen+=1
		check(seen>=2 and reef.garden.size()>40,"Reef outside player view")
		print("DIVE_VISIBLE in_frustum=",seen," schools=",reef.schools.size()," plants=",reef.garden.size())
		var frozen:Dictionary = reef.schools.duplicate(true)
		paused = true
		for i in 4: await process_frame
		check(frozen==reef.schools,"Shoal moved while paused")
		paused = false
	print("DIVE seed=",world._cfg_seed," camera=",cam.global_position," player=",player.position)
	if DisplayServer.get_name()!="headless":
		for i in 4:
			player.move_and_turn(1.0/60,Vector2.ZERO,i*PI*.5,-.26,false,false,true)
			await _capture("after_%d"%i if shoal else "before_%d"%i)
			if i==2:
				for frame in 70: await physics_frame
				await _capture("motion")
	if shoal and not world._living.sea_reef.garden.is_empty():
		var garden:Dictionary = world._living.sea_reef.garden
		var a:Vector2i = garden.keys()[0]
		world.edit_block(a.x,WorldGen.SEA_LEVEL+1,a.y,Blocks.Id.PLANKS)
		for frame in 2: await physics_frame
		check(not garden.has(a),"Living world missed roof edit")
		for frame in 95:
			player.move_and_turn(1.0/60,Vector2.ZERO,PI,-.26,true)
			await physics_frame
		check(not player.underwater,"Unable to resurface")
	world.queue_free()
	await process_frame
	await process_frame
	if failures == 0: print("SEA_REEF_DIVE_OK")
	quit(1 if failures else 0)

func _capture(label:String):
	for frame in 5: await RenderingServer.frame_post_draw
	var path := OS.get_user_data_dir().path_join("reef_%s.png" % label)
	check(root.get_texture().get_image().save_png(path)==OK,"Capture failed")
	print(path)
