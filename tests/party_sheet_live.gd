extends SceneTree
## Boot K against the real services. Run with --max-fps 60, optionally -- --touch.
func _initialize(): run.call_deferred()

func press(code:Key):
	for down in [true,false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = down
		root.push_input(e,true)
	await process_frame

func tap(b:Button):
	var pos := b.get_global_transform_with_canvas() * (b.size * .5)
	for down in [true,false]:
		var e := InputEventScreenTouch.new()
		e.position = pos
		e.pressed = down
		root.push_input(e,true)
	await process_frame

func run():
	root.size = Vector2i(577,360)
	var w = load('res://scenes/world.tscn').instantiate()
	w.world_seed = 1337
	w.save_root = 'user://party_sheet_'+str(Time.get_ticks_usec())
	w.load_radius = 0
	root.add_child(w)
	for i in 300:
		await physics_frame
		if w._living.initialized and w.player.is_on_floor(): break
	var live = w._living
	w._inventory.set_creative(false)
	live.guarding=true
	await press(Bindings.key('character'))
	var card = live.get_node('CharacterSheet').card
	assert(paused and w.player.inventory_open)
	assert(not live.guarding, 'paused shield must not block casting from K')
	var controls = w.get_node_or_null('TouchControls')
	if controls:
		for b in card.get_children():
			if b is Button and b.visible:
				var rect = b.get_global_transform_with_canvas() * Rect2(Vector2.ZERO,b.size)
				assert(not controls.zones.back.intersects(rect),'Back covers '+str(b.name))
	live.state.steeds = {'stable/test':{'feet':[80,33,80],'yaw':0,'xp':100,'saddle':true,'post':''}}
	live.state.wolf_friend = {'source':'test','feet':[82,33,80],'level':2}
	live.state.conjuration = {'joined':true,'level':3,'selected':'Spirit Knight'}
	live.mana = 35
	await tap(card.get_node('Companions'))
	await tap(card.get_node('Train_hide'))
	assert(live.wolf_friend.profile(live).hide == 1 and live.wolf_friend.profile(live).points == 0)
	await tap(card.get_node('Conjuration'))
	await tap(card.get_node('Summon_1'))
	assert(live.conjure.profile(live).selected == 'Spectral Beast')
	if DisplayServer.get_name() != 'headless':
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png('user://party_touch.png') == OK)
	await tap(card.get_node('Cast'))
	assert(not paused and not w.player.inventory_open and w.player.captured())
	assert(live.mana == 0 and live.conjure.ally.form == 'Spectral Beast')
	var saved = JSON.parse_string(FileAccess.get_file_as_string(live.path))
	assert(saved.wolf_friend.hide == 1 and saved.conjuration.selected == 'Spectral Beast')
	assert(saved.conjuration.cooldown > 0)
	await press(Bindings.key('character'))
	card = live.get_node('CharacterSheet').card
	await tap(card.get_node('Conjuration'))
	assert(card.get_node('Cast').disabled)
	await press(KEY_ESCAPE)
	assert(not paused and w.player.captured())
	await create_timer(1.0).timeout
	print('PARTY_SHEET_LIVE_OK touch=',w.player.touch_mode)
	w.queue_free()
	await process_frame
	await process_frame
	quit()
