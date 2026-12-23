extends SceneTree
## Full world boot, mounted terrain, production click edges and mining ticks.
const CELL := Vector3i(8,9,6)
var w := WorldRoot.new()
var failed := false

func _initialize() -> void:
	run.call_deferred()

func fixture_duration(id: int) -> float:
	# The test cell sits in the deep-pressure band. Keep its expected curve independent.
	var base := Items.mining_seconds(id,103)
	if id in [Blocks.Id.STONE,Blocks.Id.COAL_ORE,Blocks.Id.IRON_ORE,Blocks.Id.GOLD_ORE,Blocks.Id.DIAMOND_ORE]:
		return base * (1.0 + .45 * (56.0 - CELL.y) / 52.0)
	return base

func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		print("FAIL ", label)

func click(down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	root.push_input(e, true)
	check(w._lmb_held == down, "mouse edge")

func tick(frames: int) -> void:
	for i in frames: w._m9_tick(1.0/60)

func collect_drops() -> void:
	var start := w.player.position
	w.player.position = Vector3(CELL) + Vector3(.5,.85,.5)
	for i in 20: w._tick_drops(1.0/60)
	w.player.position = start

func capture(label: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	var path := "user://break_" + label + ".png"
	check(root.get_texture().get_image().save_png(path) == OK, path)
	print(ProjectSettings.globalize_path(path))

func run() -> void:
	w.save_root = "user://break_test_%s" % Time.get_ticks_usec()
	w.streaming = false
	w.scripted_drive = false
	w.make_player = true
	w.show_hud = true
	w.walk_window = [0,1,0,1]
	w.spawn_valid = true
	w.spawn_point = Vector3(8.5,9.85,9.2)
	w.rd = preload("res://tests/mesher_test.gd")._blank_rd()
	for x in 16:
		for z in 16: WorldGen.set_block(w.rd,x,8,z,Blocks.Id.STONE)
	WorldGen.set_block(w.rd,8,9,6,Blocks.Id.STONE)
	WorldRoot.set_ray_world(w.rd)
	root.add_child(w)
	w.set_physics_process(false)
	w.player.external_drive = true
	w.player.set_physics_process(false)
	w._living = preload("res://scripts/living_world.gd").new()
	w.add_child(w._living)
	w._living.set_physics_process(false)
	w._living.set_process(false)
	var cam: Camera3D = w.player.get_node("Camera3D")
	var inv := w._inventory
	var d = w._living.decor
	var key := str(CELL)
	tick(1)
	inv.select_item(103)
	cam.look_at(Vector3(CELL)+Vector3.ONE*.5)
	await physics_frame
	await capture("idle")
	click(true)
	var duration := fixture_duration(Blocks.Id.STONE)
	tick(ceili(duration*12))
	check(w._crack.visible and w._mine_progress > .18, "stone starts")
	await capture("stone_early")
	tick(floori(duration*37))
	await capture("stone_late")
	click(false)
	check(not w._crack.visible and w._mine_progress == 0, "release immediately clears voxel")
	click(true)
	tick(ceili(duration*60))
	check(w.get_block_world(8,9,6)==0 and not w._crack.visible, "break stone")
	click(false)
	collect_drops()
	await process_frame
	# Dismantling still uses the unmodified reference time at any altitude.
	duration = Items.mining_seconds(Blocks.Id.STONE,103)
	for id in [508,517,507,700]:
		if DisplayServer.get_name() != "headless": await create_timer(.55).timeout
		inv.add(id)
		if not d.place(id,CELL,Vector3.FORWARD,w.player.position):
			check(false,"place %s" % id)
			continue
		await physics_frame
		var item: MeshInstance3D = d.pieces[key]
		var center := item.global_transform * item.mesh.get_aabb().get_center()
		cam.look_at(center)
		if id == 507:
			inv.storage[key] = [{"id":3,"count":1}]
			var cursor := w._particles._next
			click(true)
			tick(4)
			check(not w._crack.visible and w._particles._next == cursor and d.pieces.has(key), "loaded chest blocked")
			click(false)
			inv.storage.erase(key)
		click(true)
		tick(6)
		cam.look_at(cam.global_position + Vector3(0,1,-1))
		tick(1)
		check(not w._crack.visible and w._dismantle.progress == 0, "look away clears %s" % id)
		cam.look_at(center)
		tick(3)
		click(false)
		check(not w._crack.visible and w._dismantle.progress == 0, "release clears %s" % id)
		click(true)
		tick(ceili(duration*12))
		check(w._crack.visible and w._crack.mesh == item.mesh, "mesh cracks %s" % id)
		await capture("%s_early" % id)
		tick(floori(duration*37))
		check(w._dismantle.progress > .75 and w._crack.visible, "late %s" % id)
		await capture("%s_late" % id)
		var before := w._particles._next
		tick(30)
		if id == 508:
			check(w._particles._pool[before].mesh == preload("res://scripts/block_model.gd").cube(Blocks.Id.PLANKS,0), "oak chips even with pickaxe")
		check(w._particles._next != before and not w._crack.visible and not d.pieces.has(key), "fragments %s" % id)
		click(false)
		await process_frame
		await capture("%s_broken" % id)
	if DisplayServer.get_name() != "headless": await create_timer(.55).timeout
	WorldRoot.torch_cells_ref = w._torch_cells
	w._place_torch(CELL)
	cam.look_at(Vector3(CELL)+Vector3(.5,.28,.5))
	click(true)
	tick(13)
	check(w._crack.visible and w._crack.mesh == w._torch_entities[CELL].get_node("Handle").mesh,"torch handle")
	await capture("torch")
	tick(5)
	click(false)
	check(not w._torch_cells.has(CELL) and not w._crack.visible,"torch complete")
	collect_drops()
	var tested := 0
	for id in range(1,Blocks.COUNT):
		if id == Blocks.Id.WATER: continue
		var render := id in [Blocks.Id.FLOWER_RED,Blocks.Id.SAPLING,Blocks.Id.GLASS,Blocks.Id.LEAF]
		if render and DisplayServer.get_name() != "headless": await create_timer(.55).timeout
		w.edit_block(8,9,6,id)
		cam.look_at(Vector3(CELL)+Vector3.ONE*.5)
		click(true)
		var frames := ceili(fixture_duration(id)*60)
		if render: tick(frames-2)
		else: w._m9_tick((frames-2)/60.0)
		check(w._crack.visible and w._mine_progress > .5,"progress %s" % id)
		if Blocks.is_plant(id):
			check(w._crack.mesh == preload("res://scripts/block_model.gd").cube(id),"only plant silhouette %s" % id)
		if render: await capture(Blocks.NAMES[id])
		var cursor := w._particles._next
		tick(2)
		click(false)
		check(not w._crack.visible and w.get_block_world(8,9,6)==0,"break %s" % id)
		check(cursor != w._particles._next, "voxel fragments %s" % id)
		collect_drops()
		tested += 1
	print("BREAK_VOXELS ", tested)
	for path in [w._living.path,inv.save_path_override,w._seed_save_dir(),w.save_root]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	w.free()
	print("BREAK_FEEDBACK_FAIL" if failed else "BREAK_FEEDBACK_OK")
	quit(1 if failed else 0)
