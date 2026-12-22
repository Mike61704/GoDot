extends 'res://tests/pad_menu.gd'
## Boot the actual input adapters and spell services. Use disposable APPDATA,
## --max-fps 60, and repeat with --rendering-method mobile -- --touch.
var live
var controls

func key(code:int):
	for down in [true,false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = down
		root.push_input(e,true)
	await settle()

func guard(down:bool):
	var event := InputEventKey.new()
	event.keycode = Bindings.key('guard')
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await settle()

func point(position:Vector2):
	for down in [true,false]:
		var e := InputEventScreenTouch.new()
		e.position = root.get_final_transform() * position
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await process_frame
	await settle()

func click(b:Button):
	var pos := b.get_global_transform_with_canvas() * (b.size * .5)
	if controls:
		await point(pos)
		return
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.position = pos
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		root.push_input(e,true)
	await settle()

func book() -> Control: return live.get_node('Grimoire').card

func inspect(tag:String, panel:Control):
	for b in panel.get_children():
		if b is Button and b.visible:
			var rect = b.get_global_transform_with_canvas() * Rect2(Vector2.ZERO,b.size)
			check(root.get_visible_rect().encloses(rect),'Off screen: '+str(b.name))
			if controls: check(not controls.zones.back.intersects(rect),'Back covers '+str(b.name))
	await capture('grimoire_'+tag+('_touch' if controls else '_desktop'))

func run() -> void:
	root.size = Vector2i(577,360)
	var world = load('res://scenes/world.tscn').instantiate()
	world.world_seed = 1337
	world.save_root = 'user://grimoire_'+str(Time.get_ticks_usec())
	world.load_radius = 0
	world.mesh_radius_blocks = 48
	root.add_child(world)
	current_scene = world
	live = world._living
	for i in 400:
		await physics_frame
		if live.initialized and world.player.is_on_floor() and not world.player_held_by_stream: break
	await settle(6)
	world._inventory.set_creative(false)
	controls = world.get_node_or_null('TouchControls')
	assert((controls != null)==('--touch' in OS.get_cmdline_user_args()))
	world._lmb_held = true
	world._rmb_held = true
	await key(KEY_P)
	assert(paused and live.has_node('Grimoire') and world.player.inventory_open)
	assert(not world._lmb_held and not world._rmb_held and not world.player.captured())
	await inspect('locked',book())
	await key(KEY_ESCAPE)
	assert(not paused and world.player.captured())
	live.state.conjuration = {joined=true,level=3,selected='Spirit Knight'}
	live.mana = 100
	await key(Bindings.key('character'))
	var sheet = live.get_node('CharacterSheet').card
	await click(sheet.get_node('Conjuration'))
	await inspect('character',sheet)
	await click(sheet.get_node('Grimoire'))
	assert(not live.has_node('CharacterSheet') and paused)
	await click(book().get_node('Spirit_1'))
	assert(live.conjure.profile(live).selected=='Spectral Beast')
	await inspect('spirits',book())
	if DisplayServer.get_name() != 'headless':
		for dim in [Vector2i(1280,720),Vector2i(1920,1080),Vector2i(577,360)]:
			root.size = dim
			await settle(4)
			if dim.x != 577: await inspect('spirits',book())
	await click(book().get_node('Cast'))
	assert(not paused and world.player.captured() and live.mana == 65 and live.conjure.profile(live).active == 1)
	SettingsStore.current()['keys/grimoire'] = KEY_F11
	await key(KEY_P)
	assert(not paused)
	if controls: await point(controls.zones.grimoire.get_center())
	else: await key(KEY_F11)
	assert(paused and book().get_node('Cast').disabled)
	await inspect('cooldown',book())
	await click(book().get_node('Restoration'))
	await click(book().get_node('Learn'))
	assert(live.arcana.rank(live,'heal')==1)
	if controls: await point(controls.zones.back.get_center())
	else: await key(KEY_ESCAPE)
	assert(not paused and world.player.captured())
	Input.joy_connection_changed.emit(DEVICE,true)
	button(JOY_BUTTON_DPAD_DOWN,true)
	await create_timer(.6).timeout
	button(JOY_BUTTON_DPAD_DOWN,false)
	await settle()
	assert(paused and live.has_node('Grimoire'))
	await aim(book().get_node('Binding'))
	tap(JOY_BUTTON_A)
	await settle()
	assert(book().has_node('Spell_blade'))
	await aim(book().get_node('Learn'))
	await inspect('pointer',book())
	tap(JOY_BUTTON_A)
	await settle()
	assert(live.arcana.rank(live,'blade')==1)
	var saved = JSON.parse_string(FileAccess.get_file_as_string(live.path))
	assert(saved.conjuration.selected=='Spectral Beast' and saved.arcana.heal==1 and saved.arcana.blade==1)
	tap(JOY_BUTTON_B)
	await settle()
	assert(not paused and world.player.captured())
	# Pickup must not spend mana or pause the world when Sprint took P or H.
	live.health = live.max_health - 6
	var cfg := SettingsStore.current()
	for id in ['grimoire','heal']:
		cfg.erase('keys/grimoire')
		cfg['keys/sprint'] = Bindings.ACTIONS[id][1]
		Bindings.reconcile(cfg)
		Bindings.apply()
		check(live.arcana.shortcut(Bindings.key(id)) == id,'Lost displaced shortcut: '+id)
		if controls:
			await point(controls.zones.pickup.get_center())
		else:
			button(JOY_BUTTON_BACK,true)
			tap(JOY_BUTTON_X)
			button(JOY_BUTTON_BACK,false)
			await settle()
		check(not paused and not live.has_node('Grimoire'),'Pickup opened Grimoire')
		if paused: await key(KEY_ESCAPE)
		check(live.health == live.max_health - 6 and live.mana == 65,'Pickup cast Healing Light')
	Input.joy_connection_changed.emit(DEVICE,false)
	cfg['keys/grimoire'] = KEY_F11
	world._inventory.equipped['shield'] = Items.find_entity('round_shield')
	await guard(true)
	assert(live.guarding)
	await key(Bindings.key('heal'))
	assert(live.health == live.max_health - 6 and live.mana == 65, 'Guard must still block field casts')
	await key(KEY_F11)
	assert(paused)
	await guard(false)
	check(not live.guarding, 'Guard stuck after release in the paused Grimoire')
	await click(book().get_node('Restoration'))
	live.health = live.max_health
	await click(book().get_node('Cast'))
	assert(paused and live.mana == 65 and live.get_node('Grimoire').feedback=='Already at full health')
	await inspect('refused',book())
	live.health -= 6
	assert(not book().get_node('Cast').disabled)
	await click(book().get_node('Cast'))
	assert(not paused and live.health == live.max_health and live.mana == 45)
	# Fill both slots and let recovery expire so capacity alone blocks Cast.
	live.mana = 100
	check(live.arcana.learn(live,'cohort'),'Learn the second spirit slot')
	for i in 130: await physics_frame
	await key(KEY_F11)
	assert(not book().get_node('Cast').disabled)
	await click(book().get_node('Cast'))
	assert(not paused)
	for i in 130: await physics_frame
	await key(KEY_F11)
	var bond:Dictionary = live.conjure.profile(live)
	assert(bond.active == 2 and bond.capacity == 2 and bond.cooldown == 0 and live.mana >= bond.mana_cost)
	assert(book().get_node('Cast').disabled, 'Full cohort must disable Cast even after recovery')
	await key(KEY_ESCAPE)
	await create_timer(1.0).timeout
	if not failures: print('GRIMOIRE_LIVE_OK touch=',world.player.touch_mode)
	world.queue_free()
	await settle()
	quit(int(failures>0))