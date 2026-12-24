extends "res://tests/highway_stairs_test.gd"
## Saddle up for a long rotated flight of placed stairs. No auto-jump.
const BASE := 81
const TOE := 13
const LANE := 8
const LOW := Vector3(14.5,BASE,LANE+.5)
const HIGH := Vector3(4.5,BASE+8,LANE+.5)

func run():
	setup(LOW)
	var rd := preload("res://tests/mesher_test.gd")._blank_rd()
	for x in 16:
		var foot := BASE+clampi(TOE-x,0,8)
		for z in range(LANE-2,LANE+3):
			# Four blocks from base to roof at the top tread, three above the landing.
			if x>=3: WorldGen.set_block(rd,x,maxi(85,mini(92,foot+5)),z,B.STONE)
			for y in range(BASE-2,foot): WorldGen.set_block(rd,x,y,z,B.STONE)
	w._register_region(Vector2i.ZERO,rd,"given")
	w._mount_col(Vector2i.ZERO,0,0)
	for lane in 2:
		for i in 8:
			var at := Vector3i(TOE-i,BASE+i,LANE+lane)
			live.decor.records[str(at)] = live.decor.plan(1210 if lane==0 else 1200,at,Vector3.LEFT,Vector3i.UP)
	live.decor.stream(LOW)
	await physics_frame
	await physics_frame
	var ride = live.horse_ride
	w.player.position = LOW+ride.HIP+Vector3.BACK*1.5
	if not ride.buy(live,LOW):
		print("FAIL buy horse")
		quit(1)
		return
	var key = live.state.steeds.keys()[0]
	live.state.steeds[key].saddle = true
	var horse:Node3D = live.actors[key].node
	w.player.camera().look_at(LOW+Vector3.UP*1.25)
	ride.tick(live,LOW)
	ride.hint(live,w.player.position-ride.HIP,true)
	check(ride.mounted,"mount")
	for leg in 4:
		var lane := Vector3.BACK if leg>=2 else Vector3.ZERO
		var start := (LOW if leg%2==0 else HIGH)+lane
		var goal := (HIGH if leg%2==0 else LOW)+lane
		horse.position = start
		w.player.position = start+ride.HIP
		ride.motion.velocity = Vector3.ZERO
		w.player.view_yaw = PI*.5 if leg%2==0 else -PI*.5
		if leg>=2: Input.action_press("sprint")
		Input.action_press("move_forward")
		var levels := {}
		for frame in 150:
			ride.drive(w.player,1.0/60)
			var q := horse.position
			levels[q.y] = true
			var feet: Vector3 = ride.resume_position(live,w.player)-ride.HIP
			if not ride._clear(live,feet,.39,true):
				check(false,"reload blocked on tread %s stored %s"%[q,feet])
				break
			check(not ride.motion.flying and ride.mounted,"stay mounted and grounded")
			if q.distance_to(goal)<.18: break
		Input.action_release("move_forward")
		Input.action_release("sprint")
		print("LEG ",leg," end=",horse.position," levels=",levels.size())
		check(horse.position.distance_to(goal)<.18 and levels.size()>16,"blocked or skipped treads")
	# Low roof over the landing must stop the rider. Recheck from both sides.
	for x in range(4,8): WorldGen.set_block(rd,x,BASE+10,LANE,B.STONE)
	var motion = ride.motion
	for direction in [Vector3.LEFT,Vector3.RIGHT]:
		var q := LOW if direction==Vector3.LEFT else HIGH
		for i in 130: q = motion._step(live,q,direction*.11,1)
		check(q.x>7.3 if direction==Vector3.LEFT else q==HIGH,"low roof bypass")
		print("LOW_ROOF ",q)
	for x in range(4,8): WorldGen.set_block(rd,x,BASE+10,LANE,B.AIR)
	# A separate vertical obstacle on the path must stay solid.
	preload("res://scripts/village_homes.gd").collider(w,Vector3(10.5,BASE+5,LANE+.5),Vector3(.2,4,1))
	await physics_frame
	var point := LOW
	for i in 130: point = motion._step(live,point,Vector3.LEFT*.11,1)
	check(point.x>10.8 and point.x<12,"wall on flight")
	await create_timer(.7).timeout
	WorldRoot.worlds_ref = {}
	w.free()
	await process_frame
	print("HORSE_STAIRS_FAIL" if failed else "HORSE_STAIRS_OK")
	quit(int(failed))
