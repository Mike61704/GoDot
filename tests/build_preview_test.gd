extends SceneTree
## Real input and ray with disposable saves. For rendered checks pass -- <existing output folder>.
class Bench extends WorldRoot:
	var breaks := 0
	func _ready() -> void:
		set_physics_process(false)
		set_process(false)
	func _break_mine(_cell: Vector3i, _id: int) -> void:
		breaks += 1
		_mine_cancel()

var w := Bench.new()
var failed := false
const CELL := Vector3i(8,9,6)
const CHEST := 507

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		print("FAIL ", label)

func click(down: bool, button := MOUSE_BUTTON_LEFT, shift := false) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.shift_pressed = shift
	e.pressed = down
	root.push_input(e, true)


func tick(frames: int) -> void:
	for i in frames: w._m9_tick(1.0/60)
	w._process(0.0)

func capture(tag: String, green := true) -> void:
	if OS.get_cmdline_user_args().is_empty(): return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var pixels := 0
	for y in range(image.get_height() / 4, image.get_height() * 3 / 4):
		for x in range(image.get_width() / 4, image.get_width() * 3 / 4):
			var c := image.get_pixel(x,y)
			if (c.g - c.r if green else c.r - c.g) > .18: pixels += 1
	check(pixels > 50, tag + " visible color")
	var path := OS.get_cmdline_user_args()[0].path_join("build_preview_" + tag + ".png")
	check(image.save_png(path) == OK, tag + " save")
	print(tag, " pixels=", pixels)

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
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = BoxMesh.new()
	floor_mesh.scale = Vector3(5,1,5)
	floor_mesh.position = Vector3(8.5,8.5,6.5)
	w.add_child(floor_mesh)
	var torch := Items.find_entity("torch")
	for id in [Blocks.Id.PLANKS, torch]:
		inv.add(id)
		inv.select_item(id)
		tick(1)
		var ghost := w.get_node_or_null("BuildGhost") as MeshInstance3D
		check(ghost != null and ghost.visible and ghost.position.floor() == Vector3(CELL), "green at cell " + str(id))
		await capture("torch" if id == torch else "block")
		cam.look_at(Vector3(8.5,12,6.5))
		tick(1)
		check(not ghost or not ghost.visible, "miss clears ghost")
		cam.look_at(Vector3(8.5,9,6.5))
	inv.add(CHEST)
	inv.select_item(CHEST)
	tick(1)
	check(decor.valid and decor.preview_cell == CELL, "real ray shows valid chest")
	await capture("chest")
	click(true)
	tick(2)
	click(false)
	check(decor.turns == 1 and not w._swing.is_swinging() and w.breaks == 0, "left rotates without striking")
	check(not cues.has("mining.placement"), "rotation silent")
	check("Shift+LMB" in live.label.text, "mining guidance")
	var key := InputEventKey.new()
	key.keycode = Bindings.key("rotate")
	for i in 3:
		key.pressed = true
		root.push_input(key, true)
		key.pressed = false
		root.push_input(key, true)
	check(decor.turns == 0, "bound rotate wraps at four")
	click(true, MOUSE_BUTTON_LEFT, true)
	tick(4)
	check(w._mine_t > 0 and not decor.ghost.visible, "Shift-left mines through preview")
	w.player.inventory_open = true
	tick(1)
	w.player.inventory_open = false
	tick(1)
	check(not w._lmb_held and w._mine_t == 0 and decor.ghost.visible, "panel cancels missing release")
	click(false)
	tick(35)
	click(true, MOUSE_BUTTON_LEFT, true)
	tick(2)
	inv.select_item(Blocks.Id.PLANKS)
	tick(1)
	check(not w._lmb_held and w._mine_t == 0, "switch cancels held mine")
	click(false)
	inv.select_item(CHEST)
	tick(35)
	var pose: Transform3D = decor.ghost.transform
	click(true, MOUSE_BUTTON_RIGHT)
	click(false, MOUSE_BUTTON_RIGHT)
	check(decor.pieces.has(str(CELL)) and pose.is_equal_approx(decor.pieces[str(CELL)].transform), "right commits pose")
	check(inv.count_of(CHEST) == 0 and cues.has("mining.placement"), "one debit and placement cue")
	cues.clear()
	inv.select_item(Blocks.Id.PLANKS)
	tick(1)
	check(w._build_preview.prompt == "Blocked", "piece occupies cell")
	await capture("blocked", false)
	click(true, MOUSE_BUTTON_RIGHT)
	click(false, MOUSE_BUTTON_RIGHT)
	check(inv.count_of(Blocks.Id.PLANKS) == 1 and not cues.has("mining.placement"), "blocked is free and silent")
	for id in [Blocks.Id.PLANKS, torch]:
		var x := 7 if id == torch else 9
		cam.look_at(Vector3(x + .5,9,6.5))
		inv.select_item(id)
		tick(1)
		var shown: Transform3D = w._build_preview.ghost.transform
		cues.clear()
		click(true, MOUSE_BUTTON_RIGHT)
		click(false, MOUSE_BUTTON_RIGHT)
		check(inv.count_of(id) == 0 and cues.has("mining.placement"), "successful commit " + str(id))
		if id == torch:
			var slot := Vector3i(x,9,6)
			check(w._torch_entities.has(slot) and shown.is_equal_approx(w._torch_entities[slot].transform), "torch pose")
		else:
			check(w.get_block_world(x,9,6) == id, "voxel at ghost")
		tick(1)
		check(not w._build_preview.ghost.visible, "empty slot clears ghost")
	inv.set_creative(true)
	inv.pick(CHEST)
	WorldGen.set_block(w.rd,8,10,5,Blocks.Id.STONE)
	cam.look_at(Vector3(8.5,10.5,5.5))
	tick(1)
	check(w._build_preview.prompt.begins_with("Blocked"), "unsupported wall mount red")
	click(true)
	tick(1)
	click(false)
	check(w.breaks == 0 and decor.turns == 1, "invalid free-standing shape rotates without creative break")
	inv.pick(828)
	tick(1)
	check(decor.eave_snapped() and not w._build_preview.rotatable and "Wall" in w._build_preview.prompt, "side eave faces wall")
	await capture("eave")
	var initial := decor.records.size()
	live.guarding = true
	click(true, MOUSE_BUTTON_RIGHT)
	click(false, MOUSE_BUTTON_RIGHT)
	live.guarding = false
	check(decor.records.size() == initial, "guard prevents placement")
	cam.global_position.z = 12.8
	tick(1)
	check(decor.ghost.visible, "far wall in range")
	live.add_actor("target", "enemy", "zombie", Vector3(8.5,9.5,7))
	tick(1)
	check(not live.strike(cam,7,false) and not decor.ghost.visible, "far actor blocks building but not melee target")
	click(true, MOUSE_BUTTON_RIGHT)
	click(false, MOUSE_BUTTON_RIGHT)
	check(decor.records.size() == initial, "no far actor placement")
	cam.global_position.z = 9.5
	live.actors.target.node.position.z = 8
	tick(1)
	check(not decor.ghost.visible and not w._build_preview.ghost.visible, "actor takes priority")
	var pieces := decor.records.size()
	click(true, MOUSE_BUTTON_RIGHT)
	click(false, MOUSE_BUTTON_RIGHT)
	check(decor.records.size() == pieces, "no invisible placement through actor")
	inv.pick(CHEST)
	tick(1)
	var before: int = decor.turns
	click(true)
	click(false)
	tick(38)
	check(decor.turns == before and live.actors.target.hp < live.actors.target.max_hp, "tap hits actor with piece selected")
	for path in [live.path, inv.save_path_override, w._seed_save_dir(), w._save_base]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	w.free()
	# Allow the audio thread to release pending Ogg playbacks at fixed FPS.
	for i in 20:
		OS.delay_msec(12)
		await process_frame
	print("BUILD_PREVIEW_FAIL" if failed else "BUILD_PREVIEW_OK")
	quit(1 if failed else 0)