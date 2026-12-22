extends "res://tests/touch_controls_test.gd"

func key(code: int) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	for down in [true, false]:
		event.pressed = down
		root.push_input(event, true)

func tick(n: int) -> void:
	for frame in n: world._m9_tick(1.0 / 60)

func shot(tag: String) -> void:
	world.hud._refresh_hotbar()
	world._living._physics_process(0.0)
	if DisplayServer.get_name() == "headless": return
	for i in 3: await RenderingServer.frame_post_draw
	var path := "user://drink512_" + tag + ".png"
	check(root.get_texture().get_image().save_png(path) == OK, tag)
	print(ProjectSettings.globalize_path(path))

func _run() -> void:
	world.show_hud = true
	world.streaming = true
	world.load_radius = 0
	world.world_seed = 1337
	world.save_root = "user://drink512_%d" % Time.get_ticks_usec()
	world.mesh_radius_blocks = 48
	root.add_child(world)
	while world.player_held_by_stream or not world._inv_loaded: await physics_frame
	for frame in 60: await physics_frame
	var inv := world._inventory
	var live = world._living
	var arm := world._arm_view
	world.set_physics_process(false)
	live.set_physics_process(false)
	world.player.external_drive = true
	inv.set_creative(false)
	var slots := inv.snapshot_slots()
	for i in 5: slots[i] = {"id":[577,577,578,350,578][i], "count":1}
	inv.restore_slots(slots)
	inv.select_slot(1)
	live.health = 5
	live.mana = 7.0
	live.until = 0
	tick(2)
	await shot("idle")
	check(live.label.text.contains("Drink"), "drink prompt when selected")
	set_meta("audio_probe", true)
	var cues := preload("res://scripts/play_audio.gd").deadlines
	key(KEY_R)
	tick(15)
	check(not cues.has("potion.drink"), "silent lift")
	check(live.health == 5 and inv.selected_id() == 577, "no early debit")
	var vial: MeshInstance3D = arm._held.get_child(0)
	check(vial.get_surface_override_material(4) != null, "remove stopper before sip")
	await shot("lift")
	key(KEY_R)
	tick(13)
	print("R HP=",live.health," stock=",inv.count_of(577)," message=",live.message)
	check(live.health == 15 and inv.selected_id() != 577 and inv.count_of(577)==1, "heal +10 from selected bottle once")
	check(arm._held_id == 577 and arm._arm_root.position.x < .18, "last bottle retained at lips")
	check(cues.has("potion.drink"), "swallow cue")
	check(get_nodes_in_group("field_sound").any(func(n): return n.stream.resource_path.ends_with("rpg513/drink.ogg")), "recorded drink")
	await shot("sip")
	tick(40)
	check(arm._held_id != 577, "release empty bottle")
	inv.select_slot(2)
	key(KEY_R)
	tick(60)
	print("R mana=",live.mana," message=",live.message)
	check(live.mana == 57 and inv.count_of(578)==1, "restore 50 mana")
	var saved = JSON.parse_string(FileAccess.get_file_as_string(live.path))
	check(saved.health == 15 and saved.mana == 57 and inv.load_from_disk() and inv.count_of(578)==1 and inv.count_of(577)==1, "save reflects both swallows")
	inv.select_slot(4)
	key(KEY_R)
	tick(7)
	live.mana = live.max_mana
	tick(60)
	check(arm._held.get_child(0).get_surface_override_material(4)==null, "restopper canceled drink")
	check(inv.count_of(578)==1 and live.message == "Mana full", "regen before swallow cancels")
	inv.select_slot(0)
	live.health = live.max_health
	cues.erase("potion.drink")
	key(KEY_R)
	tick(30)
	check(live.message == "Health full" and inv.count_of(577)==1 and arm._arm_root.position.is_equal_approx(ArmView.REST), "full health refuses")
	live.health -= 2
	key(KEY_R)
	tick(10)
	key(KEY_4)
	key(KEY_1)
	tick(50)
	check(inv.count_of(577)==1 and live.health==live.max_health-2, "swap cancels")
	SettingsStore.current()["keys/eat"] = KEY_U
	key(KEY_R)
	tick(60)
	check(inv.count_of(577)==1, "old key inert")
	check(not cues.has("potion.drink"), "no false swallow cue")
	pad = world.get_node_or_null("TouchControls")
	if "--touch" in OS.get_cmdline_user_args(): check(pad != null, "touch mounted")
	if pad:
		finger(3, pad.zones.use.get_center())
		finger(3, pad.zones.use.get_center(), false, true)
		tick(40)
		check(inv.count_of(577)==1, "canceled tap")
		finger(4, pad.zones.use.get_center())
		finger(4, pad.zones.use.get_center(), false)
	else: key(KEY_U)
	tick(60)
	check(inv.count_of(577)==0 and live.health==live.max_health and live.message.contains("+2 HP"), "capped heal via remap or touch")
	inv.select_slot(3)
	live.state.hunger = 20
	if pad:
		finger(5, pad.zones.use.get_center())
		finger(5, pad.zones.use.get_center(), false)
	else: key(KEY_U)
	tick(8)
	check(not cues.has("rpg.crunch"), "silent before bite")
	tick(7)
	check(cues.has("rpg.crunch"), "apple bite at lips")
	check(inv.count_of(350)==0 and live.state.hunger>20, "remapped food")
	await create_timer(1.5).timeout
	world.queue_free()
	await process_frame
	await process_frame
	if not failures: print("DRINK512_OK")
	quit(int(failures > 0))
