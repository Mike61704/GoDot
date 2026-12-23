extends SceneTree

const Vault = preload("res://scripts/deep_vault.gd")
const SEED := 5531

func _initialize() -> void:
	check.call_deferred()

func check() -> void:
	for cell in [Vector2i(-5,1),Vector2i(-4,1),Vector2i(-5,-3),Vector2i(-5,-4)]:
		if not await traverse(cell):
			quit(1)
			return
	print("VAULT_STAIRS_OK")
	quit()

func traverse(cell:Vector2i) -> bool:
	var gen := WorldGen.new()
	gen._setup(SEED)
	var p := Vault.plan(gen,cell.x,cell.y)
	var rd := WorldGen.generate_region(SEED,cell.x,cell.y)
	var m:Vector3i = p.marker
	assert(WorldGen.block_at(rd,m.x,m.y,m.z)==p.marker_id)
	print("Checking ",cell," style ",p.style," grade ",p.grade)
	var stage := Node3D.new()
	root.add_child(stage)
	var e := Vector3(p.entry)+Vector3(.5,0,.5)
	var b := Vector3(p.boss)+Vector3(.5,0,.5)
	var visual := DisplayServer.get_name()!="headless"
	for x in range(int(e.x-20)>>4,(int(e.x+20)>>4)+1):
		for z in range(int(e.z-24)>>4,(int(b.z+12)>>4)+1):
			if not visual and (z<int(e.z-15)>>4 or z>int(e.z+24)>>4 or x!=int(e.x)>>4): continue
			for y in range(int(b.y-2)>>4,(int(e.y+17)>>4)+1):
				var mi := MeshInstance3D.new()
				mi.mesh = Mesher.build_chunk_mesh(rd,x,y,z)
				if mi.mesh.get_surface_count()==0:
					mi.free()
					continue
				mi.position = Vector3(x,y,z)*16
				stage.add_child(mi)
				if x==int(e.x)>>4 and z<=int(e.z+24)>>4: mi.create_trimesh_collision()
	Vault.dress(stage,p)
	if visual:
		var cam := Camera3D.new()
		stage.add_child(cam)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-55,140,0)
		sun.shadow_enabled = true
		stage.add_child(sun)
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color("687382")
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color("abbfdc")
		env.ambient_light_energy = .48
		cam.environment = env
		for view in [[e+Vector3(2,4,-14),e+Vector3(0,4,0),"entry"],[b+Vector3(0,1.6,-9),b+Vector3(0,2,0),"hall"]]:
			cam.position = view[0]
			cam.look_at(view[1])
			for frame in 6: await process_frame
			await RenderingServer.frame_post_draw
			var path := "user://vault_%s_%s.png"%[p.style,view[2]]
			print(ProjectSettings.globalize_path(path)," ",root.get_texture().get_image().save_png(path))
	var player = preload("res://scenes/player.tscn").instantiate()
	player.external_drive = true
	player.position = e+Vector3(0,.9+p.grade,-14)
	stage.add_child(player)
	for direction in [-1,1]:
		for tick in 800:
			await physics_frame
			player.move_and_turn(1.0/60,Vector2(0,direction),0,0)
			if direction<0 and player.position.z>=e.z+23: break
			if direction>0 and player.position.z<=e.z-14: break
		print("Walk from ",e," delta ",player.position-e)
		if (direction<0 and player.position.z<e.z+23) or (direction>0 and player.position.z>e.z-14):
			push_error("Player cannot traverse vault steps")
			return false
	stage.queue_free()
	await process_frame
	return true
