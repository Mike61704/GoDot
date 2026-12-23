extends "res://tests/kiln_world.gd"

func click(control: Control):
	var point := control.get_global_transform_with_canvas() * (control.size/2)
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion,true)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event,true)

func tap(at: Vector2):
	for down in [true,false]:
		var event := InputEventScreenTouch.new()
		event.position = at
		event.pressed = down
		root.push_input(event,true)

func run():
	if DisplayServer.get_name() == "headless": root.size = Vector2i(1280,720)
	w.streaming=false
	w._save_base='user://use_'+str(Time.get_ticks_usec())
	w.rd=preload('res://tests/mesher_test.gd')._blank_rd()
	WorldRoot.set_ray_world(w.rd)
	root.add_child(w)
	var inv=PlayerInventory.new()
	inv.save_path_override=w._seed_save_dir().path_join('player_save.json')
	w.add_child(inv)
	w._inventory=inv
	w._inv_loaded=true
	inv.ensure_ready()
	w.player=preload('res://scenes/player.tscn').instantiate()
	w.player.external_drive=true
	w.player.position=Vector3(8.5,9.85,9)
	w.add_child(w.player)
	w.hud=GameHUD.new()
	w.hud.setup(w,w.player)
	w.add_child(w.hud)
	w.hud.attach_inventory(inv)
	var live=preload('res://scripts/living_world.gd').new()
	w._living=live
	w.add_child(live)
	live.set_physics_process(false)
	live.set_process(false)
	preload('res://scripts/mini_map.gd').attach(w)
	var d=live.decor
	var cam=w.player.get_node('Camera3D')
	var pad = preload("res://scripts/touch_controls.gd").new()
	w.add_child(pad)
	for x in range(5,12):
		for z in range(4,10): WorldGen.set_block(w.rd,x,8,z,Blocks.Id.STONE)
	await physics_frame
	inv.add(Blocks.Id.LOG,8)
	inv.add(300,8)
	inv.add(307,8)
	var origin: Vector3 = w.player.position
	for id in [505,637]:
		var tile := Cell if id == 505 else Cell + Vector3i.RIGHT * 2
		var key := str(tile)
		inv.add(id)
		inv.select_item(id)
		assert(d.place(id,tile,Vector3.FORWARD,origin))
		await physics_frame
		var piece = d.pieces[key]
		cam.look_at(piece.global_transform * piece.mesh.get_aabb().get_center())
		for batch in 2:
			await open_station(key)
			click(w.hud._furnace.action)
			assert(inv.kilns.size() == 1 and inv.kilns.has(key))
			live.tick_furnaces(0.5)
			await escape_station()
			if batch == 0:
				# Restore both saves without changing the player's position or aim.
				w._inventory_save_if_dirty()
				d.stream(Vector3(200,0,0))
				await physics_frame
				live.state = JSON.parse_string(FileAccess.get_file_as_string(live.path))
				d.setup(w,live.state)
				d.stream(origin)
				inv.kilns.clear()
				assert(inv.load_from_disk() and inv.kilns[key].remaining > 0)
				await physics_frame
			await open_station(key)
			assert(w.hud._furnace.burning)
			await escape_station()
			live.tick_furnaces(15)
			await open_station(key)
			var output: int = inv.kilns[key].output
			var before: int = inv.count_of(output)
			click(w.hud._furnace.action)
			assert(inv.kilns.is_empty() and inv.count_of(output) == before + 1)
			await escape_station()
			assert(w.player.position == origin)
		for attempt in 2:
			tap(pad.zones.interact.get_center())
			await process_frame
			assert(w.hud._furnace != null and w.hud._furnace.key == key)
			tap(pad.zones.back.get_center())
			await process_frame
			assert(w.hud._furnace == null and w.player.captured())
		await open_station(key)
		w.player.position += Vector3.BACK * 8
		click(w.hud._furnace.action)
		assert(inv.kilns.is_empty() and w.hud._furnace == null)
		press(KEY_F)
		assert(w.hud._furnace == null)
		w.player.position = origin
		await open_station(key)
		await escape_station()
		print("FURNACE_REUSE_STATION_OK id=",id)
	await create_timer(1.0).timeout
	for path in [live.path,inv.save_path_override,w._seed_save_dir(),w._save_base]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	w.free()
	print('FURNACE_REUSE_OK')
	quit()
func open_station(key: String):
	assert(w._living.decor.target(w.player.get_node("Camera3D")) == key)
	press(KEY_F)
	# An invalid station dismisses itself on the next deferred call.
	await process_frame
	await process_frame
	assert(w.hud._furnace != null and w.hud._furnace.key == key and w.player.inventory_open, "F did not reopen " + key)

func escape_station():
	press(KEY_ESCAPE)
	await process_frame
	assert(w.hud._furnace == null and not w.player.inventory_open and w.player.captured())