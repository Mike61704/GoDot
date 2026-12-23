extends SceneTree
## Real input dispatch, world tick, living actors and inventory on disposable terrain.
class RangeWorld extends WorldRoot:
	func _ready() -> void:
		set_physics_process(false)
		set_process(false)

var w := RangeWorld.new()
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		print("FAIL ", label)

func click(down: bool, button := MOUSE_BUTTON_RIGHT) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = down
	root.push_input(event, true)

func key(code := KEY_R) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)

func tick(frames: int) -> void:
	for i in frames: w._m9_tick(1.0/60)


func capture(label: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	var path := "user://archery_" + label + ".png"
	check(root.get_texture().get_image().save_png(path) == OK, "save " + label)
	print(ProjectSettings.globalize_path(path))

func run() -> void:
	w.streaming = false
	w._save_base = "user://archery_%s" % Time.get_ticks_usec()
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
	live.set_physics_process(false)
	live.set_process(false)
	set_meta("audio_probe", true)
	var cues := preload("res://scripts/play_audio.gd").deadlines
	w._spawn_arm_view()
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, -155, 0)
	w.add_child(sun)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	ground.scale = Vector3.ONE * 10
	ground.position = Vector3(8.5,8,6.5)
	w.add_child(ground)
	await physics_frame
	live.add_actor("z","enemy","zombie",Vector3(8.5,8,6.5))
	var target: Dictionary = live.actors.z
	inv.add(205)
	inv.select_item(205)
	inv.add(206, 3)
	var hp: int = target.hp
	click(true, MOUSE_BUTTON_LEFT)
	tick(24)
	click(false, MOUSE_BUTTON_LEFT)
	check(target.hp == hp and inv.count_of(206) == 3, "no left-click hitscan")
	await capture("idle")
	key()
	click(true)
	tick(90)
	await capture("bow")
	check(not cues.has("combat.bow"), "no release sound on hold")
	check(inv.count_of(206) == 3, "no debit before release")
	click(false)
	check(target.hp == hp and inv.count_of(206) == 2, "release spends once without instant damage")
	check(cues.has("combat.bow"), "release cue")
	tick(12)
	check(target.hp == hp - live.attack_power(205), "delayed bow damage")
	var bow = w._archery
	inv.add(571)
	inv.select_item(571)
	key()
	tick(1)
	check(w._arm_view._archery._arrow.visible, "nocked on first frame of weapon switch")
	click(true)
	tick(30)
	var novice: float = bow.charge
	check(novice > 0 and novice < .5, "crossbow draws more slowly")
	var slot := inv.selected_index()
	key(KEY_1)
	key(KEY_1 + slot)
	click(false)
	check(bow.shots.is_empty() and inv.count_of(206) == 2, "quick swap cancels before next physics tick")
	live.gain_xp(125)
	key()
	click(true)
	tick(30)
	check(bow.charge > novice, "earned XP accelerates draw")
	w._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	click(false)
	check(bow.shots.is_empty() and not bow.loaded, "focus loss cancels")
	for reason in ["guard", "menu", "left"]:
		key()
		click(true)
		tick(30)
		live.guarding = reason == "guard"
		w.player.inventory_open = reason == "menu"
		if reason == "left":
			click(true, MOUSE_BUTTON_LEFT)
			click(false, MOUSE_BUTTON_LEFT)
		tick(1)
		live.guarding = false
		w.player.inventory_open = false
		click(false)
		check(bow.shots.is_empty() and not bow.loaded, reason + " cancels")
	SettingsStore.current()["keys/eat"] = KEY_Y
	key()
	tick(1)
	check(not bow.loaded and "Y" in bow.prompt, "remapped label and old key disabled")
	key(KEY_Y)
	check(bow.loaded, "remapped nock")
	click(true)
	tick(90)
	WorldGen.set_block(w.rd,8,9,8,Blocks.Id.STONE)
	hp = target.hp
	click(false)
	tick(15)
	check(target.hp == hp and inv.count_of(206) == 1 and bow.shots.is_empty(), "voxel cover")
	WorldGen.set_block(w.rd,8,9,8,Blocks.Id.AIR)
	var wall := Node3D.new()
	w.add_child(wall)
	preload("res://scripts/village_homes.gd").collider(wall,Vector3(8.5,9.5,8),Vector3(2,2,.05))
	await physics_frame
	inv.add(206)
	key(KEY_Y)
	click(true)
	tick(90)
	click(false)
	tick(15)
	check(target.hp == hp and inv.count_of(206) == 1 and bow.shots.is_empty(), "thin scene cover")
	wall.free()
	target.node.position = Vector3(8.5,8,1.5)
	target.hp = live.attack_power(571)
	var xp: int = live.xp
	key(KEY_Y)
	click(true)
	tick(90)
	if DisplayServer.get_name() != "headless": await create_timer(.7).timeout
	await capture("crossbow")
	click(false)
	tick(1)
	check(bow.shots.size() == 1 and not bow.shots[0].node.visible, "no shaft clipping through camera on launch")
	tick(1)
	await capture("flight")
	tick(3)
	if DisplayServer.get_name() != "headless" and not bow.shots.is_empty():
		var side := Camera3D.new()
		w.add_child(side)
		side.global_position = Vector3(10,9.5,6)
		side.look_at(bow.shots[0].node.global_position)
		side.make_current()
		await capture("side")
		cam.make_current()
		side.free()
	check(bow.shots.size() == 1 and bow.shots[0].node.global_position.y < cam.global_position.y, "gravity in flight")
	tick(20)
	check(not live.actors.has("z") and live.xp > xp, "kill beyond melee grants XP")
	check(inv.packs.size() == 1 and inv.packs[0].goods == {"301":1,"312":1}, "exact zombie loot once")
	key(KEY_Y)
	click(true)
	tick(90)
	click(false)
	check(not bow.loaded and bow.shots.is_empty() and inv.count_of(206) == 0, "no arrow, no shot")
	check(inv.save_to_disk() and inv.load_from_disk() and inv.count_of(206) == 0 and inv.packs.size() == 1, "loot and ammo survive reload")
	inv.add(206, 2)
	key(KEY_Y)
	click(true)
	tick(40)
	live.damage(2, "Zombie")
	click(false)
	check(bow.shots.is_empty() and inv.count_of(206) == 2, "injury interrupts draw before release")
	key(KEY_Y)
	click(true)
	tick(40)
	inv.remove(206, 2)
	click(false)
	check(bow.shots.is_empty(), "ammo rechecked at release")
	inv.set_creative(true)
	inv.pick(571)
	key(KEY_Y)
	click(true)
	tick(90)
	click(false)
	check(bow.shots.size() == 1 and inv.count_of(206) == 0, "Creative supply")
	key(Bindings.key("creative"))
	tick(1)
	check(bow.shots.is_empty(), "Creative arrow cannot earn Survival rewards")
	w.free()
	for i in 20:
		OS.delay_msec(12)
		await process_frame
	if not failed: print("ARCHERY_INPUT_OK")
	quit(int(failed))
