extends SceneTree
func _initialize(): run.call_deferred()
func run():
	var w=load('res://scenes/world.tscn').instantiate()
	w.world_seed=1337
	w.save_root='user://expedition_'+str(Time.get_ticks_usec())
	w.load_radius=0
	root.add_child(w)
	for frame in 420:
		await physics_frame
		if w._living.initialized and w._living.vaults.plans.has(Vector2i.ZERO): break
	var sim=w._living
	var plan=sim.vaults.plans[Vector2i.ZERO]
	var center=Vector3(.5,.86,.5)
	w.player.view_yaw=PI
	w.player.view_pitch=-.12
	var index=0
	for point in [plan.entry,plan.switches[0],plan.gate,plan.boss]:
		w.player.global_position=Vector3(point)+center+Vector3.FORWARD*(6 if index in [0,3] else 3)
		w.player.velocity=Vector3.ZERO
		for frame in 90: await physics_frame
		assert(absf(w.player.global_position.y-point.y)<1.4)
		if index==3:
			for k in sim.actors.keys(): sim.remove_actor(k)
			sim.add_actor('mage','enemy','witch',Vector3(point)+Vector3(.5,0,.5))
			sim.focused_enemy=sim.actors.mage
			sim.focus_until=sim.clock+5
			for frame in 20: await physics_frame
			assert(sim.spells.charges.has('mage'))
		if DisplayServer.get_name()!='headless':
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png('user://vault%d.png'%index)
		index+=1
	var before=sim.health
	sim.hurt_until=0
	for frame in 88: await physics_frame
	assert(sim.health<before)
	print('VAULT_PLAY_OK ',OS.get_user_data_dir())
	quit()
