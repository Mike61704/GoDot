extends SceneTree

const Site = preload("res://scripts/realm_sites.gd")
const Homes = preload("res://scripts/village_homes.gd")
const Keep = preload("res://scripts/royal_keep.gd")
var site := Site.new()
var village := Homes.new()

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var region := WorldGen.generate_region(1337,0,0)
	site.center = Vector3i(128,WorldGen.column_height(region,128,128),128)
	site.blocks = region.blocks
	site.hm = region.heightmap
	root.add_child(village)
	village.position = Vector3(site.center)+Vector3(.5,1,.5)
	Keep.build(site)
	Keep.dress(village)
	var count := village.get_child_count()
	Keep.dress(village)
	assert(count==village.get_child_count())
	for x in range(21,24):
		for z in range(4,16):
			assert(WorldGen.block_at(region,128+x,site.center.y,128+z)==Blocks.Id.WATER)
			assert(WorldGen.block_at(region,128+x,site.center.y+1,128+z)==Blocks.Id.AIR,"Leat obstructed")
	for x in range(7,11):
		for z in range(7,11):
			var geo := WorldRoot.build_column_geometry(region,x,z)
			var mesh := MeshInstance3D.new()
			mesh.mesh = geo.mesh
			root.add_child(mesh)
			var body := StaticBody3D.new()
			root.add_child(body)
			var col := CollisionShape3D.new()
			col.shape = geo.shape
			body.add_child(col)
	if DisplayServer.get_name() != "headless":
		await render()
		quit()
		return
	for x in [6,32]:
		for z in [7,34]:
			assert(WorldGen.block_at(region,128+x,site.center.y+12,128+z)==Blocks.Id.ASHLAR,"Missing tower deck at %s,%s" % [x,z])
	assert(WorldGen.block_at(region,132,site.center.y+2,136)==Blocks.Id.STONE_BRICKS,"Unsupported stone stair")
	var gear = preload("res://scripts/frontier_assets.gd")
	var counts := {}
	for node in village.get_children():
		if node is MeshInstance3D: counts[node.mesh] = counts.get(node.mesh,0)+1
	for id in [628,506,532,629,630,516,940,933,910,911,934,935,609]:
		if id==628:
			var forge=preload('res://scripts/open_flames.gd')._bases.get(id)
			assert(forge!=null and counts.has(forge),'Missing animated smithy hearth')
		else:
			assert(counts.has(gear.model(id)),"Missing fitting %s" % id)
	await physics_frame
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = CapsuleShape3D.new()
	query.shape.radius = .31
	query.shape.height = 1.8
	for posts in Keep.stations().values():
		for point in posts:
			query.transform.origin = village.position + point + Vector3.UP*.92
			assert(village.get_world_3d().direct_space_state.intersect_shape(query).is_empty(),"Blocked post %s" % point)
	var player = preload("res://scenes/player.tscn").instantiate()
	player.external_drive = true
	village.add_child(player)
	for x in [6,32]:
		for z in [7,34]:
			var dz := 1 if z==7 else -1
			player.position = Vector3(11,.88,3)
			player.velocity = Vector3.ZERO
			var lane := 11 if x==6 else 27
			await walk(player,11,14,0)
			if x==32:
				await walk(player,11,16,0)
				await walk(player,lane,16,0)
			if z==34:
				await walk(player,lane,21,0)
				lane = 6 if x==6 else 32
				await walk(player,lane,21.25,0)
				await walk(player,lane,30,0)
			await walk(player,lane,z-2*dz,0)
			for i in 4:
				var dir := 1 if i%2==0 else -1
				var row:float = x-1.5*dir
				await walk(player,row,z-2*dz*dir,i*3)
				await walk(player,row,z+2*dz*dir,i*3+3)
			await walk(player,x,z-2*dz,12)
			await walk(player,x,z,12)
			print("Tower ascent ",player.position)
			if x==6 and z==7:
				await walk(player,x,z-2,12)
				for i in range(3,-1,-1):
					var dir := 1 if i%2==0 else -1
					var row:float = x-1.5*dir
					await walk(player,row,z+2*dir,i*3+3)
					await walk(player,row,z-2*dir,i*3)
				print("Tower descent ",player.position)
	player.position = Vector3(11,.88,3)
	player.velocity = Vector3.ZERO
	for point in [Vector3(11,0,14),Vector3(19,0,14),Vector3(19,1,31),Vector3(19,0,25.5),
		Vector3(9,0,25.5),Vector3(9,0,26.7),Vector3(9,0,25.5),Vector3(29,0,25.5),Vector3(29,0,26.6)]:
		await walk(player,point.x,point.z,point.y)
	player.position = Vector3(11,.88,3)
	player.velocity = Vector3.ZERO
	await walk(player,11,19,0)
	await walk(player,8,19,0)
	print("ROYAL_KEEP_OK")
	quit()

func walk(player,x:float,z:float,y:int) -> void:
	for frame in 400:
		await physics_frame
		var p:Vector3 = player.position
		var delta := Vector2(x-p.x,p.z-z)
		player.move_and_turn(1.0/60,delta.normalized() if delta.length()>.1 else Vector2.ZERO,0,0)
		if delta.length()<=.1 and absf(p.y-.85-y)<.15: return
	push_error("Blocked at %s walking to %s" % [player.position,Vector3(x,y,z)])
	quit(1)
	await tree_changed

func render() -> void:
	root.size = Vector2i(800,450)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.fov = 70
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = ProceduralSkyMaterial.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e2edff")
	env.ambient_light_energy = .72
	camera.environment = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42,150,0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var sheet := Image.create(1600,2250,false,Image.FORMAT_RGB8)
	var i := 0
	for view in [[Vector3(42,30,-8),Vector3(19,4,20)], [Vector3(11,1.6,-2),Vector3(11,4,5)],
		[Vector3(19,1.6,11),Vector3(19,4,19)], [Vector3(19,1.6,19),Vector3(19,2,31)],
		[Vector3(11.7,1.6,24.6),Vector3(9,.95,28)], [Vector3(26.5,1.6,24.7),Vector3(29,1,28)],
		[Vector3(12,1.6,18.5),Vector3(6,1.25,18)], [Vector3(5,1.6,5),Vector3(5,2.3,8)],
		[Vector3(19,2.6,28.5),Vector3(19,2.6,33)], [Vector3(18,1.6,25.5),Vector3(16,.9,24)]]:
		camera.position = village.position+view[0]
		camera.look_at(village.position+view[1])
		for frame in 4: await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(image,Rect2i(0,0,800,450),Vector2i(i%2*800,(i>>1)*450))
		i += 1
	var args := OS.get_cmdline_user_args()
	var path := args[0] if not args.is_empty() else "user://royal_keep.png"
	assert(sheet.save_png(path)==OK)
	print("ROYAL_RENDER_OK ",path)
