extends SceneTree

func _initialize(): run.call_deferred()

func capture(label: String):
	if DisplayServer.get_name() == 'headless': return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png('user://'+label+'-'+str(root.size.x)+'.png') == OK)

func run():
	var world := WorldRoot.new()
	world.streaming = true
	world.show_hud = true
	world.world_seed = 1337
	world.save_root = 'user://vault_map_'+str(Time.get_ticks_usec())
	world.load_radius = 0
	world.threaded_streaming = false
	root.add_child(world)
	world.player_held_by_stream = false
	world.hud._update_loading()
	var sim = world._living
	sim.populate(world.player.position)
	var plan = sim.vaults.plans[Vector2i.ZERO]
	var mini = world.hud.get_node('MiniMap')
	var panel = mini.atlas
	world.player.position = Vector3(plan.entry)+Vector3(.5,.86,-13.5)
	world.player.view_yaw = PI
	world.player.set_physics_process(false)
	sim.populate(world.player.position)
	var key = 'vault/(0, 0)/'
	sim.state['dead/'+key+'cache2/warden'] = world._day
	for frame in 20: await process_frame
	assert(mini.visible)
	assert(not mini.markers.has(key))
	# Spawn through the live puzzle gate, then exercise the combat death and HUD paths.
	var vault = sim.vaults.active[Vector2i.ZERO]
	for i in 2: sim.state[key+str(i)] = sim.vaults.answer(plan,i)
	sim.vaults.refresh(sim,vault)
	var boss = Vector3(plan.boss)+Vector3(.5,0,.5)
	sim.populate(boss)
	sim.hit(sim.actors[key+'warden'],10000,true)
	assert(not sim.state.has(key+'loot'))
	for frame in 3: await process_frame
	await capture('vault-mini')
	var marked = mini.markers.has(key)
	panel.open(world)
	for frame in 36: await process_frame
	await capture('vault-map')
	if not marked or not panel.chart.vaults[Vector2i.ZERO].get('completed',false):
		push_error('Missing completed vault on maps')
		panel.close()
		quit(1)
		return
	panel.close()
	world.player.position = boss+Vector3.UP*.86
	world._day += 7
	world._time = .99
	sim.populate(world.player.position)
	panel.open(world)
	assert(panel.chart.dungeon.inside and panel.title.text == 'CLEARED')
	panel.close()
	world.player.position = Vector3(plan.entry)+Vector3(.5,.86,-13.5)
	sim.populate(world.player.position)
	for frame in 3: await process_frame
	assert(not mini.markers.has(key))
	panel.open(world)
	assert(not panel.chart.vaults[Vector2i.ZERO].completed)
	panel.close()
	print('VAULT_CYCLE_MAP_OK ',OS.get_user_data_dir())
	quit()
