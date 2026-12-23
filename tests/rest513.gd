extends "res://tests/home_spawn_test.gd"

func _run() -> void:
	var live = await boot()
	for x in range(118,126):
		for z in range(118,123):
			WorldRoot.apply_edit_static(world.regions[Vector2i.ZERO],x,54,z,Blocks.Id.PLANKS)
			for y in range(55,58): WorldRoot.apply_edit_static(world.regions[Vector2i.ZERO],x,y,z,Blocks.Id.AIR)
			WorldRoot.apply_edit_static(world.regions[Vector2i.ZERO],x,58,z,Blocks.Id.PLANKS)
	world.edit_block(120,54,120,Blocks.Id.PLANKS)
	world.player.position = Vector3(120.5,55.86,122.5)
	world._inventory.set_creative(true)
	check(live.decor.place(516,BED,Vector3.FORWARD,world.player.position-Vector3.UP*.85),"place bed")
	world._inventory.set_creative(false)
	await physics_frame
	world._time = .5
	var cam = world.player.get_node("Camera3D")
	cam.look_at(Vector3(BED)+Vector3(.5,.3,.5))
	var feet := world.player.position-Vector3.UP*.85
	var prompt:String = live.interact(feet,false)
	check("Set home" in prompt and "F" in prompt,"day prompt: "+prompt)
	use_f()
	check(world._time == .5 and live.state.has("home_spawn"),"day binds without sleeping")
	check(not paused and not live.has_node("NightRest"),"Day does not start sleep")
	world._time = .86
	world._day = 21
	live.health = 1
	world.set_physics_process(false)
	var before:Transform3D = cam.transform
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	root.push_input(mouse,true)
	check(world._lmb_held,"Mouse starts mining before sleep")
	use_f()
	check(paused and live.has_node("NightRest") and world._day==21,"Sleep starts at night")
	check(not world._lmb_held,"Sleep cancels mining before mouse release")
	mouse.pressed = false
	root.push_input(mouse,true)
	await create_timer(.39).timeout
	check(cam.position.y < before.origin.y - .08, "Settle onto pillow")
	use_f()
	await create_timer(1.02).timeout
	check(paused and world._day==22 and live.health==live.max_health,"Dawn while asleep")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://sleep.png")
	await create_timer(1.6).timeout
	check(not paused and not live.has_node("NightRest") and cam.transform.is_equal_approx(before) and world._day==22,"Wake once, camera reset")
	check(not world._lmb_held,"No mining on wake after releasing while asleep")
	world.queue_free()
	await process_frame
	await process_frame
	if not failures: print("REST513_OK")
	quit(int(failures>0))
