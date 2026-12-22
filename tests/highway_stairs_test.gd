extends "res://tests/kiln_world.gd"
## True production capsule, meshed terrain and signed region seam. No auto-jump.
const B = Blocks.Id
var live
var stairs
var failed := false

func check(ok:bool, label:String):
	if not ok:
		failed = true
		print("FAIL ",label)

func setup(start:Vector3):
	w.streaming = true
	w._cfg_seed = 1337
	w._save_base = "user://stairs_"+str(Time.get_ticks_usec())
	root.add_child(w)
	WorldRoot.worlds_ref = w.regions
	var inv := PlayerInventory.new()
	inv.save_path_override = w._seed_save_dir().path_join("player_save.json")
	w.add_child(inv)
	w._inventory = inv
	w._inv_loaded = true
	inv.ensure_ready()
	inv.set_creative(false)
	w.player = preload("res://scenes/player.tscn").instantiate()
	w.player.external_drive = true
	w.player.touch_auto_jump = false
	w.player.position = start+Vector3.UP*.86
	w.add_child(w.player)
	live = preload("res://scripts/living_world.gd").new()
	w._living = live
	w.add_child(live)
	live.set_physics_process(false)
	live.set_process(false)
	stairs = live.highway_stairs

func seam():
	for cell:Vector2i in [Vector2i.LEFT,Vector2i.ZERO]:
		var rd := preload("res://tests/mesher_test.gd")._blank_rd()
		rd.rx = cell.x
		var road := PackedVector3Array()
		for i in 6:
			var x := i-6 if cell.x<0 else 5-i
			var y := 95+clampi(x+2,0,4)
			road.append(Vector3(x+.5,y,8.5))
			for z in range(7,10):
				WorldGen.set_block(rd,x&255,y-2,z,B.STONE)
				WorldGen.set_block(rd,x&255,y-1,z,B.GRAVEL)
		rd.king_roads = [road]
		w._register_region(cell,rd,"given")
	stairs.tick(live,w.player.position)
	check(stairs.active.is_empty(),"stairs mounted ahead of terrain")
	for cell:Vector2i in w.regions: w._mount_col(cell,cell.x&15,0)

func walk(target:Vector3) -> bool:
	for frame in 230:
		await physics_frame
		var p:Vector3 = w.player.position-Vector3.UP*.85
		stairs.tick(live,p)
		var delta := Vector2(target.x-p.x,p.z-target.z)
		if delta.length()<.13 and absf(p.y-target.y)<.1: return true
		w.player.move_and_turn(1.0/60,delta.normalized() if delta.length()>.1 else Vector2.ZERO,0,0)
	print("stuck at ",w.player.position," toward ",target)
	return false

# A stepped inside corner: the first low tile meets the high ground at a
# single vertex. The next low tiles have two high faces, not two stairs.
func bend():
	var rd:Dictionary = w.regions[Vector2i.ZERO]
	var path := PackedVector3Array()
	for i in 9:
		var x := 18+mini(i,5)
		var z := 18+i
		var y := 95+clampi(i-2,0,3)
		path.append(Vector3(x+.5,y,z+.5))
		for a in range(x-1,x+2):
			for b in range(z-1,z+2):
				var h := 95+clampi(mini(a,b)-20,0,3)
				WorldGen.set_block(rd,a,h-2,b,B.STONE)
				WorldGen.set_block(rd,a,h-1,b,B.PLANKS if h==95 else B.GRAVEL)
	rd.king_roads.append(path)
	w._mount_col(Vector2i.ZERO,1,1)
	w.player.position = path[0]+Vector3.UP*.86
	w.player.velocity = Vector3.ZERO
	stairs.tick(live,path[0])
	await physics_frame
	check(is_equal_approx(floor_y(20.75,20.75),95.5),"missing corner tread")
	check(is_equal_approx(floor_y(20.25,20.25),95.0),"blocked low corner")
	for target:Vector3 in [path[5],path[-1],path[5],path[0]]:
		check(await walk(target),"bend: %s"%target)

func floor_y(x:float,z:float) -> float:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(x,110,z),Vector3(x,89,z))
	ray.exclude = [w.player.get_rid()]
	var hit := w.get_world_3d().direct_space_state.intersect_ray(ray)
	return -1.0 if hit.is_empty() else hit.position.y

