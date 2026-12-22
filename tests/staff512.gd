extends "res://tests/player_magic_test.gd"

func run():
	set_meta("audio_probe", true)
	root.add_child(arena)
	arena.player.free()
	arena.player = preload("res://scenes/player.tscn").instantiate()
	arena.add_child(arena.player)
	arena.player.set_physics_process(false)
	arena.player.position.y = .85
	cam.free()
	cam = arena.player.get_node("Camera3D")
	cam.current = true
	var arm := ArmView.new()
	arm.setup()
	cam.add_child(arm)
	arena.add_child(arena._inventory)
	arena.add_child(live)
	live.set_physics_process(false)
	setup_view()
	magic = preload("res://scripts/player_magic.gd").new()
	var shapes := []
	for id in [574,575]:
		live.add_actor("target", "enemy", "troll", Vector3.FORWARD * 8)
		var foe:Dictionary = live.actors.target
		var hp:int = foe.hp
		equip(id)
		arm.set_held_item(id)
		var clock := ArmSwing.new()
		clock.configure(id)
		arm.tick_swing(0,0,false,clock)
		var mesh := preload("res://scripts/frontier_assets.gd").model(id)
		shapes.append(mesh.get_aabb().size)
		await capture(str(id)+"_idle")
		clock.begin_swing()
		for i in 34:
			clock.tick(1.0/60)
			arm.tick_swing(1.0/60,0,clock.is_swinging(),clock)
			if clock.struck:
				live.mana = 25
				assert(magic.cast(live,id) and live.mana == 0)
				await capture(str(id)+"_contact")
			step(1.0/60)
			if i in [21,32]: await capture(str(id)+"_flight"+str(i))
		assert(foe.hp == hp and magic.bolts.size() == 1)
		if magic.bolts.front().fx.get_child_count() > 1:
			print("FAIL: individual nodes per rotating spell shard")
			quit(1)
			return
		var wake := live.get_node_or_null("SpellWake") as MultiMeshInstance3D
		if not wake or wake.multimesh.visible_instance_count < 8:
			print("FAIL: projectile has no world wake")
			quit(1)
			return
		var point := wake.global_transform * wake.multimesh.get_instance_transform(0).origin
		arena.player.position.x = .7
		assert(point.is_equal_approx(wake.global_transform * wake.multimesh.get_instance_transform(0).origin))
		await capture(str(id)+"_side")
		step(.25)
		assert(foe.hp < hp and magic.bolts.is_empty())
		await capture(str(id)+"_impact")
		var after:int = foe.hp
		step(.22)
		assert(foe.hp == after and wake.multimesh.visible_instance_count > 8)
		assert(wake.multimesh.instance_count <= 128)
		await capture(str(id)+"_drift")
		arena.player.position.x = 0
		live.remove_actor("target")
		step(2)
		await process_frame
		assert(not is_instance_valid(wake))
	print("staff extents ", shapes)
	var distinct:bool = absf(shapes[0].x-shapes[1].x) > .035
	# step() advances spell simulation, but the Ogg mixer runs in real time.
	await create_timer(2.3).timeout
	arena.queue_free()
	await create_timer(.4).timeout
	print("STAFF512_OK" if distinct else "FAIL: matching staff silhouettes")
	quit(0 if distinct else 1)
