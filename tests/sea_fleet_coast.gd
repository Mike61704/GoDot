extends "res://tests/touch_controls_test.gd"

# Seed 572, natural beach in (1,0). Look north, no changed blocks.
const AT := Vector3(330.5,89.9,74.5)
func _run() -> void:
	world.show_hud = true
	world.streaming = true
	world.load_radius = 0
	world.world_seed = 572
	world.save_root = "user://sea_fleet_%d" % Time.get_ticks_usec()
	world.mesh_radius_blocks = 83
	world.spawn_valid = true
	world.spawn_point = AT
	root.add_child(world)
	world._time = .60
	world._cycle_on = false
	var live = world._living
	for frame in 1500:
		await physics_frame
		if not world.player_held_by_stream and world._inv_loaded and world._col_q.is_empty() and world._col_inflight.is_empty() and world._col_ready.is_empty(): break
	for frame in 12: await physics_frame
	var p := world.player.global_position-Vector3.UP*.84
	print('FLEET_BEACH ',p,' cols=',world._cols.size(),' hold=',world.player_held_by_stream,' t=',live.clock)
	check(p.distance_to(AT-Vector3.UP*.9)<.2 and not world.player_held_by_stream,'Natural spawn at waterline')
	var fleet = live.get('sea_fleet')
	check(fleet!=null,'No passing traffic at a streamed coast')
	if fleet:
		for i in 360:
			if fleet.ships.size(): break
			await physics_frame
		check(not fleet.ships.is_empty(),'No ship on deep water from LivingWorld')
		if fleet.ships.size():
			var first = fleet.ships.front()
			var anchor:Vector3 = first.position
			paused = true
			for i in 4: await process_frame
			check(first.position==anchor,'Traffic moved with the pause screen up')
			paused = false
			for i in 24: await physics_frame
			check(first.position.distance_to(anchor)>.9,'Production tick did not resume traffic')
			print('FLEET_LIVE ',anchor,' -> ',first.position)
			# From here advance only fleet time so each capture has the same
			# sky, player position and HUD, independent of graphics speed.
			world.process_mode = Node.PROCESS_MODE_DISABLED
			await observe(live,fleet,p)
	world.queue_free()
	await process_frame
	await process_frame
	if failures==0: print('SEA_FLEET_COAST_OK')
	quit(int(failures!=0))

func capture(label:String):
	for frame in 4: await RenderingServer.frame_post_draw
	var dest := ProjectSettings.globalize_path('user://fleet-'+label+'.png')
	print('FLEET_VIEW ',dest)
	check(root.get_texture().get_image().save_png(dest)==OK,'PNG write')

func observe(live,fleet,p:Vector3):
	var seen := {}
	var passes := {}
	var peak := 0
	var launched := 0
	var worst := 0
	for frame in 5400:
		var before := Time.get_ticks_usec()
		fleet.tick(live,p,1.0/60)
		var took := Time.get_ticks_usec()-before
		worst = maxi(worst,took)
		peak = maxi(peak,fleet.ships.size())
		for ship in fleet.ships:
			var key:int = ship.get_instance_id()
			if not seen.has(key):
				launched += 1
				seen[key] = ship.position
				print('FLEET_ARRIVAL ',ship.name,' ',ship.position,' sec=',frame/60.0,' us=',took)
				for other in fleet.ships:
					if other!=ship: check(not other.route.intersects(ship.route),'Overlapping sea lanes')
			if absf(ship.position.x-325.5)>.04 or passes.has(ship.name): continue
			check(ship.position.distance_to(seen[key])>35 and ship.has_node('Deck'),'Crewed ship did not cross bay')
			check(ship.has_node('Foam') and ship.find_children('*','CollisionObject3D',true,false).is_empty(),'Traffic only')
			check(stays_inside(ship),'Geometry exceeds shipping lane')
			var old:Basis = ship.deck.basis
			var sail:bool = ship.has_node('Deck/Streamer')
			check(sail if ship.name!='HerringBoat' else ship.has_node('Deck/Port'),'Missing oar or pennant')
			var hand:Node3D = ship.deck.get_node_or_null('Lookout' if sail else 'Fisher')
			var pose := hand.basis if hand else Basis.IDENTITY
			print('FLEET_PASS ',ship.name,' ',ship.position,' sec=',frame/60.0)
			passes[ship.name] = ship.deck.mesh.get_aabb().size
			if DisplayServer.get_name()!='headless':
				await capture(ship.name)
				await from_helm(live,ship)
			for step in 18: fleet.tick(live,p,1.0/60)
			check(old!=ship.deck.basis,'Motionless deck')
			check(hand and pose!=hand.basis,'Crew does not move independently of the hull')
		if passes.has('SpiceCog') and passes.has('HerringBoat') and passes.has('BlackKite'): break
	check(peak>=2 and peak<=3,'No overlapping traffic or over capacity')
	for title in ['SpiceCog','HerringBoat','BlackKite']:
		check(passes.has(title),'Missing '+title+' crossing')
	if passes.has('SpiceCog') and passes.has('HerringBoat') and passes.has('BlackKite'):
		print('FLEET_SIZES ',passes,' peak=',peak,' worst_us=',worst,' launches=',launched)
		check(passes.HerringBoat.z<6 and passes.SpiceCog.z>8 and passes.BlackKite.z>12,'Three distinct hull lengths')

	schedule(live,fleet,p)

