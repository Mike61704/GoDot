extends SceneTree

const Border = preload("res://scripts/borderlands.gd")
const B = Blocks.Id
var world := preload("res://tests/realms_test.gd").Fixture.new()
var live := preload("res://scripts/living_world.gd").new()
var village: Node3D

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	root.add_child(world)
	world.setup()
	world.add_child(live)
	live.set_physics_process(false)
	live.label.hide()
	var center:Vector3i = preload("res://scripts/realm_sites.gd").plan(live.gen,0,0).center
	live.populate(Vector3(center))
	village = live.homes.values()[0]
	assert(village.has_meta("watchtowers"),"LivingWorld must call Border.dress_towers(village)")
	var chunks := {}
	for post in Border.POSTS:
		for dx in [-5,5]:
			for dz in [-5,5]:
				chunks[Vector2i((center.x+post.x+dx)>>4,(center.z+post.y+dz)>>4)] = true
	if DisplayServer.get_name() != "headless":
		for x in range(3,13):
			for z in range(3,12): chunks[Vector2i(x,z)] = true
	for chunk in chunks:
		var geo := WorldRoot.build_column_geometry(world.regions[Vector2i.ZERO],chunk.x,chunk.y)
		var part := MeshInstance3D.new()
		part.mesh = geo.mesh
		root.add_child(part)
		var body := StaticBody3D.new()
		root.add_child(body)
		var shape := CollisionShape3D.new()
		shape.shape = geo.shape
		body.add_child(shape)
	if DisplayServer.get_name() != "headless":
		await render()
		return
	for post in Border.POSTS:
		var x:int = center.x+post.x
		var z:int = center.z+post.y
		assert(world.get_block_world(x,center.y+6,z)==B.PLANKS)
		assert(world.get_block_world(x,center.y+6,z+1)==B.PLANKS)
		assert(world.get_block_world(x+3,center.y+2,z+1)==B.STONE_BRICKS,"Missing enclosed watchtower at "+str(post))
		assert(world.get_block_world(x+3,center.y+7,z)==B.ASHLAR)
	assert(world.get_block_world(center.x-8,center.y+3,center.z+24)==B.THATCH)
	assert(world.get_block_world(center.x-7,center.y+1,center.z+21)==B.FLOWER_YELLOW)
	assert(world.get_block_world(center.x-7,center.y+7,center.z+21)==B.ASHLAR,"Missing southern parapet corner")
	var player = preload("res://scenes/player.tscn").instantiate()
	player.external_drive = true
	village.add_child(player)
	for post in Border.POSTS:
		var p := Vector3(post.x,0,post.y)
		var dir := -1 if post.y>0 else 1
		var lane := -1.0 if post.y>0 else -1.5
		var route := [Vector3(0,0,4*dir),Vector3(0,0,2*dir),Vector3(lane,0,2*dir),
			Vector3(lane,3,-2*dir),Vector3(1.5,3,-2*dir),Vector3(1.5,6,2*dir),
			Vector3(0,6,2*dir),Vector3(0,6,1),Vector3(0,6,0)]
		player.position = p+route.front()+Vector3.UP*.88
		player.velocity = Vector3.ZERO
		for way in 2:
			for point in route:
				if not await walk(player,p+point):
					quit(1)
					return
			print("Watchtower ",post," reached ",player.position)
			route.reverse()
	assert(check_reload(center))
	print("WATCHTOWER_OK")
	quit()

func check_reload(center:Vector3i) -> bool:
	var region:Dictionary = world.regions[Vector2i.ZERO]
	var site := preload("res://scripts/realm_sites.gd").new()
	site.blocks = region.blocks
	site.hm = region.heightmap
	site.center = center
	# One mined coping must not disable an entire flight on reload.
	var c:Vector2i = Border.POSTS[0]
	site.put(c.x+3,6,c.y,B.AIR)
	var reload := preload("res://scripts/village_homes.gd").new()
	live.add_child(reload)
	reload.position = village.position
	Border.dress_towers(reload)
	var count := reload.get_child_count()
	var stair := preload("res://scripts/house_kit.gd").stair_mesh(false)
	var treads := 0
	for node in reload.get_children():
		if node is MeshInstance3D and node.mesh==stair: treads += 1
	assert(treads==45,"Missing modular stairs on reload")
	Border.dress_towers(reload)
	assert(reload.get_child_count()==count)
	assert(world.get_block_world(center.x+c.x+3,center.y+6,center.z+c.y)==B.AIR)
	# A legacy roof and hewn-oak stairs must not receive a second staircase.
	for post in Border.POSTS:
		site.put(post.x,12,post.y,B.OAK_SHINGLES)
		site.put(post.x-1,1,post.y+1,B.HEWN_OAK)
	var legacy := preload("res://scripts/village_homes.gd").new()
	live.add_child(legacy)
	legacy.position = village.position
	Border.dress_towers(legacy)
	assert(legacy.get_child_count()==0,"Overlaid legacy stair")
	legacy.free()
	reload.free()
	return true

func walk(player,target:Vector3) -> bool:
	for frame in 180:
		await physics_frame
		var d:Vector3 = target-player.position
		var move := Vector2(d.x,-d.z)
		player.move_and_turn(1.0/60,move.normalized() if move.length()>.1 else Vector2.ZERO,0,0)
		if move.length()<=.1 and absf(d.y+.85)<.15: return true
	push_error("Blocked at %s walking to %s" % [player.position,target])
	return false

func render() -> void:
	root.size = Vector2i(640,480)
	var camera := Camera3D.new()
	root.add_child(camera)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("a6cdf3")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy = .68
	env.ambient_light_color = Color("e2edff")
	camera.environment = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42,30,0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var sheet := Image.create(1280,960,false,Image.FORMAT_RGB8)
	var base := village.position+Vector3(-31,0,-5)
	var index := 0
	for view in [[Vector3(7,1.65,10),Vector3(0,4,0)], [Vector3(-2,14,3),Vector3(0,5,0)],
		[Vector3(-1.4,1.6,2.25),Vector3(-1.4,2.1,-1)], [Vector3(1.5,4.6,-2.25),Vector3(1.5,5.2,1)]]:
		camera.position = base+view[0]
		camera.look_at(base+view[1])
		for frame in 6: await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(image,Rect2i(0,0,640,480),Vector2i(index%2*640,(index>>1)*480))
		index += 1
	var path := OS.get_environment("WATCHTOWER_CAPTURE")
	if path.is_empty(): path = "user://watchtower.png"
	var err := sheet.save_png(path)
	if err == OK: print("WATCHTOWER_CAPTURE ",path)
	quit(err)
