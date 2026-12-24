extends SceneTree

const Live = preload('res://scripts/living_world.gd')
class Fixture extends 'res://tests/settlement_variety.gd'.RegionWorld:
	var _lmb_held := true
	func _cancel_world_input(): _lmb_held = false
	var hud := GameHUD.new()
	func _exit_tree(): hud.free()

class Guest extends CharacterBody3D:
	var touch_mode := false
	func camera() -> Camera3D: return get_node('Camera3D')
	var inventory_open := false
	var held := true
	func captured() -> bool: return held
	func release_capture(): held = false
	func resume_capture(): held = true

func _initialize():
	run.call_deferred()

func run():
	var w := Fixture.new()
	root.add_child(w)
	w.player.free()
	w.player = Guest.new()
	var cam := Camera3D.new()
	cam.name = 'Camera3D'
	w.player.add_child(cam)
	cam.position.y = .72
	w.setup()
	var live = Live.new()
	w.add_child(live)
	live.set_physics_process(false)
	var base := Vector3(Live.Sites.plan(live.gen,0,0).center)+Vector3(.5,1,.5)
	var p := base+Vector3(24,0,10.6)
	w.player.position = p+Vector3.UP*.85
	live.populate(p)
	print('Castle ',base,' homes ',live.homes.keys())
	await physics_frame
	if not live.get('castle_stable'):
		print('FAIL: no stable at the royal keep')
		w.free()
		quit(1)
		return
	live.castle_stable.tick(live,p)
	await physics_frame
	# The NE tower's west doorway would be landlocked by a five-wide stall.
	var from := base+Vector3(28,.8,10)
	var ray := PhysicsRayQueryParameters3D.create(from,base+Vector3(28,.8,5))
	assert(w.get_world_3d().direct_space_state.intersect_ray(ray).is_empty())
	var inv := w._inventory
	inv.gold = 100
	print(live.interact(p,false))
	cam.look_at(base+Vector3(25,1,9.41))
	assert('Saddle' in live.interact(p,false))
	cam.rotation = Vector3.ZERO
	var key := InputEventKey.new()
	key.keycode = KEY_F
	key.pressed = true
	root.push_input(key,true)
	var panel = live.get_node_or_null('Merchant')
	if panel == null or inv.gold != 100 or not paused:
		push_error('F should browse the stable, not buy the horse on sight')
		w.free()
		quit(1)
		return
	assert(w.player.inventory_open and not w.player.captured() and not w._lmb_held)
	assert(root.gui_get_focus_owner() == panel.card.get_node('Item0'))
	await capture('castle_shop')
	pad(JOY_BUTTON_DPAD_DOWN)
	assert(panel.selected==640 and inv.gold==100)
	pad(JOY_BUTTON_DPAD_UP)
	assert(panel.selected==0)
	pad(JOY_BUTTON_DPAD_RIGHT)
	assert(root.gui_get_focus_owner()==panel.deal)
	pad(JOY_BUTTON_A)
	assert(inv.gold==60 and live.state.steeds.size()==1 and not live.state.steeds.values()[0].saddle)
	panel.transact()
	assert(inv.gold==60 and live.state.steeds.size()==1)
	for i in range(1,4):
		panel.card.get_node('Item'+str(639+i)).pressed.emit()
		var previous := inv.gold
		panel.transact()
		assert(inv.count_of(639+i)==1 and inv.gold==previous-[0,12,6,2][i])
		if i<3:
			panel.transact()
			assert(inv.count_of(639+i)==1)
	assert(inv.gold==40)
	var saved := inv.save_data()
	inv.load_data(saved)
	assert(inv.gold==40 and inv.count_of(640)==1 and inv.count_of(641)==1 and inv.count_of(642)==1)

	live.clock += 1
	inv.gold = 1
	panel.transact()
	assert(inv.gold==1 and inv.count_of(642)==1)
	live.clock += 1
	inv.gold = 2
	inv.remove(642)
	inv.add(1,inv.TOTAL_SLOTS*64)
	panel.transact()
	assert(inv.gold==2 and inv.count_of(642)==0)
	assert('full' in panel.feedback.text)
	inv.remove(1,128)
	w.player.position += Vector3.RIGHT*8
	panel.transact()
	assert(inv.gold == 2 and not inv.has(642) and not paused)
	assert(live.castle_stable.has_method('_buy'))
	assert(not live.castle_stable._buy(live,3).is_empty() and inv.gold==2 and not inv.has(642))
	assert(not w.player.inventory_open and w.player.captured())
	await process_frame
	w.player.position = p+Vector3.UP*.85
	w.player.touch_mode = true
	assert(live.interact(p,true).begins_with('Interact'))
	assert(paused)
	key.keycode = KEY_ESCAPE
	root.push_input(key,true)
	assert(not paused and w.player.captured())
	await process_frame
	# Aim at the keeper, not one of the signs. A remapped Interact also closes.
	w.player.touch_mode = false
	SettingsStore.current()['keys/interact'] = KEY_J
	w.player.position = live.castle_stable.stall.global_position+Vector3(1.25,.85,2.6)
	cam.look_at(live.castle_stable.stall.keeper.global_position+Vector3.UP*1.4)
	var customer_feet: Vector3 = w.player.position-Vector3.UP*.85
	assert(live.interact(customer_feet,false).begins_with('J'))
	key.keycode = KEY_J
	root.push_input(key,true)
	assert(paused and live.has_node('Merchant'))
	root.push_input(key,true)
	assert(not paused and w.player.captured())
	SettingsStore.current().erase('keys/interact')
	cam.rotation = Vector3.ZERO
	await process_frame
	var rd: Dictionary = w.regions[Vector2i.ZERO]
	var c := Vector3i(live.castle_stable.stall.global_position.floor())
	WorldGen.set_block(rd,c.x,c.y,c.z,Blocks.Id.STONE)
	live.clock += 1
	live.castle_stable.tick(live,p)
	assert(not live.castle_stable.stall and w.get_block_world(c.x,c.y,c.z)==Blocks.Id.STONE)
	await process_frame
	WorldGen.set_block(rd,c.x,c.y,c.z,Blocks.Id.AIR)
	live.clock += 1
	live.castle_stable.tick(live,p)
	assert(live.castle_stable.stall)
	live.populate(base+Vector3.LEFT*130)
	await process_frame
	assert(not is_instance_valid(live.castle_stable.stall))
	print('CASTLE_STABLE_TRADE_OK')
	live.free()
	var restored = Live.new()
	w.add_child(restored)
	restored.set_physics_process(false)
	assert(restored.state.steeds.size()==1)
	print('Saved steed ',restored.state.steeds)
	restored.horse_ride.tick(restored,p)
	if not restored.actors.has(restored.state.steeds.keys()[0]):
		push_error('Purchased horse did not respawn at the castle after reload')
		w.free()
		quit(1)
		return
	restored.populate(base)
	var keeper: Dictionary = restored.actors['(0, 0)/hunter']
	keeper.node.position = restored.ShopShift.station(restored,keeper)
	var customer: Vector3 = keeper.node.position + Vector3.RIGHT*1.25
	w.player.position = customer+Vector3.UP*.85
	w.player.touch_mode = false
	inv.gold = 120
	assert(restored.ShopShift.available(restored,keeper))
	set_meta('audio_probe',true)
	var prompt: String = restored.interact(customer,false)
	key.keycode = KEY_F
	root.push_input(key,true)
	assert('Paddock' in prompt and paused)
	panel = restored.get_node('Merchant')
	if not 'Quiet. Hear that?' in panel.feedback.text:
		print('VOICE_PADDOCK_CAPTION_MISSING')
		quit(1)
		return
	await capture('paddock')
	panel.transact()
	assert(inv.gold == 80 and restored.state.steeds.size()==2)
	panel.card.get_node('Item642').pressed.emit()
	panel.transact()
	assert(inv.gold == 78 and inv.has(642))
	panel.card.get_node('Hunting').pressed.emit()
	panel.card.get_node('Item206').pressed.emit()
	await capture('hunting')
	panel.transact()
	assert(inv.count_of(206)==5 and inv.gold==69)
	panel.card.get_node('Sell').pressed.emit()
	panel.card.get_node('Item206').pressed.emit()
	panel.transact()
	assert(inv.count_of(206)==0 and inv.gold==72)
	panel.card.get_node('Horses').pressed.emit()
	panel.card.get_node('Item642').pressed.emit()
	w._time = .75
	panel.transact()
	assert(not paused and inv.count_of(642)==1 and inv.gold==72)
	var cues: Dictionary = preload('res://scripts/play_audio.gd').deadlines
	for cue in ['voice.hunter.greet','trade.buy','trade.sell']:
		assert(cues.has(cue),cue)
	# Stopping in the dispatch frame bypasses the finished → queue_free path.
	# The Dummy mixer still needs real time to release the three Ogg streams.
	var deadline := Time.get_ticks_msec() + 3500
	while get_node_count_in_group('field_sound') and Time.get_ticks_msec() < deadline:
		await process_frame
	if get_node_count_in_group('field_sound') != 0:
		push_error('Merchant cues did not finish before shutdown: %s' % [get_nodes_in_group('field_sound').map(func(s): return s.stream.resource_path)])
		quit(1)
		return
	print('PADDOCK_TRADE_OK')
	w.free()
	await create_timer(.4).timeout
	print('CASTLE_STABLE_OK')
	quit()

func capture(tag:String):
	if DisplayServer.get_name() == 'headless': return
	await RenderingServer.frame_post_draw
	var path := 'user://%s_%d.png' % [tag,root.size.x]
	assert(root.get_texture().get_image().save_png(path)==OK)
	print(ProjectSettings.globalize_path(path))

func pad(code:int):
	for down in [true,false]:
		var event := InputEventJoypadButton.new()
		event.button_index = code
		event.pressed = down
		root.push_input(event,true)
