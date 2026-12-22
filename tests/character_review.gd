extends SceneTree
func _initialize(): run.call_deferred()
func run():
	var w = load('res://scenes/world.tscn').instantiate()
	w.world_seed = 1337
	w.save_root = 'user://character_check_'+str(Time.get_ticks_usec())
	w.load_radius = 0
	root.add_child(w)
	for frame in 240:
		await physics_frame
		if w._living.initialized: break
	var live = w._living
	assert(live.initialized)
	w._inventory.set_creative(false)
	live.gain_xp(live.threshold + 50)
	live.damage(5,'Spike trap')
	live.spend_mana(25)
	for dim in [Vector2i(577,360),Vector2i(1280,720),Vector2i(1920,1080)]:
		root.size = dim
		await process_frame
		await RenderingServer.frame_post_draw
		assert(live.hud.visible)
		assert(live.label.size.x >= dim.x - 20)
		assert(live.label.get_line_count() == 1)
		var img = root.get_texture().get_image()
		assert(img.save_png('res://artifacts/character_%s.png'%dim.x)==OK)
		print('HUD_OK ',img.get_size())
	quit()