func edits():
	var p := Vector3(-1.5,95,8.5)
	stairs.tick(live,p)
	await physics_frame
	check(is_equal_approx(floor_y(-.25,8.5),96.5),"no seam tread before mining")
	check(is_equal_approx(floor_y(-3.25,8.5),95.0),"step on flat")
	w.edit_block(-1,95,8,B.AIR)
	stairs.tick(live,p)
	await physics_frame
	check(floor_y(-.25,8.5)<96,"floating tread over mined support")
	check(is_equal_approx(floor_y(-1.25,8.5),95.0),"step into mined landing")
	check(is_equal_approx(floor_y(-.25,7.5),96.5),"unrelated lane lost")
	w.edit_block(-1,95,8,B.GRAVEL)
	stairs.tick(live,p)
	await physics_frame
	check(is_equal_approx(floor_y(-.25,8.5),96.5),"repaired road stayed broken")
	w.edit_block(-4,95,8,B.PLANKS)
	stairs.tick(live,p)
	await physics_frame
	check(is_equal_approx(floor_y(-4.25,8.5),95),"built stairs to player planks on flat road")
	var rd:Dictionary = w.regions[Vector2i.ZERO]
	w.regions[Vector2i.ZERO] = null
	stairs.tick(live,p)
	await physics_frame
	check(is_equal_approx(floor_y(-.25,8.5),96.0),"stale seam after unload")
	w.regions[Vector2i.ZERO] = rd
	stairs.tick(live,p)
	await physics_frame
	check(is_equal_approx(floor_y(-.25,8.5),96.5),"missing seam on re-entry")
	stairs.tick(live,p+Vector3.RIGHT*1000)
	await physics_frame
	check(stairs.active.is_empty(),"unbounded stream")

func recess():
	# Widening a descending centreline sometimes leaves a one-cell notch
	# between the wheel tracks. Finish its top flush with both neighbours.
	var rd:Dictionary = w.regions[Vector2i.ZERO]
	var path := PackedVector3Array()
	for x in range(36,44):
		path.append(Vector3(x+.5,96 if x>=40 else 95,8.5))
		for z in range(7,10):
			var y := 96 if x>=40 or (x==39 and z!=8) else 95
			WorldGen.set_block(rd,x,y-2,z,B.STONE)
			WorldGen.set_block(rd,x,y-1,z,B.GRAVEL)
	rd.king_roads.append(path)
	w._mount_col(Vector2i.ZERO,2,0)
	stairs.tick(live,path[0])
	await physics_frame
	for z in [7.5,8.5,9.5]:
		check(is_equal_approx(floor_y(38.75,z),95.5),"broken nosing")
		check(is_equal_approx(floor_y(39.5,z),96),"recess across upper landing")
		check(is_equal_approx(floor_y(38.96,z),96),"broken upper course")
	w.player.position = path[0]+Vector3.UP*.86
	w.player.velocity = Vector3.ZERO
	check(await walk(path[-1]),"recess ascent")
	check(await walk(path[0]),"recess descent")

func torch_edits():
	var p := Vector3(-2.5,95,8.5)
	var cell := Vector3i(-1,96,8)
	stairs.tick(live,p)
	check(stairs.active.has(cell),"torch fixture missing tread")
	w._place_torch(cell)
	stairs.tick(live,p)
	await physics_frame
	check(is_equal_approx(floor_y(-.25,8.5),96),"stationary torch placement left tread")
	check(is_equal_approx(floor_y(-.25,7.5),96.5),"torch cleared unrelated lane")
	# The saved cell outlives the streamed torch node.
	w._remove_torch_entity(cell)
	stairs.tick(live,p+Vector3.RIGHT*1000)
	stairs.tick(live,p)
	check(not stairs.active.has(cell),"rebuilt tread over persisted torch")
	w._break_torch_cell(cell)
	stairs.tick(live,p)
	await physics_frame
	check(is_equal_approx(floor_y(-.25,8.5),96.5),"torch removal did not restore tread")

