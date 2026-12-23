extends "res://tests/touch_controls_test.gd"

const BED := Vector3i(120,55,120)
const AWAY := Vector3(124.5,55.86,120.5)
var folder := "user://home512_%d" % Time.get_ticks_usec()

func boot():
	world.show_hud = true
	world.streaming = true
	world.load_radius = 0
	world.mesh_radius_blocks = 48
	world.world_seed = 1337
	world.save_root = folder
	root.add_child(world)
	while world.player_held_by_stream or not world._inv_loaded: await physics_frame
	world._living.set_physics_process(false)
	world.player.external_drive = true
	world._inventory.set_creative(false)
	return world._living

func use_f() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_F
	for down in [true,false]:
		event.pressed = down
		root.push_input(event,true)

func defeat(live):
	live.hurt_until = -1
	live.damage(1000,"Home test")
	var pos := world.player.position
	if not world.regions.has(Vector2i(floori(pos.x)>>8,floori(pos.z)>>8)):
		check(world.player_held_by_stream, "hold until distant fallback loaded")
	for frame in 900:
		await physics_frame
		if not world.player_held_by_stream: break
	check(not world.player_held_by_stream and live.health == live.max_health,"defeat releases hold")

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
	world.player.position = AWAY
	world._inventory.mark_dirty()
	live.save()
	world.flush_dirty()
	world.queue_free()
	await process_frame
	await process_frame
	world = WorldRoot.new()
	live = await boot()
	check(world.player.position.distance_to(AWAY)<.2,"normal resume at quit position")
	live.origin = AWAY
	check(preload("res://scripts/home_spawn.gd").anchor(live) == BED,"loaded home claim")
	await defeat(live)
	var at := world.player.position
	print("HOME_RETURN ",at)
	check(absf(at.y-55.85)<.1 and is_equal_approx(Vector2(at.x-120.5,at.z-120.5).length(),1.0),"death beside bed under roof")
	world.unload_margin = 0
	world.player.position = Vector3(450.5,85,120.5)
	live.decor.stream(world.player.position)
	for frame in 30:
		await physics_frame
		if not world.regions.has(Vector2i.ZERO): break
	check(not world.regions.has(Vector2i.ZERO),"home actually unloaded")
	await defeat(live)
	check(world.player.position.distance_to(at)<.1 and world.regions.has(Vector2i.ZERO),"stream home before releasing player")
	print("HOME_DISTANT ",world.player.position)
	# Force a second choice, then remove all headroom. Never choose the roof.
	world.edit_block(119,56,120,Blocks.Id.PLANKS)
	await defeat(live)
	check(world.player.position != at and world.player.position != AWAY,"switch sides when blocked")
	world.edit_block(121,55,120,Blocks.Id.WATER)
	world.edit_block(120,56,119,Blocks.Id.PLANKS)
	world.edit_block(120,56,121,Blocks.Id.PLANKS)
	await defeat(live)
	check(world.player.position.distance_to(AWAY)<.1,"blocked or wet: fallback")
	for cell in [Vector3i(119,56,120),Vector3i(121,55,120),Vector3i(120,56,119),Vector3i(120,56,121)]:
		world.edit_block(cell.x,cell.y,cell.z,Blocks.Id.AIR)
	world._inventory.set_creative(true)
	check(live.decor.take(str(BED)),"remove bed")
	live.save()
	world._inventory.set_creative(false)
	world.player.position = Vector3(450.5,85,120.5)
	for frame in 30:
		await physics_frame
		if not world.regions.has(Vector2i.ZERO): break
	await defeat(live)
	check(world.regions.has(Vector2i.ZERO) and world.player.position.distance_to(AWAY)<.1 and not live.state.has("home_spawn"),"removed: stream fallback")
	world._inventory.packs.clear() # Recovery takes priority over nearby furniture.
	for id in [940,1152,945,507,615]:
		await physics_frame
		world._inventory.set_creative(true)
		world.player.position = Vector3(120.5,55.86,122.5)
		check(live.decor.place(id,BED,Vector3.FORWARD,feet),"place %s" % id)
		await physics_frame
		world._time = .85
		cam = world.player.get_node("Camera3D")
		cam.look_at(Vector3(BED)+Vector3(.5,.25,.5))
		var text: String = live.interact(feet,false)
		print("HOME_ANCHOR ",id," ",text)
		use_f()
		if id in [940,1152]:
			check(paused and live.has_node("NightRest"),"resting")
			while paused: await process_frame
			check("Sleep" in text and absf(world._time - .25)<.001,"night sleep %s" % id)
		else:
			check(not live.state.has("home_spawn"),"storage must not reset home on open %s" % id)
			if world.hud._station: world.hud._station._set_home()
			if world.hud._station: world.hud._close_station()
		check(live.state.has("home_spawn"),"binding %s" % id)
		check(live.decor.take(str(BED)),"remove %s" % id)
		live.save()
	await create_timer(1.5).timeout
	world.queue_free()
	await process_frame
	await process_frame
	if not failures: print("HOME_SPAWN_OK")
	quit(int(failures > 0))
