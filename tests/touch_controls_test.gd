extends SceneTree
## Run with --script res://tests/touch_controls_test.gd -- --touch
var world := WorldRoot.new()
var pad
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func finger(id: int, at: Vector2, down := true, cancel := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = id
	event.position = at
	event.pressed = down
	event.canceled = cancel
	root.push_input(event, true)

func drag(id: int, at: Vector2, delta: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = id
	event.position = at
	event.relative = delta
	root.push_input(event, true)

func _run() -> void:
	if DisplayServer.get_name() == "headless": root.size = Vector2i(1013, 450)
	world.show_hud = true
	world.streaming = true
	world.load_radius = 0
	world.world_seed = 1337
	world.save_root = "user://touch_test_%d" % Time.get_ticks_usec()
	world.mesh_radius_blocks = 48
	root.add_child(world)
	pad = world.get_node_or_null("TouchControls")
	check(pad != null, "No touch controls on interactive world")
	if pad:
		while world.player_held_by_stream or not world._inv_loaded: await physics_frame
		for tick in 90: await physics_frame
		if DisplayServer.get_name() != "headless":
			for size in [Vector2i(1013,450), Vector2i(900,800), Vector2i(1280,720)]:
				root.size = size
				for tick in 6: await process_frame
				await RenderingServer.frame_post_draw
				var image := root.get_texture().get_image()
				check(image.get_size() == size, "render size")
				var path := "user://fold_%d.png" % size.x
				check(image.save_png(path) == OK, "capture")
				print(ProjectSettings.globalize_path(path))
		check(pad.zones.has("grimoire"), "missing Magic button")
		var player := world.player
		var spawn := player.position
		var stick: Vector2 = pad.zones.move.get_center()
		var aim := root.get_visible_rect().get_center()
		_preferences(aim)
		var yaw: float = player.view_yaw
		finger(3, stick)
		drag(3, stick + Vector2.UP * 90, Vector2.UP * 90)
		finger(1, aim)
		drag(1, aim + Vector2(40, 20), Vector2(40, 20))
		await physics_frame
		await physics_frame
		check(player.view_yaw < yaw and Vector2(player.velocity.x, player.velocity.z).length() > 0, "move and look simultaneously")
		finger(3, aim, false, true)
		finger(1, aim, false)
		check(player.touch_move == Vector2.ZERO, "stick cancel")
		check(not Input.is_action_pressed("sprint"), "sprint cancel")
		check(not Input.is_emulating_mouse_from_touch(), "no emulated clicks during gameplay")
		finger(4, pad.zones.jump.get_center())
		finger(5, stick)
		var edge: float = pad.zones.move.size.x * .5
		for sample in [[.55,false],[1.0,true],[.76,true],[.55,false],[.95,true]]:
			drag(5, stick + Vector2.UP * edge * sample[0], Vector2.UP)
			check(Input.is_action_pressed("sprint") == sample[1], "stick sprint at " + str(sample[0]))
		finger(6, pad.zones.attack.get_center())
		check(Input.is_action_pressed("jump") and Input.is_action_pressed("sprint") and world._lmb_held, "simultaneous holds")
		finger(6, aim, false)
		check(not world._lmb_held, "release mine")
		finger(6, pad.zones.use.get_center())
		check(world._rmb_held, "use press")
		finger(6, aim, false, true)
		check(not world._rmb_held, "cancel use")
		world._inventory.equipped["shield"] = Items.find_entity("round_shield")
		finger(7, pad.zones.guard.get_center())
		await process_frame
		await process_frame
		check(world._living.guarding, "shield raised")
		root.focus_exited.emit()
		await process_frame
		check(not Input.is_action_pressed("jump") and not Input.is_action_pressed("sprint") and not Input.is_key_pressed(Bindings.key("guard")), "focus loss")
		world._inventory.equipped.erase("shield")
		finger(4, world.hud._hot_slots[5].bg.get_global_rect().get_center())
		check(world._inventory.selected_index() == 5, "hotbar select")
		finger(4, aim, false)
		await _grimoire()
		await _build(spawn)
		for action in ["inventory", "craft", "character", "map", "pause"]:
			finger(2, stick + Vector2.UP * 40)
			finger(3, pad.zones.attack.get_center())
			finger(4, pad.zones[action].get_center())
			finger(4, aim, false)
			await process_frame
			check(player.touch_move == Vector2.ZERO and not world._lmb_held, action + " cancels")
			if action == "inventory" and DisplayServer.get_name() != "headless":
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("user://fold_bag.png")
			check((paused or player.inventory_open) and Input.is_emulating_mouse_from_touch(), action + " opens")
			if action == "inventory":
				for down in [true, false]:
					var event := InputEventScreenTouch.new()
					event.position = root.get_final_transform() * pad.zones.back.get_center()
					event.pressed = down
					Input.parse_input_event(event)
					await process_frame
				check(not world._lmb_held, "Back must not attack")
			else: pad.back()
			await process_frame
			check(not paused and player.captured() and not player.inventory_open, action + " closes")
		finger(3, stick + Vector2.UP * 40)
		finger(1, pad.zones.jump.get_center())
		for i in 2: await physics_frame
		check(player.velocity.y > 0, "joystick jump leaves ground")
		check(player.touch_move.y < 0 and Input.is_action_pressed("jump"), "jump while moving")
		root.size_changed.emit()
		check(player.touch_move == Vector2.ZERO and not Input.is_action_pressed("jump"), "resize cancels")
	await create_timer(.5).timeout
	world.queue_free()
	await process_frame
	await process_frame
	check(Input.is_emulating_mouse_from_touch(), "emulation restored after exiting world")
	if not failures: print("TOUCH_CONTROLS_OK")
	quit(int(failures != 0))

func tap(action: String) -> void:
	var pos: Vector2 = pad.zones[action].get_center()
	finger(8, pos)
	finger(8, pos, false)

func _grimoire() -> void:
	var point: Vector2 = pad.zones.grimoire.get_center()
	finger(4, point, false, true)
	check(not paused and not world._living.has_node("Grimoire"), "canceled touch cannot open Magic")
	for code in [KEY_P, KEY_F6]:
		if code == KEY_F6: SettingsStore.current()["keys/grimoire"] = code
		finger(2, pad.zones.move.get_center() + Vector2.UP * 40)
		finger(3, pad.zones.attack.get_center())
		finger(4, point)
		finger(4, point, false, true)
		await process_frame
		check(paused and world._living.has_node("Grimoire") and pad.modal, "Magic opens Grimoire: " + str(code))
		check(pad.fingers.is_empty() and world.player.touch_move.is_zero_approx() and not world._lmb_held, "Magic cancels all fingers")
		tap("back")
		await process_frame
		check(not paused and world.player.captured() and not world._living.has_node("Grimoire"), "Back closes Grimoire")

func _build(spawn: Vector3) -> void:
	var player := world.player
	var cam := player.get_node("Camera3D") as Camera3D
	var inv := world._inventory
	var decor = world._living.decor
	for tick in 60: await physics_frame
	# Recenter on the clear spawn lane. A long sprint frame can otherwise
	# put the placement ray inside the neighboring tree or beside the chest.
	player.position = spawn
	player.velocity = Vector3.ZERO
	var ground := Vector3i((player.position + Vector3(0,-1.2,-2)).floor())
	world.edit_block(ground.x, ground.y, ground.z, Blocks.Id.STONE)
	player.view_yaw = 0
	player.view_pitch = -atan2(cam.global_position.y - ground.y - 1, cam.global_position.z - ground.z - .5)
	inv._slots[0] = {"id":507, "count":1}
	inv.select_slot(0)
	for i in 40: await physics_frame
	var turns: int = decor.turns
	tap("rotate")
	check(decor.turns == (turns + 1) % 4, "rotate chest preview")
	finger(8, pad.zones.attack.get_center())
	for tick in 5: await physics_frame
	check(world._mine_t > 0, "attack mines through preview")
	finger(8, Vector2.ZERO, false)
	check(world._mine_t == 0, "release clears damage")
	for tick in 35: await physics_frame
	var count: int = decor.pieces.size()
	tap("use")
	check(decor.pieces.size() == count + 1, "place chest")
	tap("interact")
	await process_frame
	check(world.player.inventory_open, "Interact opens placed chest")
	pad.back()
	await process_frame
	check(world.player.captured(), "Back from chest")
	tap("pickup")
	for tick in 3: await physics_frame
	check(decor.pieces.size() == count and inv.count_of(507) == 1, "recover chest")

func _preferences(aim: Vector2) -> void:
	var config := SettingsStore.current()
	var original := config.duplicate()
	var player := world.player
	var pitch: float = player.view_pitch
	var yaw: float = player.view_yaw
	config["touch/left_handed"] = true
	config["touch/size"] = 120
	config["touch/invert_y"] = true
	config["touch/sensitivity"] = 200
	root.size_changed.emit()
	check(pad.zones.move.position.x > aim.x, "left-handed movement stick")
	for slot in world.hud._hot_slots:
		for action in ["move", "jump", "guard"]:
			check(not slot.bg.get_global_rect().grow(2).intersects(pad.zones[action]), action + " overlaps hotbar at 120%")
	finger(7, aim)
	drag(7, aim + Vector2(20,10), Vector2(20,10))
	finger(7, aim, false)
	check(player.view_pitch > pitch and is_equal_approx(yaw - player.view_yaw, 40 * PI / root.get_visible_rect().size.y), "inverted swipe at 200%")
	player.view_yaw = yaw
	player.view_pitch = pitch
	config.clear()
	config.merge(original)
	root.size_changed.emit()