func bench_edits(p:Vector3):
	# A saved bench can span lanes before its mesh streams in. Rotate its
	# long axis along Z so the middle lane is occupied without an anchor.
	var cell := Vector3i(-1,96,7)
	var bench:Array = live.decor.plan(519,cell,Vector3.RIGHT)
	var bounds:AABB = live.decor.box_for(bench)
	check(bounds.intersects(AABB(Vector3(-1,96,8),Vector3.ONE)),"bench fixture misses lane")
	live.decor.records[str(cell)] = bench
	stairs.tick(live,p)
	await physics_frame
	check(is_equal_approx(floor_y(-.25,7.5),96),"tread in bench anchor")
	check(is_equal_approx(floor_y(-.25,8.5),96),"tread in adjacent bench footprint")
	check(floor_y(-.25,9.5)>96,"bench cleared unrelated lane")
	stairs.tick(live,p+Vector3.RIGHT*1000)
	stairs.tick(live,p)
	await physics_frame
	check(is_equal_approx(floor_y(-.25,8.5),96),"lost bench footprint on re-entry")
	live.decor.records.erase(str(cell))
	stairs.tick(live,p)
	await physics_frame
	check(floor_y(-.25,8.5)>96,"bench removal did not restore tread")

func town():
	var p := Vector3(-2.5,95,8.5)
	stairs.tick(live,p)
	await bench_edits(p)
	var village := preload("res://scripts/village_homes.gd").new()
	village.position = Vector3(40.5,99,8.5)
	live.add_child(village)
	live.homes["town"] = village
	preload("res://scripts/town_grade.gd").dress(village,w)
	check(village.get_child_count()==12,"town-grade fixture")
	stairs.tick(live,p)
	await physics_frame
	check(not stairs.active.has(Vector3i(-1,96,8)),"highway duplicated town flight")
	await bench_edits(p)
	var upper := Vector3i(0,97,8)
	w._place_torch(upper)
	stairs.tick(live,p)
	await physics_frame
	check(is_equal_approx(floor_y(-.25,8.5),96),"town steps into torch on upper landing")
	w._break_torch_cell(upper)
	stairs.tick(live,p)
	await physics_frame
	check(floor_y(-.25,8.5)>96,"town steps stayed hidden after removing torch")
	w.edit_block(-1,95,8,B.AIR)
	stairs.tick(live,p)
	await physics_frame
	check(floor_y(-.25,8.5)<96,"town grade floats over edited highway")
	w.edit_block(-1,95,8,B.GRAVEL)
	live.homes.erase("town")
	village.queue_free()
	stairs.tick(live,p)
	await physics_frame
	check(is_equal_approx(floor_y(-.25,8.5),96.5),"highway failed to take over departed town")

func local_grade():
	var rd:Dictionary = w.regions[Vector2i.ZERO]
	var path := PackedVector3Array()
	for i in 8:
		var h := 96 if i<4 else 95
		path.append(Vector3(50.5+i,h,8.5))
		for z in range(7,10):
			WorldGen.set_block(rd,50+i,h-2,z,B.COBBLESTONE)
			WorldGen.set_block(rd,50+i,h-1,z,B.GRAVEL)
	rd.king_roads.append(path)
	w._mount_col(Vector2i.ZERO,3,0)
	var hamlet := preload("res://scripts/village_homes.gd").new()
	hamlet.position = path[0]-Vector3.RIGHT*11
	live.add_child(hamlet)
	live.hamlets["hamlet"] = hamlet
	preload("res://scripts/local_grade.gd").dress(hamlet,w,{"expansion":true,"hamlet":true})
	stairs.tick(live,path[0])
	await physics_frame
	check(hamlet.get_child_count()==3,"hamlet fixture")
	for z in range(7,10):
		check(not stairs.active.has(Vector3i(54,95,z)),"highway duplicated hamlet flight")
	live.hamlets.clear()
	hamlet.queue_free()
	stairs.tick(live,path[0])
	await physics_frame
	check(is_equal_approx(floor_y(54.25,8.5),95.5),"hamlet handoff")

func run():
	var start := Vector3(-4.5,95,8.5)
	setup(start)
	seam()
	for lane in [-1,0,1]:
		start.z = 8.5+lane
		w.player.position = start+Vector3.UP*.86
		w.player.velocity = Vector3.ZERO
		check(await walk(Vector3(4.5,99,start.z)),"seam ascent lane %d"%lane)
		check(await walk(start),"seam descent lane %d"%lane)
	await bend()
	await edits()
	await torch_edits()
	await town()
	await local_grade()
	await recess()
	WorldRoot.worlds_ref = {}
	w.free()
	await process_frame
	if not failed: print("HIGHWAY_STAIRS_OK")
	quit(int(failed))
