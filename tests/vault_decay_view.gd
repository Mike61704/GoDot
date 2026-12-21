extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world = load("res://scenes/world.tscn").instantiate()
	world.world_seed = 1234
	world.save_root = "user://decay_"+str(Time.get_ticks_usec())
	world.load_radius = 0
	root.add_child(world)
	for frame in 500:
		await physics_frame
		if world._living.initialized and world._living.vaults.plans.has(Vector2i.ZERO): break
	var vaults = world._living.vaults
	var plan:Dictionary = vaults.plans[Vector2i.ZERO]
	assert(not plan.is_empty())
	world.player.view_yaw = PI*.68
	world.player.view_pitch = -.15
	world.player.global_position = Vector3(plan.rooms[0])+Vector3(.85,.86,.15)
	world.player.velocity = Vector3.ZERO
	for frame in 100: await physics_frame
	var node:Node3D = vaults.active[Vector2i.ZERO].root
	if "--standalone" in OS.get_cmdline_user_args() and not node.has_node("VaultDecay0"):
		load("res://scripts/vault_decay.gd").dress(node,plan)
	assert(node.has_node("VaultDecay0"))
	for phase in ["before","after"]:
		for i in plan.rooms.size():
			node.get_node("VaultDecay%d"%i).visible = phase=="after"
		for frame in 4: await RenderingServer.frame_post_draw
		var path:String = OS.get_user_data_dir()+"/decay_"+phase+".png"
		var err := root.get_texture().get_image().save_png(path)
		assert(err==OK)
		print(path)
	quit()
