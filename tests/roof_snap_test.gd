extends "res://tests/roof_edge_test.gd"

const SLATE := 839
const CENTER := Vector3(8.5,9,6.5)

func point(cam: Camera3D, target: Vector3, view: Vector3) -> void:
	cam.global_position = target + view
	cam.look_at(target)
	tick(1)

func run() -> void:
	w.streaming = false
	w._save_base = "user://roof_snap_%s" % Time.get_ticks_usec()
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
	inv.add(SLATE, 5)
	inv.select_item(SLATE)
	check(decor.place(SLATE, CELL, Vector3.FORWARD, Vector3.ZERO), "fishscale starter")
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -30, 0)
	w.add_child(sun)
	await physics_frame
	await physics_frame
	var course := CENTER + Vector3(0, .5, .09)
	var angles := [Vector3(0, 2, 2), Vector3(2, 1, 2), Vector3(-2, 1, 2),
		Vector3(2, 3, -1), Vector3(-2, 3, -1), Vector3(0, 4, .1)]
	for view in angles:
		point(cam, course, view)
		check(decor.current_id == -1, "center clear %s" % view)
		for side in [-1, 1]:
			for offset in [.21, .29, .44]:
				point(cam, course + Vector3.RIGHT * offset * side, view)
				check(decor.current_id == SLATE and decor.valid and decor.preview_cell == CELL + Vector3i.RIGHT * side,
					"view %s side %d offset %.2f" % [view, side, offset])
	point(cam, course + Vector3.RIGHT * .24, Vector3(1, 1, 2))
	await photo("snap")
	check(inv.count_of(SLATE) == 4 and cues.is_empty(), "silent free previews")
	place_click()
	check(decor.records.has(str(CELL + Vector3i.RIGHT)) and inv.count_of(SLATE) == 3 and cues.has("mining.placement"), "right snap costs one")
	await physics_frame
	await physics_frame
	# Cross the empty space above the right panel before hitting the left end.
	point(cam, course - Vector3.RIGHT * .26, Vector3(3, 1, 1))
	check(decor.valid and decor.current_id == SLATE and decor.preview_cell == CELL + Vector3i.LEFT, "oblique through adjacent bounds")
	point(cam, course, Vector3(0, 2, 2))
	check(decor.current_id == -1, "center remains neutral even with one end open")
	point(cam, course + Vector3.RIGHT * .31, Vector3(0, 2, 2))
	check(not decor.valid or decor.current_id == -1, "don't redirect occupied seam")
	point(cam, course - Vector3.RIGHT * .09, Vector3(0, 2, 2))
	check(decor.valid and decor.current_id == SLATE and decor.preview_cell == CELL + Vector3i.LEFT, "favor open end near center")
	cues.clear()
	var target := course - Vector3.RIGHT * .24
	point(cam, target, Vector3(0, 0, 7.5))
	place_click()
	check(decor.current_id == -1 and inv.count_of(SLATE) == 3, "outside reach")
	WorldGen.set_block(w.rd, 8, 9, 8, Blocks.Id.STONE)
	point(cam, target, Vector3(0, 0, 3))
	place_click()
	check(decor.current_id == -1 and inv.count_of(SLATE) == 3, "wall blocks snap")
	WorldGen.set_block(w.rd, 8, 9, 8, Blocks.Id.AIR)
	point(cam, target, Vector3(0, 1, 2))
	WorldGen.set_block(w.rd, 7, 9, 6, Blocks.Id.STONE)
	place_click()
	check(inv.count_of(SLATE) == 3 and cues.is_empty(), "clearance rechecked on click")
	WorldGen.set_block(w.rd, 7, 9, 6, Blocks.Id.AIR)
	WorldGen.set_block(w.rd, 7, 8, 6, Blocks.Id.PLANKS)
	# The two callers can pass roof_look to the normal floor planner instead
	# of the camera direction. Exercise the handoff from a side-on view.
	point(cam, target, Vector3(-2, 1, 1))
	var ray := preload("res://scripts/roof_edge.gd").aim(w, cam, SLATE, {})
	var aligned := decor.plan(SLATE, CELL + Vector3i.LEFT, ray.get("roof_look", -cam.global_basis.z))
	check(Basis(Vector3.UP, aligned[4]).is_equal_approx(decor.pieces[str(CELL)].basis), "side view alignment hint")
	check(decor.ghost.basis.is_equal_approx(decor.pieces[str(CELL)].basis), "side-on preview follows course")
	check(decor.valid and w._build_preview.rotatable and not "overhang" in w._build_preview.prompt, "supported snap uses floor")
	for turn in 4:
		click(true)
		click(false)
		tick(1)
		check(decor.turns == (turn + 1) % 4 and decor.ghost.basis.is_equal_approx(Basis(Vector3.UP, (turn + 1) * PI / 2)), "floor turn %d" % turn)
	var pose := decor.ghost.transform
	check(pose.basis.is_equal_approx(decor.pieces[str(CELL)].basis), "supported run aligned")
	place_click()
	var left := str(CELL + Vector3i.LEFT)
	check(decor.records.has(left) and inv.count_of(SLATE) == 2, "left end costs one")
	check(decor.records.has(left) and not decor.supports_by_key.has(left) and decor.records[left].size() == 5, "no false overhang mount")
	check(decor.pieces.has(left) and decor.pieces[left].transform.is_equal_approx(pose), "committed preview transform")
	w._build_preview.clear(w)
	await photo("both")
	# Rotate a starter once, then build along its new axis without more turns.
	var start := Vector3i(12, 9, 6)
	var base := Vector3(start) + Vector3(.5, 0, .5)
	for i in 4:
		WorldGen.set_block(w.rd, start.x, start.y - 1, start.z - i, Blocks.Id.PLANKS)
	inv.add(SLATE, 2)
	point(cam, base, Vector3(0, 2, 2))
	click(true)
	click(false)
	var rotated := Basis(Vector3.UP, PI * .5)
	check(decor.valid and decor.preview_cell == start and decor.ghost.basis.is_equal_approx(rotated), "rotated starter preview")
	place_click()
	check(decor.pieces.has(str(start)) and decor.pieces[str(start)].basis.is_equal_approx(rotated), "rotated starter placed")
	for step in range(1, 3):
		await physics_frame
		await physics_frame
		var end_cell := start + Vector3i.FORWARD * step
		var edge := base + Vector3.FORWARD * (step - 1) + rotated * Vector3(.3, .5, .09)
		point(cam, edge, Vector3(2, 2, 0))
		check(decor.valid and w._build_preview.rotatable and decor.preview_cell == end_cell and decor.ghost.basis.is_equal_approx(rotated), "supported preview %d inherits starter yaw" % step)
		place_click()
		var key := str(end_cell)
		check(decor.pieces.has(key) and decor.records[key].size() == 5 and decor.pieces[key].basis.is_equal_approx(rotated), "supported placement %d inherits starter yaw" % step)
	await physics_frame
	await physics_frame
	point(cam, base + Vector3.FORWARD * 2 + rotated * Vector3(.3, .5, .09), Vector3(2, 2, 0))
	click(true)
	click(false)
	tick(1)
	check(decor.valid and decor.ghost.basis.is_equal_approx(Basis(Vector3.UP, PI)), "new click rotates inherited preview once")
	place_click()
	var last := str(start + Vector3i.FORWARD * 3)
	check(decor.pieces.has(last) and decor.pieces[last].basis.is_equal_approx(Basis(Vector3.UP, PI)), "commit intentional turn")
	for path in [live.path, inv.save_path_override, w._seed_save_dir(), w._save_base]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	w.free()
	# Allow the audio thread to release pending Ogg playbacks at fixed FPS.
	for i in 20:
		OS.delay_msec(12)
		await process_frame
	print("ROOF_SNAP_FAIL" if failed else "ROOF_SNAP_OK")
	quit(1 if failed else 0)