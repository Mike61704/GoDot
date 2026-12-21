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
	assert(node.has_node("VaultDecay0") and node.has_node("VaultCrown"))
	for phase in ["before","after"]:
		for child in node.get_children():
			if child is MultiMeshInstance3D and child.name.begins_with("Vault"):
				child.visible = phase=="after"
		await capture(phase)
	var seen := {}
	for i in plan.rooms.size():
		var geometry := preload("res://scripts/vault_decay.gd").new()
		geometry._room(plan,i)
		if seen.has(geometry.theme): continue
		seen[geometry.theme] = true
		var dir := geometry.focal_point
		await face(world.player,Vector3(plan.rooms[i]),dir,-.39 if geometry.theme==geometry.SCRIPTORIUM else -.24,"room%d"%geometry.theme)
	var traps:Array = plan.traps
	for i in plan.links.size():
		var edge:Array = plan.links[i]
		var mid:Vector3i = (edge[0]+edge[1])/2
		var kind:int = plan.passages[i] if plan.has("passages") else 0
		var label := "plate" if traps.has(mid) else "hall%d"%kind
		if seen.has(label): continue
		seen[label] = true
		var dir := Vector3(edge[1]-edge[0]).normalized()
		var start := Vector3(mid)-dir*3.7
		var target := Vector3(mid)
		if absi(kind)==1:
			var offset := Vector3(dir.z,0,dir.x)*kind
			start = Vector3(mid)-dir*2+offset*2.45
			target += offset*2.5
		await face(world.player,start,target-start,-.21,label)
	await face(world.player,Vector3(plan.boss)+Vector3.FORWARD*6,Vector3.BACK,0,"boss")
	await face(world.player,Vector3(plan.boss)+Vector3.BACK*2,Vector3.BACK,.045,"crown")
	quit()

func face(player,foot:Vector3,dir:Vector3,pitch:float,label:String) -> void:
	player.global_position = foot+Vector3(.5,.86,.5)
	player.velocity = Vector3.ZERO
	player.view_yaw = atan2(-dir.x,-dir.z)
	player.view_pitch = pitch
	for frame in 28: await physics_frame
	await capture(label)

func capture(label:String) -> void:
	for frame in 4: await RenderingServer.frame_post_draw
	var path := OS.get_user_data_dir()+"/decay_"+label+".png"
	var err := root.get_texture().get_image().save_png(path)
	assert(err==OK)
	print(path)