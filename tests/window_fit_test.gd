extends "res://tests/build_preview_test.gd"

func run() -> void:
	w.streaming = false
	w._save_base = "user://window_fit_%s" % Time.get_ticks_usec()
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
	w.player.position = Vector3(8.5,9.85,9.5)
	w.add_child(w.player)
	var live := preload("res://scripts/living_world.gd").new()
	w._living = live
	w.add_child(live)
	live.set_physics_process(false)
	live.set_process(false)
	set_meta("audio_probe",true)
	var cam: Camera3D = w.player.get_node("Camera3D")
	cam.global_position = Vector3(8.5,10.5,9.5)
	var decor := live.decor
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-25,30,0)
	w.add_child(sun)
	inv.add(502,4)
	inv.select_item(502)
	for x in [8,9]:
		for y in [8,11]:
			WorldGen.set_block(w.rd,x,y,6,Blocks.Id.PLANKS)
			var beam := MeshInstance3D.new()
			beam.mesh = BoxMesh.new()
			beam.position = Vector3(x+.5,y+.5,6.5)
			w.add_child(beam)
		check(decor.place(502,Vector3i(x,9,6),Vector3.FORWARD,w.player.position),"bottom pane")
	await physics_frame
	for x in [8,9]:
		cam.look_at(Vector3(x+.5,11,6.5))
		tick(1)
		var slot := Vector3i(x,10,6)
		print(w._build_preview.prompt, " lower ",decor.records[str(slot+Vector3i.DOWN)])
		if x == 8: await capture("window", not w._build_preview.prompt.begins_with("Blocked"))
		check(decor.current_id == 502 and decor.valid,"upper preview")
		click(true,MOUSE_BUTTON_RIGHT)
		click(false,MOUSE_BUTTON_RIGHT)
		check(decor.records.has(str(slot)) and decor.supports(slot+Vector3i.UP),"attached to beam")
		if decor.records.has(str(slot)):
			var upper := decor.box_for(decor.records[str(slot)])
			var below := decor.box_for(decor.records[str(slot+Vector3i.DOWN)])
			check(upper.get_center().is_equal_approx(below.get_center()+Vector3.UP),"panes aligned")
			check(not decor.place(502,slot,Vector3.FORWARD,w.player.position,Vector3i.DOWN),"no duplicates")
	check(inv.count_of(502)==0,"four spent")
	var saved:Dictionary = JSON.parse_string(JSON.stringify({"furniture":decor.records,"mounts":decor.supports_by_key}))
	decor.setup(w,saved)
	check(decor.supports(Vector3i(8,11,6)),"lintel protected after reload")
	if not OS.get_cmdline_user_args().is_empty():
		cam.look_at(Vector3(9,10,6.5))
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].path_join("window_complete.png"))==OK,"save comparison")
	check(decor.take(str(CELL)),"remove bottom pane")
	check(not decor.supports(CELL),"hanging frame doesn't lock empty sill")
	check(not decor.accepts(CHEST,Vector3i.DOWN),"no ceiling chests")
	for path in [live.path,inv.save_path_override,w._seed_save_dir(),w._save_base]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	w.free()
	for i in 20:
		OS.delay_msec(12)
		await process_frame
	print("WINDOW_FIT_FAIL" if failed else "WINDOW_FIT_OK")
	quit(1 if failed else 0)
