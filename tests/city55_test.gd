extends SceneTree

const Site = preload("res://scripts/realm_sites.gd")
const Homes = preload("res://scripts/village_homes.gd")
const B = Blocks.Id
var site := Site.new()
var village := Homes.new()
var region := {}
var layout := {"center":Vector3i(128,105,128),"city":true,"variety":37}

func _initialize() -> void:
	run.call_deferred()

func get_block_world(x:int,y:int,z:int) -> int:
	return WorldGen.block_at(region,x,y,z)

func run() -> void:
	# Four approaches: uphill, downhill and two flats, no pre-existing site.
	region = WorldGen.generate_region(1337,2,3)
	site.center = layout.center
	site.blocks = region.blocks
	site.hm = region.heightmap
	for z in range(256):
		for x in range(256):
			var j:int = x+256*z
			var h:int = 105+clampi(128-z,-4,4)
			for y in range(84,maxi(site.hm[j]+2,h+1)):
				site.blocks[(j<<8)+y] = B.AIR if y>h else (B.GRASS if y==h else B.DIRT)
			site.hm[j] = h
	var city = preload("res://scripts/city55.gd")
	if "variant" in OS.get_cmdline_user_args(): layout.variety = 475
	var baseline := site.blocks.duplicate()
	var terrain := site.hm.duplicate()
	var start := Time.get_ticks_msec()
	site.build(layout,region.blocks,region.heightmap)
	print("City terrain ms ",Time.get_ticks_msec()-start)
	var other := Site.new()
	other.center = site.center
	other.blocks = baseline.duplicate()
	other.hm = terrain.duplicate()
	city.build(other,layout)
	assert(other.blocks==site.blocks and other.hm==site.hm)
	other.blocks = baseline
	other.hm = terrain
	var variation := layout.duplicate()
	variation.variety = 475 if layout.variety==37 else 37
	city.build(other,variation)
	assert(other.blocks!=site.blocks and other.hm!=site.hm)
	assert(get_block_world(179,96,128)==B.DIRT,"Unexpected crypt floor")
	assert(get_block_world(128,109,68)==B.GRAVEL and get_block_world(128,101,188)==B.GRAVEL)
	root.add_child(village)
	village.position = Vector3(site.center)+Vector3(.5,1,.5)
	city.dress(village,self,layout)
	village.refresh(self)
	var count := village.get_child_count()
	city.dress(village,self,layout)
	assert(count==village.get_child_count())
	if city.stations(layout).get("archer",[]).size()!=4:
		print("Missing four accessible tower posts")
		quit(1)
		return
	if village.doors.size()<28:
		print("Missing populated outer streets")
		quit(1)
		return
	print("City homes ",village.doors.size()," children ",count)
	for x in range(4,12):
		for z in range(4,12):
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
	await physics_frame
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = CapsuleShape3D.new()
	query.shape.radius = .31
	query.shape.height = 1.8
	var station_count := 0
	for posts in city.stations(layout).values():
		station_count += posts.size()
		for point in posts:
			var block := site.center+Vector3i(point)
			assert(Blocks.is_solid(get_block_world(block.x,block.y,block.z)),"Unsupported post %s" % point)
			query.transform.origin = village.position + point + Vector3.UP*.92
			assert(village.get_world_3d().direct_space_state.intersect_shape(query).is_empty(),"Blocked post %s" % point)
	print("City stations ",station_count)
	for post in city.stations(layout).villager:
		for z in range(mini(post.z,0),maxi(post.z,0)+1):
			query.transform.origin = village.position + Vector3(post.x,.92,z)
			if not village.get_world_3d().direct_space_state.intersect_shape(query).is_empty():
				print("Blocked city commute ",post," z=",z)
				quit(1)
				return
	var player = preload("res://scenes/player.tscn").instantiate()
	player.external_drive = true
	village.add_child(player)
	player.position = Vector3(0,4.88,-61)
	await walk(player,0,-48,0)
	await walk(player,0,-24,0)
	await walk(player,0,0,0)
	await walk(player,0,12,0)
	await walk(player,0,30,0)
	await walk(player,0,39,1)
	await walk(player,0,30,0)
	for side in [-1,1]:
		await walk(player,side*15,30,0)
		await walk(player,0,30,0)
	for x in [-24,24]:
		for z in [6,44]:
			var dz := 1 if z==6 else -1
			player.position = Vector3(0,.88,15)
			player.velocity = Vector3.ZERO
			await walk(player,x,15,0)
			if z==44: await walk(player,x,34,0)
			await walk(player,x,z-2*dz,0)
			for i in 6:
				var dir := 1 if i%2==0 else -1
				var row:float = x-1.5*dir
				await walk(player,row,z-2*dz*dir,i*3)
				await walk(player,row,z+2*dz*dir,i*3+3)
				if x==-24 and z==6 and i==1:
					await walk(player,-6,4,6)
					await walk(player,6,4,6)
					await walk(player,-6,4,6)
					await walk(player,-24,4,6)
			await walk(player,x,z-2*dz,18)
			await walk(player,x,z,18)
			print("City tower ",player.position)
			if x==-24 and z==6:
				await walk(player,x,z-2,18)
				for i in range(5,-1,-1):
					var dir := 1 if i%2==0 else -1
					var row:float = x-1.5*dir
					await walk(player,row,z+2*dir,i*3+3)
					await walk(player,row,z-2*dir,i*3)
	var door:Dictionary = village.doors[0]
	door.manual = true
	village.tick(.5,.4,village.position)
	player.velocity = Vector3.ZERO
	player.position = door.point+Vector3(0,.88,3)
	await walk(player,door.point.x,door.point.z-3,0)
	await walk(player,door.point.x,door.point.z+3,0)
	player.position = Vector3(0,-3.12,61)
	player.velocity = Vector3.ZERO
	await walk(player,0,49,0)
	await walk(player,0,61,-4)
	print("CITY55_OK")
	quit()

func walk(player,x:float,z:float,y:int) -> void:
	for frame in 400:
		await physics_frame
		var p:Vector3 = player.position
		var delta := Vector2(x-p.x,p.z-z)
		player.move_and_turn(1.0/60,delta.normalized() if delta.length()>.1 else Vector2.ZERO,0,0)
		if delta.length()<=.1 and absf(p.y-.85-y)<.15: return
	for i in player.get_slide_collision_count():
		var hit = player.get_slide_collision(i)
		print(hit.get_collider().get_path()," normal ",hit.get_normal()," at ",hit.get_position()-village.position)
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
	var sheet := Image.create(1600,1800,false,Image.FORMAT_RGB8)
	var i := 0
	for view in [[Vector3(50,72,-61),Vector3(0,0,1)], [Vector3(0,1.6,-17),Vector3(0,6,4)],
		[Vector3(4,1.6,6),Vector3(0,6,20)], [Vector3(0,1.6,20),Vector3(0,4,37)],
		[Vector3(0,1.6,34),Vector3(0,2.6,41)], [Vector3(4,1.6,-26),Vector3(12,2,-18)],
		[Vector3(29,1.6,-12),Vector3(40,2,-19)], [Vector3(24,19.6,6),Vector3(0,5,24)]]:
		camera.position = village.position+view[0]
		camera.look_at(village.position+view[1])
		for frame in 4: await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(image,Rect2i(0,0,800,450),Vector2i(i%2*800,(i>>1)*450))
		i += 1
	var args := OS.get_cmdline_user_args()
	var path := args[0] if not args.is_empty() else "user://city55.png"
	assert(sheet.save_png(path)==OK)
	print("CITY55_RENDER_OK ",path)