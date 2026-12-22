extends "res://tests/home_spawn_test.gd"

func click_home(button: Button) -> void:
	var point := button.get_global_transform_with_canvas() * (button.size / 2)
	for down in [true,false]:
		var click := InputEventMouseButton.new()
		click.position = point
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		root.push_input(click,true)

func _run() -> void:
	var live = await boot()
	for x in range(118,123):
		for z in range(118,124):
			world.edit_block(x,54,z,Blocks.Id.PLANKS)
			for y in range(55,58): world.edit_block(x,y,z,Blocks.Id.AIR)
	world.player.position = Vector3(120.5,55.86,122.5)
	world._inventory.set_creative(true)
	var feet := world.player.position - Vector3.UP*.85
	check(live.decor.place(507,BED,Vector3.FORWARD,feet),"place chest")
	world._inventory.set_creative(false)
	await physics_frame
	var camera := world.player.get_node("Camera3D") as Camera3D
	camera.look_at(Vector3(BED)+Vector3(.5,.3,.5))
	live.interact(feet,true)
	await process_frame
	var panel = world.hud._station
	if not panel or not panel.card.has_node("SetHome"):
		check(false,"Missing Set home on placed chest")
	else:
		var button: Button = panel.card.get_node("SetHome")
		var before := world._inventory.snapshot_slots()
		world.player.position = AWAY + Vector3.RIGHT*5
		click_home(button)
		check(not live.state.has("home_spawn") and "Cannot" in panel.status.text,"remote bind refused")
		world.player.position = feet + Vector3.UP*.85
		click_home(button)
		check(live.state.has("home_spawn") and "Home set" in panel.status.text,"home click confirmed")
		check(before == world._inventory.snapshot_slots(),"home does not transfer items")
		world.hud._close_station()
		world.player.position = Vector3(122.5,55.86,122.5)
		world._inventory.mark_dirty()
		live.save()
		world.flush_dirty()
		world.queue_free()
		await process_frame
		await process_frame
		world = WorldRoot.new()
		live = await boot()
		live.origin = AWAY
		await defeat(live)
		var at := world.player.position
		check(absf(at.y-55.85)<.1 and is_equal_approx(Vector2(at.x-120.5,at.z-120.5).length(),1.0),"return beside chest after reload")
	await create_timer(1.5).timeout
	world.queue_free()
	await process_frame
	await process_frame
	if not failures: print("CHEST_HOME_OK")
	quit(int(failures > 0))