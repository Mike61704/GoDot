extends "res://tests/kiln_world.gd"
## Production horse, steering and meshed collisions, no jumps or warps.
const B = Blocks.Id
var render := DisplayServer.get_name()!="headless"
var crossed := 0
var planks := 0
var river := 0

func run():
	w.streaming = true
	w._cfg_seed = 1337
	w._save_base = "user://ride_"+str(Time.get_ticks_usec())
	root.add_child(w)
	for cell:Vector2i in [Vector2i.ZERO,Vector2i.DOWN]:
		w.regions[cell] = WorldGen.generate_region(w._cfg_seed,cell.x,cell.y)
	WorldRoot.worlds_ref = w.regions
	var route := PackedVector3Array()
	var onward := PackedVector3Array()
	for arm in w.regions[Vector2i.ZERO].king_roads:
		if arm[-1].z==255.5: route = arm.duplicate()
	for arm in w.regions[Vector2i.DOWN].king_roads:
		if arm[-1].z==256.5: onward = arm.duplicate()
	assert(not route.is_empty() and not onward.is_empty())
	assert(route[-1]+Vector3.BACK==onward[-1])
	onward.reverse()
	route.append_array(onward)
	var start := route[0]
	var columns := {}
	var focus := -1
	for j in route.size():
		var p := Vector3i(route[j].floor())
		var c := Vector2i(p.x>>8,p.z>>8)
		if focus==-1 and w.regions[c].biomes[(p.x&255)+256*(p.z&255)]==WorldGen.Biome.RIVER:
			focus = j
		for dx in [-1,1]:
			for dz in [-1,1]: columns[Vector2i((p.x+dx)>>4,(p.z+dz)>>4)] = true
	assert(focus>0)
	if render:
		var center := Vector2i(floori(route[focus].x)>>4,floori(route[focus].z)>>4)
		for dx in range(-2,3):
			for dz in range(-2,3): columns[center+Vector2i(dx,dz)] = true
	for column:Vector2i in columns:
		var c := Vector2i(column.x>>4,column.y>>4)
		var g := WorldRoot.build_column_geometry(w.regions[c],column.x&15,column.y&15,w._nbrs_for(c))
		var terrain := StaticBody3D.new()
		terrain.position = Vector3(c.x*256,0,c.y*256)
		w.add_child(terrain)
		var shape := CollisionShape3D.new()
		shape.shape = g.shape
		terrain.add_child(shape)
		if render:
			var mesh := MeshInstance3D.new()
			mesh.mesh = g.mesh
			terrain.add_child(mesh)
	var inv := PlayerInventory.new()
	inv.save_path_override = w._seed_save_dir().path_join("player_save.json")
	w.add_child(inv)
	w._inventory = inv
	w._inv_loaded = true
	inv.ensure_ready()
	inv.set_creative(false)
	w.player = preload("res://scenes/player.tscn").instantiate()
	w.player.external_drive = true
	w.player.position = start+Vector3(0,.85,-1.5)
	w.add_child(w.player)
	var live = preload("res://scripts/living_world.gd").new()
	w._living = live
	w.add_child(live)
	live.set_physics_process(false)
	live.set_process(false)
	await physics_frame
	await physics_frame
	var ride = live.horse_ride
	assert(ride.buy(live,start))
	var key = live.state.steeds.keys()[0]
	live.state.steeds[key].saddle = true
	var horse:Node3D = live.actors[key].node
	w.player.camera().look_at(start+Vector3.UP*1.25)
	ride.tick(live,start)
	ride.hint(live,w.player.position-ride.HIP,true)
	assert(ride.mounted)
	for leg in 2:
		var before := crossed
		var wet := river
		Input.action_press("move_forward")
		for j in range(1,route.size()):
			var target := route[j]
			for tick in 60:
				var diff := target-horse.position
				diff.y = 0
				if diff.length()<.38: break
				w.player.view_yaw = atan2(-diff.x,-diff.z)
				var old := floori(horse.position.z)>>8
				ride.drive(w.player,1.0/60)
				if old!=floori(horse.position.z)>>8: crossed += 1
				if tick==59:
					print("FAIL leg=",leg," point=",j," stuck=",horse.position," target=",target)
					quit(1)
					return
			assert(ride.mounted and not ride.motion.flying and absf(horse.position.y-target.y)<=1)
			if render and not leg and j==focus: await capture(route,focus)
			var q := Vector3i(horse.position.floor())
			if w.get_block_world(q.x,q.y-1,q.z)==B.PLANKS:
				planks += 1
				var cell := Vector2i(q.x>>8,q.z>>8)
				if w.regions[cell].biomes[(q.x&255)+256*(q.z&255)]==WorldGen.Biome.RIVER: river += 1
		Input.action_release("move_forward")
		for tick in 20: ride.drive(w.player,1.0/60)
		print("leg=",leg," from=",route[0]," to=",route[-1]," actual=",horse.position," river=",river-wet)
		assert(crossed==before+1 and river-wet>=3 and horse.position.distance_to(route[-1])<1.5)
		route.reverse()
	print("KING_ROADS_RIDE_OK points=",route.size()," seams=",crossed," planks=",planks," river=",river)
	WorldRoot.worlds_ref = {}
	w.free()
	await process_frame
	quit()

func capture(route:PackedVector3Array,focus:int):
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.current = true
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("b4d6ee")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e1edff")
	env.ambient_light_energy = .7
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 24
	env.fog_depth_end = 48
	env.fog_light_color = env.background_color
	camera.environment = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42,-30,0)
	sun.shadow_enabled = true
	root.add_child(sun)
	for id in ["side","rider"]:
		var focus_point := route[focus+10]
		camera.position = focus_point+Vector3(-16,8,-11) if id=="side" else w.player.camera().global_position
		camera.look_at(focus_point if id=="side" else route[focus+8])
		for i in 6: await RenderingServer.frame_post_draw
		var path := ProjectSettings.globalize_path("user://king_roads_516_"+id+".png")
		assert(root.get_texture().get_image().save_png(path)==OK)
		print("KING_ROADS_VIEW ",path," eye=",camera.position," aim=",focus_point if id=="side" else route[focus+8])
