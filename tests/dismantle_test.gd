extends SceneTree
## Real input, furniture, mining clock and save paths; no terrain streaming.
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

func click(down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	root.push_input(e, true)
	check(w._lmb_held == down, "mouse edge")

func tick(frames: int) -> void:
	for i in frames: w._m9_tick(1.0/60)

func run() -> void:
	w.streaming = false
	w._save_base = "user://dismantle_%s" % Time.get_ticks_usec()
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
	for x in range(6,11):
		for z in range(4,9): WorldGen.set_block(w.rd,x,8,z,Blocks.Id.STONE)
	WorldGen.set_block(w.rd,8,9,4,Blocks.Id.DIRT)
	inv.add(108)
	inv.select_item(108)
	inv.add(CHEST)
	var d := live.decor
	check(d.place(CHEST,CELL,Vector3.FORWARD,w.player.position), "place chest")
	check(d.target(cam) == str(CELL), "pickup target")
	live.save()
	set_meta("audio_probe", true)
	var cues := preload("res://scripts/play_audio.gd").deadlines
	var key := str(CELL)
	var wall := Node3D.new()
	w.add_child(wall)
	preload("res://scripts/village_homes.gd").collider(wall, Vector3(8.5,9.5,8), Vector3.ONE)
	live.set_physics_process(false)
	live.set_process(false)
	await physics_frame  # Register wall before querying direct_space_state.
	click(true)
	tick(160)
	click(false)
	check(d.records.has(key) and w.breaks == 0, "solid scene wall occludes chest and terrain")
	wall.free()
	WorldGen.set_block(w.rd,8,9,8,Blocks.Id.STONE)
	click(true)
	tick(160)
	click(false)
	check(d.records.has(key), "voxel wall occludes chest")
	WorldGen.set_block(w.rd,8,9,8,Blocks.Id.AIR)
	cam.global_position.z += WorldRoot.REACH
	click(true)
	tick(160)
	click(false)
	check(d.records.has(key), "out of reach")
	cam.global_position.z -= WorldRoot.REACH
	var stack := [{"id": Blocks.Id.DIRT, "count": 5}]
	inv.storage[key] = stack.duplicate(true)
	for creative in [false, true]:
		inv.set_creative(creative)
		click(true)
		tick(160)
		click(false)
		check(d.records.has(key) and inv.storage.get(key) == stack and live.message.contains("Empty storage"), "keep storage contents")
	inv.set_creative(false)
	inv.storage.erase(key)
	var filler := inv.add(Blocks.Id.DIRT, 10000)
	click(true)
	tick(160)
	click(false)
	check(d.records.has(key) and inv.count_of(CHEST)==0 and live.message=="Inventory full", "full inventory preserves object")
	check(not cues.has("mining.log_break"), "no reward cue on refusal")
	inv.remove(Blocks.Id.DIRT, filler)
	click(true)
	tick(30)
	click(false)
	click(true)
	tick(30)
	check(d.records.has(key), "release resets progress even between ticks")
	click(false)
	click(true)
	tick(48)
	check(d.records.is_empty(), "axe speeds recovery")
	tick(240)
	click(false)
	check(d.records.is_empty() and inv.count_of(CHEST)==1, "recover chest once")
	check(w.breaks==0, "never mine through chest or continue after removal")
	var saved = JSON.parse_string(FileAccess.get_file_as_string(live.path))
	var restored := PlayerInventory.new()
	restored.ensure_ready()
	check(saved.furniture.is_empty() and restored.load_from_disk(inv.save_path_override) and restored.count_of(CHEST)==1, "reload recovered chest")
	restored.free()
	check(cues.has("mining.log_hit") and cues.has("mining.log_break"), "real contact and completion cues")
	await process_frame  # Let take() free the old collider before rebuilding.
	inv.add(504)
	inv.add(103)
	inv.select_item(103)
	check(d.place(504,CELL,Vector3.FORWARD,w.player.position), "place crafting table")
	WorldGen.set_block(w.rd,8,9,4,Blocks.Id.AIR)
	click(true)
	tick(100)
	click(false)
	check(inv.count_of(504)==1 and d.records.is_empty(), "pickaxe works without backing voxel")
	check(cues.has("mine.stone.contact") and cues.has("mining.stone_break"), "pickaxe cues")
	await process_frame
	inv.set_creative(true)
	check(d.place(CHEST,CELL,Vector3.FORWARD,w.player.position), "creative placement")
	WorldGen.set_block(w.rd,8,9,4,Blocks.Id.DIRT)
	click(true)
	tick(1)
	check(d.records.is_empty() and inv.count_of(CHEST)==1, "creative instant, no duplicate")
	tick(30)
	click(false)
	check(w.breaks==0, "creative hold consumed")
	click(true)
	tick(1)
	click(false)
	check(w.breaks==1, "new click reaches backing block")
	await process_frame
	inv.set_creative(false)
	check(d.place(CHEST,CELL,Vector3.FORWARD,w.player.position), "re-place chest")
	for code in [KEY_SHIFT, Bindings.key("interact"), Bindings.key("interact"), KEY_SHIFT]:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = not Input.is_key_pressed(code)
		Input.parse_input_event(e)
		Input.flush_buffered_events()
	check(d.records.is_empty() and inv.count_of(CHEST)==1, "Shift+interact still picks up")
	for path in [live.path, inv.save_path_override, w._seed_save_dir(), w._save_base]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	w.free()
	# Allow the audio thread to release pending Ogg playbacks at fixed FPS.
	for i in 20:
		OS.delay_msec(12)
		await process_frame
	print("DISMANTLE_FAIL" if failed else "DISMANTLE_OK")
	quit(1 if failed else 0)
