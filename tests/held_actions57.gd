extends "res://tests/archery_input.gd"
## Optional HELD_CAPTURE directory: real player camera and world input, fixed ticks.
func shot(label: String) -> void:
	var folder := OS.get_environment("HELD_CAPTURE")
	if folder.is_empty(): return
	for frame in 3: await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(folder.path_join(label + ".png")) == OK, label)

func run() -> void:
	w.streaming = false
	w._save_base = "user://arms57_%s" % Time.get_ticks_usec()
	w.rd = preload("res://tests/mesher_test.gd")._blank_rd()
	WorldRoot.set_ray_world(w.rd)
	root.add_child(w)
	var inv := PlayerInventory.new()
	inv.save_path_override = w._seed_save_dir().path_join("player_save.json")
	w.add_child(inv)
	w._inventory = inv
	w._inv_loaded = true
	inv.ensure_ready()
	w.player = preload("res://scenes/player.tscn").instantiate()
	w.player.external_drive = true
	w.player.position = Vector3(8.5,8.75,9.5)
	w.add_child(w.player)
	var live := preload("res://scripts/living_world.gd").new()
	w._living = live
	w.add_child(live)
	var cam: Camera3D = w.player.get_node("Camera3D")
	cam.global_position = Vector3(8.5,9.3,9.5)
	live.set_physics_process(false)
	live.set_process(false)
	set_meta("audio_probe", true)
	w._spawn_arm_view()
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, -155, 0)
	w.add_child(sun)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("759258")
	ground.material_override = mat
	cam.environment = Environment.new()
	cam.environment.background_mode = Environment.BG_COLOR
	cam.environment.background_color = Color("86abc8")
	cam.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	cam.environment.ambient_light_color = Color.WHITE
	cam.environment.ambient_light_energy = .7
	ground.scale = Vector3.ONE * 10
	ground.position = Vector3(8.5,8,6.5)
	w.add_child(ground)
	await physics_frame
	live.add_actor("z","enemy","zombie",Vector3(8.5,8,6.5))
	var target: Dictionary = live.actors.z
	target.hp = 500
	var arm: ArmView = w._arm_view
	for id in [580,581,202]:
		inv.add(id)
		inv.select_item(id)
		live.mana = 40
		live.clock += 3
		tick(1)
		var idle := arm._arm_root.transform
		await shot(str(id) + "_rest")
		var hp: int = target.hp
		click(true,MOUSE_BUTTON_LEFT)
		click(false,MOUSE_BUTTON_LEFT)
		var frames := ceili(w._swing.contact * 60)
		tick(frames - 1)
		check(target.hp == hp and live.mana == 40,"no early damage or cast")
		var wind := arm._arm_root.position
		tick(1)
		check(w._swing.struck, "shared contact")
		await shot(str(id) + "_contact")
		if id != 202:
			check(arm._held.global_position.x < cam.global_position.x and arm._arm_root.position.x > 0, "book left, cast right")
			check(live.mana < 40 and arm._arm_root.position.z < wind.z, "thrust at mana debit")
		else:
			check(frames == 15 and target.hp < hp, "sword damage on frame 15")
		tick(160)
		check(arm._arm_root.transform.is_equal_approx(idle),"return to rest")
	inv.add(350)
	inv.select_item(350)
	tick(1)
	await shot("food_rest")
	var food := preload("res://scripts/sustenance.gd")
	live.state.hunger = 100
	check(not food.eat(live) and arm._eat_left == 0, "full: no animation")
	live.state.hunger = 50
	var serving := inv.selected_id()
	if food.eat(live):
		arm.play_eat(serving)
		inv.select_item(202)
		tick(12)
		check(arm._held_id == 350 and arm._arm_root.position.x < .12,"last bite retained")
		await shot("food_bite")
		tick(36)
		check(arm._held_id == 202 and arm._arm_root.position.is_equal_approx(ArmView.REST),"restore selection")
	else:
		check(false,"food consumption failed")
	arm.play_eat(350)
	tick(5)
	click(true,MOUSE_BUTTON_LEFT)
	click(false,MOUSE_BUTTON_LEFT)
	tick(1)
	check(arm._held_id == 202 and arm._eat_left == 0, "attack interrupts bite")
	# Keep the playback owner alive while the last one-shots drain.
	await create_timer(1.5).timeout
	w.free()
	await process_frame
	await process_frame
	if not failed: print("HELD_ACTIONS57_OK")
	quit(int(failed))
