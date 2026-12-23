extends "res://tests/highway_stairs_test.gd"
## Search by actual grade, not arm index. Capture mode renders the same hill.
func hill(roads:Array) -> PackedVector3Array:
	var route := PackedVector3Array()
	var best := 0
	for path:PackedVector3Array in roads:
		for i in range(17,path.size()-13):
			var rise := absi(int(path[i+9].y-path[i].y))
			var diagonal := 0
			for j in range(i,i+9):
				var d := path[j+1]-path[j]
				if d.y and d.x and d.z: diagonal += 1
			if rise>0 and 2*rise+diagonal>best:
				best = 2*rise+diagonal
				route = path.slice(i-3,i+13)
				if path[i].y>path[i+9].y: route.reverse()
	return route

func run():
	var rd := WorldGen.generate_region(1337,0,0)
	var route := hill(rd.king_roads)
	if route.is_empty():
		print("FAIL no generated hill: roads=",rd.king_roads.size())
		w.free()
		quit(1)
		return
	print("HIGHWAY_HILL seed=1337 ",route)
	setup(route[0])
	w._register_region(Vector2i.ZERO,rd,"given")
	var c := Vector2i(floori(route[7].x)>>4,floori(route[7].z)>>4)
	var render := DisplayServer.get_name()!="headless"
	var n := 2 if render else 1
	for x in range(maxi(c.x-n,0),mini(16,c.x+n+1)):
		for z in range(maxi(c.y-n,0),mini(16,c.y+n+1)): w._mount_col(Vector2i.ZERO,x,z)
	live._physics_process(1.0/60)
	await physics_frame
	await physics_frame
	check(not stairs.active.is_empty(),"no highway steps")
	if render: await capture(route)
	else:
		for leg in 2:
			for j in range(1,route.size()):
				var goal := route[j]
				for frame in 60:
					await physics_frame
					var delta:Vector3 = goal-w.player.position
					delta.y = 0
					if delta.length()<.23: break
					w.player.move_and_turn(1.0/60,Vector2(delta.x,-delta.z).normalized(),0,0)
					if frame==59:
						check(false,"walk stopped %s toward %s"%[w.player.position,goal])
				if failed: break
			print("walk ",leg," ended at ",w.player.position)
			route.reverse()
		await ride(route)
	WorldRoot.worlds_ref = {}
	w.free()
	await process_frame
	if not failed: print("HIGHWAY_STAIRS_VIEW_OK" if render else "HIGHWAY_STAIRS_TRAVEL_OK")
	quit(int(failed))

func ride(route:PackedVector3Array):
	var ride = live.horse_ride
	var start := route[0]
	w.player.position = start+Vector3.UP*.85+(start-route[1]).normalized()*1.5
	if not ride.buy(live,start):
		check(false,"buy horse")
		return
	var key = live.state.steeds.keys()[0]
	live.state.steeds[key].saddle = true
	var horse:Node3D = live.actors[key].node
	w.player.camera().look_at(start+Vector3.UP*1.25)
	ride.tick(live,start)
	ride.hint(live,w.player.position-ride.HIP,true)
	check(ride.mounted,"mount")
	for leg in 2:
		Input.action_press("move_forward")
		for j in range(1,route.size()):
			for frame in 60:
				var delta := route[j]-horse.position
				delta.y = 0
				if delta.length()<.38: break
				w.player.view_yaw = atan2(-delta.x,-delta.z)
				stairs.tick(live,horse.position)
				ride.drive(w.player,1.0/60)
				if frame==59:
					check(false,"horse stopped %s toward %s"%[horse.position,route[j]])
					Input.action_release("move_forward")
					return
		Input.action_release("move_forward")
		for i in 20: ride.drive(w.player,1.0/60)
		check(ride.mounted and not ride.motion.flying and horse.position.distance_to(route[-1])<1.5,"ride endpoint")
		print("ride ",leg," ended at ",horse.position)
		route.reverse()

	stairs.tick(live,start+Vector3.RIGHT*200)
	await physics_frame
	check(w.player.get_collision_exceptions().is_empty(),"mounted stair exceptions survived stream-out")
	stairs.tick(live,start)
	ride._dismount(live)
	stairs.tick(live,w.player.position)
	check(not ride.mounted and w.player.get_collision_exceptions().is_empty(),"dismount did not restore collision")

func capture(route:PackedVector3Array):
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.current = true
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42,-30,0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("b4d6ee")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e1edff")
	env.ambient_light_energy = .65
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 18
	env.fog_depth_end = 36
	env.fog_light_color = env.background_color
	camera.environment = env
	for view in ["stairs","survey","before"]:
		camera.position = route[0]+Vector3.UP*1.6
		if view=="survey": camera.position += Vector3(4,7,-3)
		if view=="before":
			for step in stairs.active.values(): step.body.hide()
		camera.look_at(route[4])
		for i in 5: await RenderingServer.frame_post_draw
		var path := ProjectSettings.globalize_path("user://highway_stairs_"+view+".png")
		check(root.get_texture().get_image().save_png(path)==OK,"capture")
		print("HIGHWAY_VIEW ",path," eye=",camera.position)
