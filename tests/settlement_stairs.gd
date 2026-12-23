extends SceneTree

const RegionWorld = preload("res://tests/settlement_variety.gd").RegionWorld
const Sites = preload("res://scripts/realm_sites.gd")
const Street = preload("res://scripts/guild_street.gd")
const Living = preload("res://scripts/living_world.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 511
	for sample in 2:
		var world := RegionWorld.new()
		world._cfg_seed = rng.randi_range(100,99999)
		root.add_child(world)
		world.add_child(world.player)
		world.add_child(world._inventory)
		var live := Living.new()
		world.add_child(live)
		live.set_physics_process(false)
		var cell := Vector2i.ZERO
		for i in range(1,10000):
			cell = Vector2i(i%101-50,floori(i/101.0)-50)
			var plan := Sites.plan(live.gen,cell.x,cell.y)
			if plan.get("town",false) and not plan.get("city",false) and plan.keep==bool(sample): break
		var site := Sites.plan(live.gen,cell.x,cell.y)
		print("Guild seed=",world._cfg_seed," cell=",cell," site=",site)
		var data := WorldGen.generate_region(world._cfg_seed,cell.x,cell.y)
		world.regions[cell] = data
		var offset := Vector3(cell.x*256,0,cell.y*256)
		var base := offset+Vector3(site.center)+Vector3(.5,1,.5)
		live.populate(base)
		var town = live.homes[str(cell)+"/"]
		var center:Vector3i = site.center
		for x in range((center.x+2)>>4,((center.x+26)>>4)+1):
			for z in range((center.z-30)>>4,((center.z-19)>>4)+1):
				var geo := WorldRoot.build_column_geometry(data,x,z)
				var body := StaticBody3D.new()
				world.add_child(body)
				body.position = offset
				var shape := CollisionShape3D.new()
				shape.shape = geo.shape
				body.add_child(shape)
				var part := MeshInstance3D.new()
				part.mesh = geo.mesh
				body.add_child(part)
		if DisplayServer.get_name() != "headless": await capture(town)
		var player = preload("res://scenes/player.tscn").instantiate()
		player.external_drive = true
		town.add_child(player)
		for i in [6,7]:
			var c := Street.center(i)
			var h := 9 if i==6 else 12
			await physics_frame
			# Probe both ends of each half; quarter stairs and invisible ramps
			# must not substitute for the two visible walking surfaces.
			var space = town.get_world_3d().direct_space_state
			for depth in [-.40,-.10,.10,.40]:
				var p:Vector3 = base+c+Vector3(3,0,2+depth)
				var hit:Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.3,p))
				if hit.is_empty() or absf(hit.position.y-p.y-(.5 if depth<0 else 1.0))>.01:
					print("Misaligned half step ",i," z=",depth," top=",hit.get("position"))
					failures += 1
			var route := [Vector3(0,0,-5),Vector3(0,0,1),Vector3(3,0,1),Vector3(3,2,3.05),
				Vector3(-3.05,8,3),Vector3(-3,h,9-h),Vector3(-1,h,9-h)]
			check_resident(live,base+c,route)
			player.position = c+route[0]+Vector3.UP*.86
			player.velocity = Vector3.ZERO
			for way in 2:
				if not await walk(player,c,route):
					failures += 1
					break
				print(Street.TITLES[i]," reached ",player.position-c)
				route.reverse()
		world.free()
	if not failures: print("SETTLEMENT_STAIRS_OK")
	quit(int(failures>0))

# Residents navigate the voxel stringers, not the player's physics bodies.
# Check the horizontal turns, then require the exact deck and street levels.
func check_resident(live,origin:Vector3,route:Array) -> void:
	var actor := {"node":Node3D.new(),"group":"town"}
	live.add_child(actor.node)
	actor.node.position = origin+route.front()
	for trip in 2:
		for target in route:
			actor.goal = origin+target
			for frame in 120:
				actor.node.position = live.advance(actor,.1)
				var delta:Vector3 = actor.goal-actor.node.position
				if Vector2(delta.x,delta.z).length()<.08: break
				if frame==119:
					failures += 1
					print("Resident blocked at ",actor.node.position-origin," toward ",target)
		if actor.node.position.distance_to(actor.goal)>.1: failures += 1
		print("Resident reached ",actor.node.position-origin)
		route.reverse()
	actor.node.free()

func walk(player,c:Vector3,route:Array) -> bool:
	for point in route:
		for frame in 180:
			await physics_frame
			var d:Vector3 = c+point-player.position
			var move := Vector2(d.x,-d.z)
			player.move_and_turn(1.0/60,move.normalized() if move.length()>.065 else Vector2.ZERO,0,0,false)
			if move.length()<=.065 and absf(d.y+.85)<.15: break
			if frame==179:
				print("Blocked in ",c," at ",player.position-c," toward ",point)
				return false
	return true

func capture(town) -> void:
	root.size = Vector2i(720,480)
	var camera := Camera3D.new()
	town.add_child(camera)
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e2edff")
	env.ambient_light_energy = .65
	camera.environment = env
	for i in [6,7]:
		camera.position = Street.center(i)+Vector3(.35,1.6,.15)
		camera.look_at(town.position+Street.center(i)+Vector3(2,1.65,3))
		for frame in 5: await RenderingServer.frame_post_draw
		var path := OS.get_environment("APPDATA")+"/guild%d.png"%i
		assert(root.get_texture().get_image().save_png(path)==OK)
		print("Guild view ",path)
