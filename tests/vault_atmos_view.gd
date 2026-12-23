extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var phase := args[0] if args else "fresh"
	var world = load("res://scenes/world.tscn").instantiate()
	world.world_seed = 1234
	world.save_root = "user://vault_atmos_" + (args[1] if args.size()>1 else str(Time.get_ticks_usec()))
	world.load_radius = 0
	root.add_child(world)
	for frame in 500:
		await physics_frame
		if world._living.initialized and world._living.vaults.plans.has(Vector2i.ZERO): break
	var vaults = world._living.vaults
	var plan:Dictionary = vaults.plans[Vector2i.ZERO]
	print("VAULT_SOURCE ",world._last_src," ",plan.rooms[0])
	if phase=="before":
		if not world._flush_cell(Vector2i.ZERO):
			quit(1)
			return
	elif phase=="after" and world._last_src!="disk":
		quit(1)
		return
	world._living.hurt_until = 99999.0
	var player = world.player
	var env:Environment = world._env
	var original := env.fog_enabled
	await face(player,Vector3(plan.rooms[0]),Vector3(1,0,1),-.18,phase+"_room")
	var node:Node3D = vaults.active[Vector2i.ZERO].root
	var trap:Vector3i = plan.traps[0]
	var seen := false
	for edge in plan.links:
		if (edge[0]+edge[1])/2==trap:
			var dir := Vector3(edge[1]-edge[0]).normalized()
			await face(player,Vector3(trap)-dir*3.6,dir,-.25,phase+"_plate")
			seen = true
			break
	await face(player,Vector3(plan.boss)+Vector3.FORWARD*6,Vector3.BACK,-.07,phase+"_arena")
	var effect = node.get_node_or_null("VaultAtmosphere")
	var inside:bool = seen and effect!=null and effect.active and not effect.columns.is_empty()
	var mounted:Array = effect.columns.values() if inside else []
	for mi in mounted:
		if is_instance_valid(mi) and not mi.get_surface_override_material(0) is ShaderMaterial: inside = false
	await face(player,Vector3(plan.entry)+Vector3.FORWARD*5,Vector3.BACK,-.1,phase+"_surface")
	for mi in mounted:
		if is_instance_valid(mi) and mi.get_surface_override_material(0)!=null:
			quit(1)
			return
	if not inside or effect.active or not effect.columns.is_empty() or env.fog_enabled!=original:
		print("VAULT_ATMOS_FAIL inside=",inside)
		quit(1)
		return
	print("VAULT_ATMOS_OK ",phase)
	quit()

func face(player,foot:Vector3,dir:Vector3,pitch:float,label:String) -> void:
	player.global_position = foot+Vector3(.5,.86,.5)
	player.velocity = Vector3.ZERO
	player.view_yaw = atan2(-dir.x,-dir.z)
	player.view_pitch = pitch
	for frame in 90: await physics_frame
	if DisplayServer.get_name()=="headless": return
	for frame in 4: await RenderingServer.frame_post_draw
	var path := OS.get_user_data_dir()+"/"+label+".png"
	var err := root.get_texture().get_image().save_png(path)
	assert(err==OK)
	print(path," ",root.get_camera_3d().global_position)
