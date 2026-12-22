extends SceneTree
## An unordered crossing, not four hard-coded slots. Both sides of each blade
## must be readable, with the pointed end aligned to the corresponding road.
const B = Blocks.Id
const CROSS = Vector3(92.5,100,86.5)
var w = preload("res://tests/dismantle_test.gd").Bench.new()
var live = preload("res://scripts/living_world.gd").new()
var failed := false

func _initialize(): run.call_deferred()

func check(ok:bool, message:String):
	if not ok:
		failed = true
		print("FAIL: ",message)

func run():
	w.streaming = true
	w._save_base = "user://sign_test_"+str(Time.get_ticks_usec())
	root.add_child(w)
	w._inventory = PlayerInventory.new()
	w.add_child(w._inventory)
	w.add_child(live)
	live.set_physics_process(false)
	var rd := preload("res://tests/mesher_test.gd")._blank_rd()
	var roads := []
	for x in range(65,121):
		for z in range(60,113):
			WorldGen.set_block(rd,x,99,z,B.GRAVEL if absi(x-92)<2 or absi(z-86)<2 else B.GRASS)
			rd.heightmap[x+256*z] = 99
	for dir:Vector3 in [Vector3.LEFT,Vector3.BACK,Vector3.RIGHT,Vector3.FORWARD]:
		var road := PackedVector3Array()
		for i in 20: road.append(CROSS+dir*i)
		roads.append(road)
	rd.king_roads = roads
	w.regions[Vector2i.ZERO] = rd
	WorldRoot.worlds_ref = w.regions
	var signs = live.highway_signs
	signs.tick(live,CROSS)
	var posts := live.find_children("HighwaySign*","Node3D",false,false)
	check(posts.size()==1,"one sign on the shared crossing")
	if posts.size()==1:
		var post:Node3D = posts[0]
		var delta := (post.position-CROSS).abs()
		check(minf(delta.x,delta.z)>=3 and minf(delta.x,delta.z)<=4,"dry verge, not carriageway")
		var axes := {"North":Vector3.FORWARD,"East":Vector3.RIGHT,"West":Vector3.LEFT,"South":Vector3.BACK}
		var labels := post.find_children("*","Label3D",true,false)
		check(labels.size()==8,"four two-sided directions")
		for label in labels:
			check(axes.has(label.text) and label.get_parent().global_basis.x.dot(axes[label.text])>.999,"arrow does not point "+label.text)
			check(not label.no_depth_test and label.billboard==BaseMaterial3D.BILLBOARD_DISABLED,"paint must stay attached and occluded")
		var foot := post.position
		var cell := Vector3i(foot.floor())
		var key := str(cell)
		live.decor.records[key] = [507,foot.x,foot.y,foot.z,0.0]
		live.decor.mount(key)
		live.clock += 1
		signs.tick(live,CROSS)
		check(post.is_queued_for_deletion() and live.decor.pieces.has(key),"chest placement must take precedence")
		await process_frame
		live.decor.pieces[key].free()
		live.decor.pieces.clear()
		live.decor.records.clear()
		w._torch_cells[cell] = true
		live.clock += 1
		signs.tick(live,CROSS)
		for node in live.find_children("HighwaySign*","Node3D",false,false):
			check(node.position!=foot,"sign on torch")
		w._torch_cells.clear()
		for x in range(86,99):
			for z in range(80,93): WorldGen.set_block(rd,x,100,z,B.WATER)
		for i in 2:
			live.clock += 1
			signs.tick(live,CROSS)
			await process_frame
		check(live.find_children("HighwaySign*","Node3D",false,false).is_empty(),"flooded verge")
		for x in range(86,99):
			for z in range(80,93): WorldGen.set_block(rd,x,100,z,B.AIR)
		# A shared trunk is not the fork. The post belongs at the actual split.
		var branch := []
		for d:Vector3 in [Vector3.RIGHT,Vector3.LEFT]:
			var arm := PackedVector3Array()
			for i in range(15,0,-1): arm.append(CROSS+Vector3.BACK*i)
			for i in 16: arm.append(CROSS+d*i)
			branch.append(arm)
		rd.king_roads = branch
		live.clock += 10
		signs.tick(live,CROSS)
		posts = live.find_children("HighwaySign*","Node3D",false,false)
		check(posts.size()==1 and posts[0].find_children("*","Label3D",true,false).size()==6,"three-way fork")
		if posts.size()==1:
			check(absf(posts[0].position.z-CROSS.z)<=4,"not at actual split")
		rd.erase("king_roads")
		signs.tick(live,CROSS)
		await process_frame
		check(live.find_children("HighwaySign*","Node3D",false,false).is_empty(),"stale sign on legacy region")
	w.free()
	WorldRoot.worlds_ref = {}
	if not failed: print("HIGHWAY_SIGNS_OK")
	quit(int(failed))