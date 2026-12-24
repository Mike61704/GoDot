extends 'res://tests/sea_fleet_coast.gd'
## Use the same streamed coast as the player capture, not a flat test pool.
const SEA := WorldGen.SEA_LEVEL
const CELL := Vector2i(1,0)
const DT := 1.0/60

func observe(live,fleet,p:Vector3):
	var ship = fleet.ships.front()
	var origin:Vector3 = ship.position
	var forward:Vector3 = ship.heading
	var post := origin+forward*16
	var start := Time.get_ticks_usec()
	for i in 180: fleet.tick(live,p,DT)
	print('FLEET_TICK_US mean=',(Time.get_ticks_usec()-start)/180.0)
	for moored in [false,true]:
		if moored: live.rowboat._spawn(post,0,false)
		var observer := p if moored else post-Vector3.UP*1.4
		for frame in 300: fleet.tick(live,observer,DT)
		check(ship.visible and fleet.ships.has(ship),'Should heave to, not pop out on approach')
		check(ship.position.distance_to(post)>=(8.0 if moored else 6.0),'Clear bow and moored rowboat')
		if not ship.visible: break
		var wait_at:Vector3 = ship.position
		for frame in 60: fleet.tick(live,observer,DT)
		check(ship.position==wait_at and not ship.foam.visible,'Stop wake while yielding')
		if moored:
			live.rowboat.hull.free()
			live.rowboat.hull = null
		for frame in 90: fleet.tick(live,p,DT)
		check(ship.position.distance_to(wait_at)>1.0 and ship.foam.visible,'Resume after all clear')
		post = ship.position+forward*15
	if not ship.visible: return
	var route:AABB = ship.route
	var rd:Dictionary = world.regions[CELL]
	check(fleet._clear(world,route),'Unchanged route is navigable')
	# Put a one-cell obstacle under the edge of the yard, not on the centreline.
	var x := floori(ship.position.x)
	var z := floori(ship.position.z)+2
	for y in [SEA-1,SEA,SEA+1,SEA+7,SEA+29]:
		var saved := world.get_block_world(x,y,z)
		WorldRoot.apply_edit_static(rd,x&255,y,z,Blocks.Id.STONE)
		check(not fleet._clear(world,route),'Missed shoal, pier, bridge or cavern at y='+str(y))
		WorldRoot.apply_edit_static(rd,x&255,y,z,saved)
	world._flow.levels[Vector3i(x,SEA,z)] = 2
	check(not fleet._clear(world,route),'Partial water is not a sea lane')
	world._flow.levels.erase(Vector3i(x,SEA,z))
	var key := Vector2i(x>>4,z>>4)
	var col:Dictionary = world._cols[key]
	world._cols[key] = {}
	check(not fleet._clear(world,route),'Placeholder column accepted')
	world._cols[key] = col
	world.regions[CELL] = {}
	check(not fleet._clear(world,route),'Placeholder region accepted')
	world.regions[CELL] = rd
	var pier := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(.2,1,.2)
	pier.add_child(shape)
	pier.position = Vector3(x+.5,SEA+6,z+.5)
	root.add_child(pier)
	await physics_frame
	check(not fleet._clear(world,route),'Physics-only bridge through sail')
	pier.free()
	await physics_frame
	check(fleet._clear(world,route),'Clear after bridge removal')
	# A new obstruction six blocks ahead of the bowsprit should stop it
	# before contact, not make the vessel disappear at the last instant.
	var ahead := Vector3i((ship.position+ship.heading*11).floor())
	world.edit_block(ahead.x,SEA+6,ahead.z,Blocks.Id.STONE)
	for frame in 200: fleet.tick(live,p,DT)
	check(ship.visible and ship.position.distance_to(Vector3(ahead))>=6 and not ship.foam.visible,'Approach to edited bridge')
	world.edit_block(ahead.x,SEA+6,ahead.z,Blocks.Id.AIR)
	if not ship.visible: return
	for frame in 60: fleet.tick(live,p,DT)
	check(ship.foam.visible,'Resumed course after removing bridge')
	x = floori(ship.position.x)
	world.edit_block(x,SEA+7,z,Blocks.Id.STONE)
	fleet.tick(live,p,DT)
	check(not ship.visible and not fleet.ships.has(ship),'Sail remained embedded after player edit')
	world.edit_block(x,SEA+7,z,Blocks.Id.AIR)
	await process_frame
	for i in 600:
		fleet.tick(live,p,DT)
		if not fleet.ships.is_empty(): break
	check(not fleet.ships.is_empty(),'Did not return to cleared water')
	if fleet.ships.is_empty(): return
	var next = fleet.ships.front()
	await listen(live,fleet,next)
	key = Vector2i(floori(next.position.x)>>4,floori(next.position.z)>>4)
	col = world._cols[key]
	world._cols.erase(key)
	fleet.tick(live,p,DT)
	check(not next.visible and fleet.ships.is_empty(),'Ship over invisible water')
	world._cols[key] = col
	world.regions.erase(CELL)
	for i in 1500: fleet.tick(live,p,DT)
	check(fleet.ships.is_empty(),'Missing region spawned traffic')
	world.regions[CELL] = rd
	for i in 600: fleet.tick(live,p-Vector3.UP*30,DT)
	check(fleet.ships.is_empty(),'Underground traffic')
	if failures==0: print('SEA_FLEET_SAFETY_OK')

func listen(live,fleet,boat):
	var audio = preload('res://scripts/play_audio.gd')
	check(boat.has_node('Deck/Port') and boat.has_node('Deck/Starboard'),'Two sweep oars')
	var blade:MeshInstance3D = boat.get_node('Deck/Port')
	var initial := blade.basis
	set_meta('audio_probe',true)
	var observer:Vector3 = boat.position+Vector3.BACK*11
	var heard := false
	for frame in 140:
		fleet.tick(live,observer,DT)
		if not audio.deadlines.has('trail.oar'): continue
		var low := INF
		for side in 2:
			var tip:Vector3 = boat.oars[side].global_transform*Vector3((side*2-1)*1.72,0,0)
			low = minf(low,tip.y)
		check(low<=SEA+1.001 and low>SEA+.93,'Contact at blade entry, got '+str(low))
		var sources := get_nodes_in_group('field_sound')
		for source in sources:
			if source is AudioStreamPlayer3D and source.stream==audio.notes.get('trail.oar'):
				heard = source.global_position.distance_to(boat.position)<3.5 and source.bus=='Effects'
		break
	remove_meta('audio_probe')
	check(heard and blade.basis!=initial,'No positional catch at the passing tender')
	print('FLEET_OARS cue=',heard)
	await create_timer(.83).timeout
