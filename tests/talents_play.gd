extends SceneTree

const Skills = preload('res://scripts/skill_paths.gd')

func _initialize(): run.call_deferred()

func touch(at:Vector2, down:bool):
	var event := InputEventScreenTouch.new()
	event.position = at
	event.pressed = down
	root.push_input(event,true)

func key(code):
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event,true)

func run():
	root.size = Vector2i(1280,720)
	var w = load('res://scenes/world.tscn').instantiate()
	w.world_seed = 1337
	w.save_root = 'user://talent_play_'+str(Time.get_ticks_usec())
	w.load_radius = 0
	root.add_child(w)
	var player = w.player
	for i in 300:
		await physics_frame
		if w._living.initialized and player.is_on_floor(): break
	var live = w._living
	w._inventory.set_creative(false)
	for i in 3: live.gain_xp(live.threshold)
	assert(player.is_on_floor() and Skills.buy(live,'double_jump'))
	var controls = w.get_node_or_null('TouchControls')
	for attempt in 2:
		for i in 90:
			if player.is_on_floor(): break
			await physics_frame
		assert(player.is_on_floor())
		Input.action_press('jump')
		for i in 14: await physics_frame
		assert(not player.is_on_floor() and player.velocity.y < 4)
		Input.action_release('jump')
		await physics_frame
		if controls: touch(controls.zones.jump.get_center(),true)
		else: Input.action_press('jump')
		await physics_frame
		if controls: touch(controls.zones.jump.get_center(),false)
		else: Input.action_release('jump')
		if player.velocity.y < 7:
			print('FAIL: fresh press in air did not launch ',player.velocity.y)
			quit(1)
			return
		for i in 10: await physics_frame
		Input.action_press('jump')
		await physics_frame
		Input.action_release('jump')
		assert(player.velocity.y < 5)
	print('DOUBLE_JUMP_OK touch=',controls != null)
	for i in 4: live.gain_xp(live.threshold)
	if DisplayServer.get_name() != 'headless':
		for i in 5: await process_frame
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png('user://talents_hud.png') == OK)
	key(KEY_K)
	await process_frame
	var sheet = live.get_node('CharacterSheet')
	if DisplayServer.get_name() != 'headless':
		for i in 5: await process_frame
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png('user://talents_equipment.png') == OK)
	key(KEY_ENTER)
	await process_frame
	if not sheet.card.has_node('Learn_efficiency'):
		print('FAIL: keyboard cannot reach paid skills')
		quit(1)
		return
	assert(sheet.LABELS.size() == PlayerInventory.SLOTS.size())
	key(KEY_ENTER)
	await process_frame
	assert(Skills.rank(live,'stride') == 1)
	var b = sheet.card.get_node('Learn_efficiency')
	var at = b.get_global_transform_with_canvas() * (b.size * .5)
	touch(at,true)
	touch(at,false)
	await process_frame
	assert(Skills.rank(live,'efficiency') == 1)
	key(KEY_ESCAPE)
	await process_frame
	assert(not paused and player.captured())
	Input.action_press('move_forward')
	Input.action_press('sprint')
	for i in 2: await physics_frame
	var speed := Vector2(player.velocity.x,player.velocity.z).length()
	assert(is_equal_approx(speed,player.run_speed * 1.1))
	Input.action_release('move_forward')
	Input.action_release('sprint')
	for i in 90:
		if player.is_on_floor(): break
		await physics_frame
	assert(player.is_on_floor())
	Input.action_press('jump')
	for i in 12: await physics_frame
	Input.action_release('jump')
	var sample = player.block_at
	player.block_at = func(_x,_y,_z): return Blocks.Id.WATER
	await physics_frame
	Input.action_press('jump')
	await physics_frame
	assert(player.velocity.y < 7)
	Input.action_release('jump')
	player.block_at = sample
	await physics_frame
	Input.action_press('jump')
	await physics_frame
	assert(player.velocity.y < 7)
	Input.action_release('jump')
	w.queue_free()
	await process_frame
	await process_frame
	print('TALENTS_PLAY_OK')
	quit()
