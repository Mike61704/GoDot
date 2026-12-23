extends SceneTree

func _initialize() -> void:
	run.call_deferred()
	create_timer(55).timeout.connect(func(): quit(1))

func run() -> void:
	var world = load("res://scenes/world.tscn").instantiate()
	world.world_seed = 1234
	world.save_root = "user://wax_"+str(Time.get_ticks_usec())
	world.load_radius = 0 if DisplayServer.get_name()=="headless" else 2
	root.add_child(world)
	for frame in 500:
		await physics_frame
		if world._living.initialized and world._living.vaults.plans.has(Vector2i.ZERO): break
	var vaults = world._living.vaults
	var plan:Dictionary = vaults.plans[Vector2i.ZERO]
	assert(not plan.is_empty())
	world._living.hurt_until = 99999.0
	var player = world.player
	player.view_yaw = atan2(-2.0,-3.8)
	player.view_pitch = -.16
	player.global_position = Vector3(plan.rooms[0])+Vector3(.5,.86,.5)
	player.velocity = Vector3.ZERO
	for frame in 90: await physics_frame
	var node:Node3D = vaults.active[Vector2i.ZERO].root
	await capture("entry")
	if not node.has_node("VaultCandles/Stand0"):
		print("Missing entry candelabrum")
		quit(1)
		return
	var candles := node.get_node("VaultCandles")
	print("ENTRY ",plan.rooms[0]," ",candles.get_child(0).position)
	await capture("motion")
	var signatures := {}
	for world_seed in [1234,1337,5531]:
		var gen := WorldGen.new()
		gen._setup(world_seed)
		for version in [1,3]:
			var layout := preload("res://scripts/deep_vault.gd").plan(gen,0,0,version)
			if layout.is_empty(): continue
			var probe := Node3D.new()
			world._living.add_child(probe)
			preload("res://scripts/vault_decay.gd").dress(probe,layout)
			var signature := check(probe.get_node("VaultCandles"),layout)
			probe.free()
			if signature.is_empty():
				print("Missing wax clusters or stand for ",world_seed," version ",version)
				quit(1)
				return
			signatures[signature] = true
			if world_seed==1234 and version==3: assert(check(candles,plan)==signature)
	assert(signatures.size()>=3)
	for item in candles.get_children():
		if DisplayServer.get_name()=="headless": break
		if item.name.begins_with("Wax") :
			var center := Vector3(plan.rooms[int(item.name.trim_prefix("Wax"))])+Vector3(.5,0,.5)
			var dir:Vector3 = item.position-center
			player.global_position = center+Vector3(1.12,.86,0)
			dir.x -= 1.12
			player.velocity = Vector3.ZERO
			player.view_yaw = atan2(-dir.x,-dir.z)
			player.view_pitch = -.54
			print("WAX ",center," ",item.position)
			for frame in 55: await physics_frame
			candles.hide()
			await capture("wax_before")
			candles.show()
			await capture("wax")
			break
	print("VAULT_CANDLES_OK layouts=",signatures.size()," groups=",candles.get_child_count())
	quit()

func capture(label:String) -> void:
	if DisplayServer.get_name()=="headless": return
	for frame in 5: await RenderingServer.frame_post_draw
	var path := OS.get_user_data_dir()+"/candles_"+label+".png"
	assert(root.get_texture().get_image().save_png(path)==OK)
	print(path)

func check(group:Node,plan:Dictionary) -> String:
	var signature := ""
	assert(group.get_child_count()<=12)
	for item:MeshInstance3D in group.get_children():
		var index := int(str(item.name))
		var room:Vector3i = plan.rooms[index]
		assert(not plan.switches.has(room))
		var offset := item.position-Vector3(room)-Vector3(.5,0,.5)
		var bounds:AABB = item.transform*item.get_aabb()
		bounds.position -= Vector3(room)+Vector3(.5,0,.5)
		assert(bounds.position.x>1.5 and bounds.position.z>1.5,str([item.name,bounds]))
		assert(minf(bounds.end.x,bounds.end.z)<2.5)
		if index%4!=0: assert(maxf(bounds.end.x,bounds.end.z)<2.5)
		assert(absf(bounds.position.y)<.001)
		assert(item.get_child_count()==1 and item.get_child(0) is OmniLight3D)
		var light := item.get_child(0) as OmniLight3D
		assert(not light.shadow_enabled and light.distance_fade_enabled and light.omni_range<=3.5)
		var shader := item.mesh.surface_get_material(0) as ShaderMaterial
		assert(shader and shader.get_shader_parameter("count")>=3)
		signature += str(item.name,offset)
	return signature if "Wax" in signature and "Stand" in signature else ""
