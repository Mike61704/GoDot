extends "res://tests/build_preview_test.gd"

func place_click() -> void:
	click(true, MOUSE_BUTTON_RIGHT)
	click(false, MOUSE_BUTTON_RIGHT)

func photo(tag: String) -> void:
	if OS.get_cmdline_user_args().is_empty(): return
	await RenderingServer.frame_post_draw
	var path := OS.get_cmdline_user_args()[0].path_join("roof_edge_" + tag + ".png")
	check(root.get_texture().get_image().save_png(path) == OK, tag + " save")

func run() -> void:
	w.streaming = false
	w._save_base = "user://roof_edge_%s" % Time.get_ticks_usec()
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
	var cam: Camera3D = w.player.get_node("Camera3D")
	cam.global_position = Vector3(8.5,10.5,9.5)
	live.set_physics_process(false)
	live.set_process(false)
	var decor := live.decor
	set_meta("audio_probe", true)
	var cues := preload("res://scripts/play_audio.gd").deadlines
	WorldGen.set_block(w.rd,8,8,6,Blocks.Id.PLANKS)
	inv.add(598, 4)
	inv.select_item(598)
	check(decor.place(598,CELL,Vector3.RIGHT,Vector3.ZERO), "place original roof")
	cam.global_position = Vector3(8.5,9.6,10)
	cam.look_at(Vector3(8.5,9.6,6.5))
	await physics_frame
	await physics_frame
	var wall := MeshInstance3D.new()
	wall.mesh = BoxMesh.new()
	wall.position = Vector3(8.5,8.5,6.5)
	w.add_child(wall)
	var sunlight := DirectionalLight3D.new()
	sunlight.rotation_degrees = Vector3(-35,30,0)
	w.add_child(sunlight)
	decor.turns = 1
	await photo("before")
	tick(1)
	var front := str(CELL + Vector3i.BACK)
	check(decor.current_id == 598 and decor.valid and str(decor.preview_cell) == front, "preview unsupported front edge")
	check(not w._build_preview.rotatable and not cues.has("mining.placement"), "silent fixed snap")
	await photo("preview")
	var pose := decor.ghost.transform if decor.ghost else Transform3D.IDENTITY
	WorldGen.set_block(w.rd,8,10,7,Blocks.Id.STONE)
	place_click()
	check(not decor.records.has(front) and inv.count_of(598)==3 and cues.is_empty(), "recheck clearance on click")
	WorldGen.set_block(w.rd,8,10,7,Blocks.Id.AIR)
	place_click()
	check(decor.records.has(front) and inv.count_of(598)==2 and cues.has("mining.placement"), "right click places one slate")
	cues.clear()
	await physics_frame
	await physics_frame
	w._build_preview.clear(w)
	await photo("placed")
	var initial := cam.global_transform
	cam.global_position = Vector3(6.1,10.7,9.7)
	cam.look_at(Vector3(8.5,9.3,7))
	await photo("side")
	cam.global_transform = initial
	tick(1)
	check(not decor.valid and "Blocked" in w._build_preview.prompt, "second overhang blocked")
	place_click()
	check(decor.records.size()==2 and inv.count_of(598)==2 and cues.is_empty(), "no bridge or failed cue")
	check(not decor.take(str(CELL)), "parent protected")
	decor.stream(Vector3(200,10,10))
	decor.setup(w, JSON.parse_string(FileAccess.get_file_as_string(live.path)))
	decor.stream(w.player.position)
	check(decor.pieces.has(front) and decor.pieces[front].transform.is_equal_approx(pose), "save and remount exact pose")
	check(decor.pieces[str(CELL)].has_node("GableFront") and not decor.pieces[front].has_node("GableFront"), "infill stays on wall")
	check(not decor.take(str(CELL)) and cues.is_empty(), "parent still protected after reload")
	check(decor.supports(CELL+Vector3i.DOWN) and not decor.supports(CELL+Vector3i.BACK+Vector3i.DOWN), "only original needs floor")
	cam.global_position = Vector3(8.5,9.6,3)
	cam.look_at(Vector3(8.5,9.6,6.5))
	await physics_frame
	await physics_frame
	WorldGen.set_block(w.rd,8,9,4,Blocks.Id.STONE)
	place_click()
	check(decor.records.size()==2 and cues.is_empty(), "opaque voxel blocks snap")
	WorldGen.set_block(w.rd,8,9,4,Blocks.Id.AIR)
	live.add_actor("guard", "enemy", "zombie", Vector3(8.5,9,4.5))
	tick(1)
	place_click()
	check(decor.records.size()==2 and not decor.ghost.visible and cues.is_empty(), "actor blocks snap")
	live.actors.guard.node.position.x += 10
	tick(1)
	place_click()
	var back := str(CELL + Vector3i.FORWARD)
	check(decor.records.has(back) and inv.count_of(598)==1, "back edge")
	check(decor.take(front) and decor.take(back) and decor.take(str(CELL)) and inv.count_of(598)==4, "recover each piece once")
	for id in [710, 839, 829, 1208]:
		await physics_frame
		await physics_frame
		inv.add(id,2)
		inv.select_item(id)
		check(decor.place(id,CELL,Vector3.FORWARD,Vector3.ZERO), "original slope %d" % id)
		await physics_frame
		await physics_frame
		decor.turns = 0
		# Aim into the third course, away from the gaps between shakes.
		cam.global_position = Vector3(8.54,9.42,3)
		tick(1)
		place_click()
		check(decor.records.has(back) and inv.count_of(id)==0, "rotated slope %d" % id)
		check(decor.take(back) and decor.take(str(CELL)), "recover slope %d" % id)
		decor.turns = 1
	for path in [live.path, inv.save_path_override, w._seed_save_dir(), w._save_base]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	w.free()
	# Allow the audio thread to release pending Ogg playbacks at fixed FPS.
	for i in 20:
		OS.delay_msec(12)
		await process_frame
	print("ROOF_EDGE_FAIL" if failed else "ROOF_EDGE_OK")
	quit(1 if failed else 0)