# Every moving mesh, including the raised and extended blades and the flag,
# must stay in the box used by the route planner through a full rocking cycle.
func stays_inside(ship) -> bool:
	var motion:float = ship.phase
	var space := preload('res://scripts/sea_fleet_model.gd').bounds(ship.kind,ship.heading,ship.position,0)
	var pieces = ship.find_children('*','MeshInstance3D',true,false)
	for i in 48:
		ship.phase = TAU*i/48
		ship.animate(0)
		for piece in pieces:
			var occupied:AABB = piece.global_transform*piece.mesh.get_aabb()
			if not space.encloses(occupied):
				print('FLEET_BOUNDS ',ship.name,' ',piece.name,' occupied=',occupied,' room=',space)
				return false
	ship.phase = motion
	ship.animate(0)
	return true

# An additional close pass from a real player seat. No extra camera,
# geometry or changed lighting; restore the north-facing beach view.
func from_helm(live,ship):
	var boat = live.rowboat
	var player := world.player
	var camera:Camera3D = player.camera()
	var spot:Vector3 = ship.position+Vector3(4,0,[8,11,15][ship.kind])
	if not boat._clear(spot,0):
		check(false,'No water for player rowboat at '+str(spot))
		return
	var start := player.global_position
	var aim := camera.transform
	boat._spawn(spot,0,false)
	boat._board(player,false)
	camera.look_at(ship.position+Vector3.UP*[.58,3.2,4.45][ship.kind])
	print('FLEET_HELM ',ship.name,' seat=',player.position)
	await capture(str(ship.name)+'-helm')
	player.global_position = start
	camera.transform = aim
	boat.mounted = false
	boat.hull.free()
	boat.hull = null
	var arm = camera.get_node_or_null('ArmView')
	if arm: arm.visible = boat.arm_visible

func schedule(live,fleet,p:Vector3):
	var counts := [0,0,0]
	var kits := {}
	var launches := 0
	var seen := {}
	var times:Array[int] = []
	var max_active := 0
	for frame in 2600:
		var before := Time.get_ticks_usec()
		fleet.tick(live,p,.1)
		var us := Time.get_ticks_usec()-before
		max_active = maxi(max_active,fleet.ships.size())
		for boat in fleet.ships:
			if seen.has(boat): continue
			seen[boat] = true
			var meshes := []
			for part in boat.find_children('*','MeshInstance3D',true,false): meshes.append(part.mesh)
			if kits.has(boat.kind):
				check(meshes==kits[boat.kind],'Repeated traffic rebuilt the same mesh')
				times.append(us)
			kits[boat.kind] = meshes
			counts[boat.kind] += 1
			launches += 1
		if launches==10: break
	check(counts==[5,4,1] and max_active<=3,'Rare privateer and bounded local traffic: '+str(counts))
	print('FLEET_SCHEDULE ',counts,' peak=',max_active,' repeat_launch_us=',times)

	# Follow the next ship abreast instead of waiting on the beach. The
	# first charted leg ends after 96 blocks, not the visible voyage.
	fleet.tick(live,p-Vector3.UP*110,.1)
	check(fleet.ships.is_empty(),'Teleport left distant ships behind')
	for i in 400:
		fleet.tick(live,p,.1)
		if not fleet.ships.is_empty(): break
	if fleet.ships.is_empty():
		check(false,'No return after teleport')
		return
	var target = fleet.ships.front()
	for frame in 620:
		fleet.tick(live,target.position+Vector3.BACK*10,.1)
		if not target.visible or target.travel>101: break
	print('FLEET_ESCORT ',target.start,' -> ',target.position,' travelled=',target.travel)
	check(target.visible and target.travel>101,'Ship disappeared alongside a following player')
	# Now leave the same ship in the middle of the beach camera's view.
	# It must sail on until it runs out of water, not blink out at 43 m.
	var camera:Camera3D=world.player.camera()
	var original:=camera.transform
	var start:float=target.travel
	for frame in 250:
		camera.look_at(target.position+Vector3.UP)
		fleet.tick(live,p,.1)
		if not target.visible or target.power==0: break
	print('FLEET_WATCH travel=',target.travel,' range=',p.distance_to(target.position),' visible=',target.visible,' speed_fraction=',target.power)
	check(target.visible and target.travel>start+1,'Watched ship vanished off the beach')
	if target.visible:
		check(target.power==0 and not target.foam.visible,'Brake at the edge of navigable water')
		for frame in 20: fleet.tick(live,p,.1)
		check(target.visible,'Stopped ship vanished while watched')
		camera.look_at(camera.global_position+(camera.global_position-target.position))
		for frame in 15: fleet.tick(live,p,.1)
		check(not target.visible,'Offscreen ship never retired')
	# A lookout can brake before the bow reaches the original reservation's end.
	fleet.tick(live,p-Vector3.UP*110,.1)
	fleet._launch(live,fleet.Ship.COG,Vector3.RIGHT,Vector3(330.5,89,45.5),48,false)
	check(fleet.ships.size()==1,'Missing eastbound cog')
	if fleet.ships.size()==1:
		var cog=fleet.ships.front()
		world.edit_block(384,95,45,Blocks.Id.STONE)
		for frame in 400:
			camera.look_at(cog.position+Vector3.UP)
			fleet.tick(live,p,.1)
		check(cog.visible and cog.power==0 and cog.travel>92 and cog.travel<96,'Watch a blocked approach')
		camera.look_at(camera.global_position+(camera.global_position-cog.position))
		for frame in 15: fleet.tick(live,p,.1)
		print('FLEET_BLOCKED_END travel=',cog.travel,' retired=',not cog.visible)
		check(not cog.visible and not fleet.ships.has(cog),'Obstructed ship kept a slot offscreen')
		world.edit_block(384,95,45,Blocks.Id.AIR)
	camera.transform=original
