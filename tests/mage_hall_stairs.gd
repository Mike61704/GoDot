extends SceneTree
# Drive the shipped capsule, including the controller's normal step assist. No
# jumping, flying, position corrections or fixture floor between checkpoints.
const Test = preload('res://tests/mage_hall_test.gd')
const Player = preload('res://scenes/player.tscn')
const ROUTE := [
	Vector3(0,0,-3.5), Vector3.ZERO, Vector3(-.79,0,0),
	Vector3(-.79,0,1.3), Vector3(-1.68,0,1.3),
	Vector3(-1.68,3.4,-3.6), Vector3(.1,3.4,-3.6), Vector3(.1,3.4,.9),
	Vector3(.1,3.4,-3.6), Vector3(-3.18,3.4,-3.6),
	Vector3(-3.18,6.8,1.68), Vector3(-.6,6.8,1.68), Vector3(-.6,6.8,-1.6),
]
var failed := false

func _initialize(): run.call_deferred()

func walk(player,origin:Vector3,goal:Vector3) -> bool:
	for step in 135:
		await physics_frame
		var offset:Vector3 = goal+origin-player.position
		var delta := Vector2(offset.x,-offset.z)
		if delta.length()<.06 and absf(offset.y)<.06 and player.is_on_floor(): return true
		player.move_and_turn(1.0/60.0,(delta*12).limit_length(1),0,0)
	push_error('Stalled at %s walking to %s' % [player.position-origin,goal])
	return false

func visit(seed_id:int):
	var world := Test.Fixture.new()
	world._cfg_seed = seed_id
	root.add_child(world)
	world.player.free()
	var player = Player.instantiate()
	world.player = player
	player.external_drive = true
	world.setup()
	var live = Test.Live.new()
	world.add_child(live)
	live.set_physics_process(false)
	var base := Vector3(live.Sites.plan(live.gen,0,0).center)+Vector3(.5,1,.5)
	var p := base+Test.LOT
	var origin := p+Vector3.UP*.85
	player.position = origin+ROUTE[0]
	live.populate(p)
	live.castle_stable.tick(live,p)
	live.mage_hall.tick(live,p)
	for x in [9,10]:
		for z in [8,9]:
			var body := StaticBody3D.new()
			var shape := CollisionShape3D.new()
			shape.shape = WorldRoot.build_column_geometry(world.regions[Vector2i.ZERO],x,z).shape
			body.add_child(shape)
			world.add_child(body)
	await physics_frame
	print('Seed ',seed_id,' guild ',p)
	var route := ROUTE.duplicate()
	var back := ROUTE.slice(0,-1)
	back.reverse()
	route.append_array(back)
	for goal in route:
		if not await walk(player,origin,goal):
			failed = true
			break
		live.clock += 1
		live.mage_hall.tick(live,player.position-Vector3.UP*.85)
		if goal.y>0 and live.mage_hall.near_master(live):
			push_error('Shop accessible through floor')
			failed = true
		if goal in [ROUTE[4],ROUTE[7],ROUTE[12],ROUTE[0]]: print('Walked to ',player.position-origin)
	# Look for physical fittings in the accessible space, not just mesh counts.
	var space := world.get_world_3d().direct_space_state
	for probe in [
		['stacks',Vector3(.1,4.65,.9),Vector3(.1,4.65,2.29)],
		['study desk',Vector3(.1,4.1,-.8),Vector3(2,4.1,-.8)],
		['gallery rail',Vector3(.1,4,-1),Vector3(-1.7,4,-1)],
		['target',Vector3(.2,7.7,-1.6),Vector3(.2,7.7,-4.35)],
		['tower roof',Vector3(.2,8,-1.6),Vector3(.2,12,-1.6)],
		['balustrade',Vector3(1,7.35,1.5),Vector3(1,7.35,3.1)],
	]:
		var ray := PhysicsRayQueryParameters3D.create(p+probe[1],p+probe[2])
		if space.intersect_ray(ray).is_empty():
			push_error('Missing collision: '+probe[0])
			failed = true
	world.free()

func run():
	for seed_id in [1337,1234,513,2026]:
		await visit(seed_id)
		if failed: break
	if not failed: print('MAGE_HALL_STAIRS_OK')
	quit(int(failed))
