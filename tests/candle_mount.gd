extends "res://tests/build_preview_test.gd"

func run() -> void:
	w.streaming = false
	w._save_base = "user://build_preview_%s" % Time.get_ticks_usec()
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
	for x in range(6,11):
		for z in range(4,9): WorldGen.set_block(w.rd,x,8,z,Blocks.Id.STONE)
	live.set_physics_process(false)
	live.set_process(false)
	cam.look_at(Vector3(8.5,9,6.5))
	set_meta("audio_probe", true)
	var cues := preload("res://scripts/play_audio.gd").deadlines
	var decor := live.decor
	var feet := w.player.position-Vector3.UP*.85
	var top := str(CELL+Vector3i.UP)
	var wall := Vector3i(7,10,5)
	var side := str(wall+Vector3i.BACK)
	inv.add(518)
	inv.select_item(518)
	check(decor.place(518,CELL,Vector3.FORWARD,feet),"table")
	await physics_frame
	await physics_frame
	var table := decor.box_for(decor.records[str(CELL)])
	inv.add(525,5)
	inv.select_item(525)
	cam.look_at(table.get_center()-Vector3.UP*.25)
	tick(2)
	check(decor.current_id != 525 or not decor.valid,"not through table side")
	cam.look_at(Vector3(8.5,table.end.y,6.5))
	tick(35)
	check(decor.current_id==525 and decor.valid and decor.preview_cell==CELL+Vector3i.UP,"table preview")
	var pose := decor.ghost.transform if decor.ghost else Transform3D.IDENTITY
	click(true,MOUSE_BUTTON_RIGHT)
	click(false,MOUSE_BUTTON_RIGHT)
	check(decor.pieces.has(top) and decor.pieces[top].transform.is_equal_approx(pose),"table placement")
	check(inv.count_of(525)==4 and cues.has("mining.placement"),"one debit and cue")
	if decor.pieces.has(top):
		check(is_equal_approx(decor.box_for(decor.records[top]).position.y,table.end.y),"sits on wood")
		check(not decor.take(str(CELL)),"lift candles first")
		check(not decor.place(525,CELL+Vector3i.UP,Vector3.FORWARD,feet),"no duplicate")
	WorldGen.set_block(w.rd,wall.x,wall.y,wall.z,Blocks.Id.STONE)
	for face in [Vector3i.RIGHT,Vector3i.LEFT,Vector3i.FORWARD,Vector3i.BACK]:
		check(decor.preview(525,wall+face,Vector3.FORWARD,feet,face),"wall preview "+str(face))
	check(not decor.accepts(525,Vector3i.DOWN),"no hanging candles")
	cam.look_at(Vector3(7.5,10.5,5.99))
	tick(35)
	check(decor.current_id==525 and decor.valid and str(decor.preview_cell)==side,"aim at wall")
	pose = decor.ghost.transform if decor.ghost else Transform3D.IDENTITY
	click(true,MOUSE_BUTTON_RIGHT)
	click(false,MOUSE_BUTTON_RIGHT)
	check(decor.pieces.has(side) and decor.pieces[side].transform.is_equal_approx(pose),"wall placement")
	check(inv.count_of(525)==3 and decor.supports(wall),"wall mount protected")
	decor.stream(Vector3.ONE*200)
	await process_frame
	decor.stream(feet)
	for key in [side,top]:
		check(decor.pieces.has(key) and not decor.pieces[key].find_children("*","OmniLight3D",true,false).is_empty(),"relit "+key)
	if "--proof" in OS.get_cmdline_user_args(): await proof(cam)
	if decor.pieces.has(side):
		check(decor.pieces[side].mesh.get_surface_count()>decor.Gear.model(525).get_surface_count(),"bracket")
		check(decor.take(side) and not decor.supports(wall),"remove sconce")
	check(decor.take(top) and decor.take(str(CELL)) and inv.count_of(525)==5,"recover all")
	for path in [live.path, inv.save_path_override, w._seed_save_dir(), w._save_base]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	w.free()
	# Allow the audio thread to release pending Ogg playbacks at fixed FPS.
	for i in 20:
		OS.delay_msec(12)
		await process_frame
	print("CANDLE_MOUNT_FAIL" if failed else "CANDLE_MOUNT_OK")
	quit(1 if failed else 0)

func plank(pos: Vector3, dims: Vector3, hex: String) -> void:
	var board := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = dims
	board.mesh = shape
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(hex)
	board.material_override = mat
	board.position = pos
	w.add_child(board)

func proof(cam: Camera3D) -> void:
	w._build_preview.clear(w)
	w._living.label.hide()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("889ccc")
	env.ambient_light_energy = .23
	cam.environment = env
	for i in 16:
		plank(Vector3(8,8.12+i*.25,5.90),Vector3(9,.244,.2),["835338","7c4e31","794b36"][i%3])
		plank(Vector3(8,8.9,6.125+i*.25),Vector3(9,.2,.244),["765543","714e3a"][i%2])
	for x in [6.85,9.7]: plank(Vector3(x,10.5,6.08),Vector3(.2,3,.16),"53382a")
	cam.global_position = Vector3(8.99,10.52,8.87)
	cam.fov = 48
	cam.look_at(Vector3(8.08,10.08,6.42))
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png("user://candles.png")==OK,"lighting capture")
	print(ProjectSettings.globalize_path("user://candles.png"))
