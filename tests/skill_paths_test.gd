extends SceneTree
func _initialize(): run.call_deferred()
func click(node,twice:=false):
	var where = node.get_global_transform_with_canvas() * (Vector2(30,16) if twice else node.size*.5)
	var motion = InputEventMouseMotion.new()
	motion.position = where
	root.push_input(motion,true)
	for down in [true,false]:
		var e = InputEventMouseButton.new()
		e.position = where
		e.pressed = down
		e.double_click = twice and down
		e.button_index = MOUSE_BUTTON_LEFT
		root.push_input(e,true)
	await process_frame
	await process_frame

func press(key):
	for down in [true,false]:
		var e = InputEventKey.new()
		e.keycode = key
		e.pressed = down
		root.push_input(e,true)
func run():
	var w = load('res://scenes/world.tscn').instantiate()
	w.world_seed = 1337
	w.save_root = 'user://skill_test_'+str(Time.get_ticks_usec())
	w.load_radius = 0
	root.add_child(w)
	for i in 240:
		await physics_frame
		if w._living.initialized: break
	var live = w._living
	var inv = w._inventory
	inv.set_creative(false)
	press(KEY_K)
	await process_frame
	var sheet = live.get_node('CharacterSheet')
	if not sheet.card.has_node('Skills'):
		print('FAIL: K has no skill choices')
		quit(1)
		return
	await click(sheet.card.get_node('Skills'))
	await click(sheet.card.get_node('Warrior2'))
	assert(not live.state.has('skill_paths'))
	press(KEY_ESCAPE)
	await process_frame
	live.gain_xp(live.threshold)
	press(KEY_K)
	await process_frame
	sheet = live.get_node('CharacterSheet')
	await click(sheet.card.get_node('Add_Strength'))
	await click(sheet.card.get_node('Add_Intelligence'))
	await click(sheet.card.get_node('Skills'))
	await click(sheet.card.get_node('Warrior2'))
	assert(live.state.skill_paths == {'2':'Warrior'})
	press(KEY_K)
	await process_frame
	assert(not paused and w.player.captured())
	var saved = JSON.parse_string(FileAccess.get_file_as_string(live.path))
	assert(saved.skill_paths == {'2':'Warrior'})
	assert(saved.stats.Strength == 1 and saved.stats.Intelligence == 1)
	var skills = load('res://scripts/skill_paths.gd')
	if not skills.has_method('damage_bonus'):
		print('FAIL: missing combat bonus')
		quit(1)
		return
	assert(skills.damage_bonus(live,202) == 1 and skills.damage_bonus(live,574) == 0)
	assert(not skills.select(live,2,'Warrior') and not skills.select(live,4,'Mage'))
	for i in 2: live.gain_xp(live.threshold)
	live.gain_xp(75)
	press(KEY_K)
	await process_frame
	sheet = live.get_node('CharacterSheet')
	await click(sheet.card.get_node('Skills'))
	await click(sheet.card.get_node('Mage2'))
	assert(skills.damage_bonus(live,574) == 1 and skills.damage_bonus(live,202) == 0)
	await click(sheet.card.get_node('Warrior4'))
	assert(skills.physical_resist(live) == 6)
	await click(sheet.card.get_node('Mage4'))
	assert(skills.physical_resist(live) == 0 and skills.mana_cost(live,25) == 20)
	await click(sheet.card.get_node('Ranger2'))
	assert(skills.damage_bonus(live,205) == 1 and skills.damage_bonus(live,571) == 1)
	assert(skills.damage_bonus(live,574) == 0 and skills.draw_speed(live) == 1.0)
	for dim in [Vector2i(577,360),Vector2i(1280,720),Vector2i(1920,1080)]:
		root.size = dim
		for i in 5: await process_frame
		await click(sheet.card.get_node('Ranger4'))
		assert(skills.draw_speed(live) == 1.2 and skills.mana_cost(live,25) == 25)
		if DisplayServer.get_name() != 'headless':
			await RenderingServer.frame_post_draw
			var img = root.get_texture().get_image()
			assert(img.save_png('user://skills_%d.png' % dim.x) == OK)
			print('SKILL_CAPTURE ',OS.get_user_data_dir(), ' ',img.get_size())
		await click(sheet.card.get_node('Mage4'))
		assert(skills.mana_cost(live,25) == 20)
	await click(sheet.card.get_node('Skills'))
	assert(sheet.card.has_node('Add_Strength'))
	press(KEY_ESCAPE)
	await process_frame
	var fixture = preload('res://tests/realms_test.gd').Fixture.new()
	fixture.folder = live.path.get_base_dir()
	w.queue_free()
	await process_frame
	await process_frame
	root.add_child(fixture)
	fixture.add_child(fixture._inventory)
	fixture.add_child(fixture.player)
	live = preload('res://scripts/living_world.gd').new()
	fixture.add_child(live)
	live.set_physics_process(false)
	assert(live.stats.Strength == 1 and live.max_mana == 110 and live.points() == 7)
	assert(skills.choice(live,2) == 'Ranger' and skills.choice(live,4) == 'Mage')
	fixture._inventory.set_creative(true)
	assert(not skills.select(live,4,'Warrior'))
	live.state.skill_paths['2'] = []
	assert(skills.damage_bonus(live,205) == 0 and skills.mana_cost(live,25) == 20)
	live.state.skill_paths = 'bad'
	assert(skills.choice(live,4) == '')
	fixture.queue_free()
	await process_frame
	print('SKILL_PATHS_OK')
	quit()
