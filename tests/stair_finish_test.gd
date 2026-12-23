extends SceneTree

const Homes = preload("res://scripts/village_homes.gd")
const Street = preload("res://scripts/guild_street.gd")
const Gear = preload("res://scripts/frontier_assets.gd")
const Fixture = preload("res://tests/realms_test.gd").Fixture
var village:Node3D
var world := Fixture.new()
var stairs := {}
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	root.add_child(world)
	world.setup()
	var live := preload("res://scripts/living_world.gd").new()
	world.add_child(live)
	live.set_physics_process(false)
	live.populate(Vector3(128,WorldGen.column_height(world.regions[Vector2i.ZERO],128,128)+1,128))
	village = live.homes["(0, 0)/"]
	if DisplayServer.get_name() != "headless": await render()
	for node in village.get_children():
		if node is MeshInstance3D and node.mesh in [Gear.model(801),Gear.model(802),Homes.Kit.stair_mesh(true),Homes.Kit.stair_mesh(false)]:
			assert(not stairs.has(node.position),"Overlapping stairs at %s"%node.position)
			stairs[node.position] = node
			var p := Vector3i(node.global_position.floor())
			if world.get_block_world(p.x,p.y,p.z)!=Blocks.Id.AIR:
				failures += 1
				print("Buried tread ",node.position)
	# Both half steps must continue through the guild turns. Keep flights
	# are two lanes wide with four three-cell runs at each tower.
	var full := 0
	var halves := 0
	for step in stairs.values():
		if step.mesh in [Homes.Kit.stair_mesh(true),Homes.Kit.stair_mesh(false)]:
			halves += 1
			assert(step.find_children("*","CollisionShape3D",true,false).size()==2)
		if is_equal_approx(step.scale.y,1.0): full += 1
	# Seed 1337 also has 45 outer watch, 27 crypt and 30 graded road modules.
	var interior := 9+12+4*2*4*3+5+45+3*9
	if full!=interior+30 or halves!=interior:
		failures += 1
		print("Incomplete flights: ",full," half-step modules: ",halves)
	for c in Homes.LOTS:
		var front := 1 if c.z<0 else -1
		check_entry(c+Vector3(0,0,4*front),front)
	for i in [0,1,3,4,5,6,7]:
		var front := 1 if i<4 else -1
		check_entry(Street.center(i)+Vector3(0,0,5*front),front)
	check_entry(Vector3(19,0,17),-1)
	await walk_entries()
	print("Stair modules: ",stairs.size()," failures: ",failures)
	if failures==0: print("STAIR_FINISH_OK")
	quit(int(failures>0))

func check_entry(p:Vector3,front:int) -> void:
	var step:MeshInstance3D = stairs.get(p)
	if not step or step.basis.z.z*front<=0 or step.scale.y<.18 or step.scale.y>.4:
		failures += 1
		print("Missing or reversed threshold at ",p)

func walk_entries() -> void:
	for chunk in [Vector2i(7,7),Vector2i(7,5),Vector2i(9,9),Vector2i(10,8),Vector2i(11,8)]:
		var body := StaticBody3D.new()
		var col := CollisionShape3D.new()
		col.shape = WorldRoot.build_column_geometry(world.regions[Vector2i.ZERO],chunk.x,chunk.y).shape
		body.add_child(col)
		root.add_child(body)
	var player := preload("res://scenes/player.tscn").instantiate()
	player.external_drive = true
	village.add_child(player)
	village.doors[1].manual = true
	village.tick(.5,.4,Vector3.ZERO)
	for entry in [Vector3(-6,0,-3),Vector3(-7,0,-39),Vector3(19,0,17)]:
		var front := 1 if entry.z<0 else -1
		player.position = entry+Vector3(0,.86,1.4*front)
		player.velocity = Vector3.ZERO
		var peak := 0.0
		for frame in 100:
			await physics_frame
			player.move_and_turn(1.0/60,Vector2(0,front),0,0)
			peak = maxf(peak,player.position.y-.85)
			if (entry.z-player.position.z)*front>1.7: break
		if peak<.15 or (entry.z-player.position.z)*front<=1.7:
			failures += 1
			print("Entry failed ",entry," stopped at ",player.position," rise ",peak)

	player.position = Vector3(38,.86,0)
	player.velocity = Vector3.ZERO
	for goal in [Vector2(49,-9),Vector2(38,0)]:
		for frame in 300:
			await physics_frame
			var dx:float = goal.x-player.position.x
			player.move_and_turn(1.0/60,Vector2(signf(dx) if absf(dx)>.1 else 0.0,0),0,0,false)
			if absf(dx)<.1 and absf(player.position.y-.85-goal.y)<.1: break
			if frame==299:
				failures += 1
				print("Crypt blocked at ",player.position," toward ",goal)

func render() -> void:
	root.size = Vector2i(640,360)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.fov = 62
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
	var sheet := Image.create(1280,1800,false,Image.FORMAT_RGB8)
	var i := 0
	for z in range(4,11):
		for x in range(6,11):
			var part := MeshInstance3D.new()
			part.mesh = WorldRoot.build_column_geometry(world.regions[Vector2i.ZERO],x,z).mesh
			root.add_child(part)
	for view in [[Vector3(-14,1.6,.2),Vector3(-16,.9,-3.8)], [Vector3(-18,1.6,1),Vector3(-16,.9,5)],
		[Vector3(-5,1.6,-35),Vector3(-7,1,-40)], [Vector3(9,1.6,-33),Vector3(7,1,-28)],
		[Vector3(7,1.6,-23),Vector3(9,1.7,-21)], [Vector3(21,1.6,-23),Vector3(23,1.7,-21)],
		[Vector3(17,1.6,13),Vector3(19,1,18)], [Vector3(4.9,1.6,4.8),Vector3(4.5,1.45,7)],
		[Vector3(33.4,4.6,9.1),Vector3(33.6,4.7,7)], [Vector3(19,1.6,27),Vector3(19,1,31)]]:
		camera.position = village.position+view[0]
		camera.look_at(village.position+view[1])
		for frame in 4: await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(image,Rect2i(0,0,640,360),Vector2i(i%2*640,(i>>1)*360))
		i += 1
	var args := OS.get_cmdline_user_args()
	var path := args[0] if not args.is_empty() else "user://stair_finish.png"
	assert(sheet.save_png(path)==OK)
