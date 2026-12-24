extends SceneTree
## Real WorldRoot data, isolated in a lightweight owner for repeatable physics timing.
const Reef = preload("res://scripts/sea_reef.gd")
const BAY := Vector3(232.5,84.2,232.5)
const DT := 1.0/60
const B = Blocks.Id
class Owner extends Node3D:
	var world := WorldRoot.new()

var live := Owner.new()
var failed := false

func check(ok:bool,reason:String):
	if not ok and not failed:
		failed = true
		push_error(reason)

func _initialize():
	_run.call_deferred()

func _run():
	var world := live.world
	root.add_child(live)
	world._cfg_seed = 1337
	world.rd = WorldGen.generate_region(1337,0,0)
	world.regions[Vector2i.ZERO] = world.rd
	for x in 16:
		for z in 16: world._cols[Vector2i(x,z)] = {node=live}
	var reef := Reef.new()
	reef.tick(live,Vector3(128,94,128),DT)
	check(reef.schools.is_empty() and reef.garden.is_empty(),"Wildlife on land")
	var cold := Time.get_ticks_usec()
	reef.tick(live,BAY,DT)
	print("REEF_FIRST_TICK_US ",Time.get_ticks_usec()-cold)
	check(reef.schools.size()>=3,"Lifeless sea")
	if not failed:
		_motion(reef)
		_species(reef)
		_beds(reef)
		_evasion(reef)
		_edits(reef)
		_trench(reef)
	world.free()
	live.free()
	if not failed: print("SEA_REEF_OK")
	quit(1 if failed else 0)

func _motion(reef:Reef):
	var world := live.world
	var first:Dictionary = reef.schools.duplicate(true)
	var elapsed := PackedInt64Array()
	var aligned := 0
	var pairs := 0
	var count := 0
	for frame in 600:
		var start := Time.get_ticks_usec()
		reef.tick(live,BAY,DT)
		elapsed.append(Time.get_ticks_usec()-start)
		count = 0
		for school in reef.schools.values():
			var fish:Array = school.fish
			for f in fish:
				count+=1
				var cell := Vector3i(f.q.floor())
				check(world.get_block_world(cell.x,cell.y,cell.z)==B.WATER,"Not in water")
				if frame>180 and f.q.distance_to(BAY)>4:
					pairs+=1
					if cos(f.yaw-fish.front().yaw)>.5: aligned+=1
		check(count>=10 and count<=Reef.MAX_FISH,"Population outside budget")
	elapsed.sort()
	print("REEF_TICK_US p50=",elapsed[300]," p95=",elapsed[570]," peak=",elapsed[-1]," fish=",count," alignment=",aligned,"/",pairs)
	check(pairs>0 and aligned>.8*pairs,"Fish circle individually instead of schooling")
	check(reef.schools!=first,"No swimming motion")
	reef.tick(live,Vector3(128,94,128),DT)
	check(not reef.container.visible,"Reef followed player onto land")
	reef.tick(live,BAY,DT)
	check(reef.schools==first,"Changed shoal after return")

func _species(reef:Reef):
	var species := {}
	var smallest := INF
	var largest := 0.0
	for p in [BAY,Vector3(242,85,219),Vector3(232,85,244),Vector3(226,85,236)]:
		reef.tick(live,p,DT)
		for school in reef.schools.values():
			var mesh:Mesh = reef.art.batches[school.kind].mesh
			var bounds := mesh.get_aabb().size
			species[school.kind] = bounds
			for f in school.fish:
				smallest = minf(smallest,bounds.z*f.size)
				largest = maxf(largest,bounds.z*f.size)
	print("REEF_SPECIES ",species," length=",smallest,"..",largest)
	check(species.size()>=4 and largest>2.5*smallest,"Too little variety across the natural bay")

func _bed_check(at:Vector3,h:float):
	var world := live.world
	var ground := Vector3i(at.floor())
	var soil := world.get_block_world(ground.x,ground.y-1,ground.z)
	check(soil in [B.SAND,B.GRAVEL] and is_equal_approx(at.y,ground.y),"Floating root")
	check(at.y+h<Reef.SEA+.9,"Protruding through surface")
	for y in ceili(h): check(world.get_block_world(ground.x,ground.y+y,ground.z)==B.WATER,"Plant outside water")

func _beds(reef:Reef):
	for i in 60: reef.tick(live,BAY,DT)
	var plants := {}
	var heights := {}
	var roots := 0
	for plot in reef.garden.values():
		_bed_check(plot.pose.origin,plot.height)
		heights[plot.pose.origin.y] = true
	for node in reef.container.get_children():
		if node.name in Reef.SPECIES: continue
		var batch:MultiMesh = node.multimesh
		if not batch.visible_instance_count: continue
		plants[node.name] = batch.visible_instance_count
		roots += batch.visible_instance_count
		# Dummy reports identity on MultiMesh readback, so check live GPU
		# transforms in addition to CPU roots on the windowed route.
		if DisplayServer.get_name()!="headless":
			for i in batch.visible_instance_count:
				var pose := batch.get_instance_transform(i)
				_bed_check(pose.origin,batch.mesh.get_aabb().size.y*pose.basis.y.length())
	print("REEF_GARDEN ",plants," roots=",roots," beds=",heights)
	check(plants.size()>=3 and heights.size()>=3 and roots>=40 and roots<=128,"Not a varied garden on the seabed")
	check(reef.container.get_child_count()<=8,"Unbounded render nodes")
	check(reef.art.material==reef.flora.material,"Recompiled the same shader for both schools and vegetation")
	var triangles := 0
	for node in reef.container.get_children():
		var mm:MultiMesh = node.multimesh
		triangles += roundi(mm.mesh.surface_get_array_index_len(0)/3.0)*mm.visible_instance_count
	print("REEF_BATCHES n=",reef.container.get_child_count()," triangles=",triangles)
	var first := reef.garden.duplicate(true)
	reef.tick(live,Vector3(128,94,128),DT)
	for i in 60: reef.tick(live,BAY,DT)
	check(reef.garden==first,"Different plant layout after returning to the same coordinates")

func _evasion(reef:Reef):
	var world := live.world
	var school:Dictionary = reef.schools.values()[0].duplicate(true)
	var f:Dictionary = school.fish.front()
	var start := Vector3(232.5,85.5,232.5)
	var eye := start+Vector3.FORWARD*1.65
	f.q = start
	f.yaw = 0.0
	school.home = start
	school.fish = [f]
	var baseline:Dictionary = school.duplicate(true)
	var normal:Dictionary = baseline.fish.front()
	for i in 35:
		reef.art.begin()
		reef._swim(world,baseline,eye+Vector3.DOWN*8,DT)
		reef._swim(world,school,eye,DT)
		reef.art.finish()
	print("REEF_FLEE d=",f.q.distance_to(eye)," vs ",normal.q.distance_to(eye)," beats=",f.beat-normal.beat)
	check(f.beat>normal.beat+2 and f.q.distance_to(eye)>2,"Did not flee head-on approach")

func _edits(reef:Reef):
	var world := live.world
	var plant:Dictionary = reef.garden.values()[0]
	var cell := Vector3i(plant.pose.origin.floor())
	var key := Vector2i(cell.x,cell.z)
	WorldGen.set_block(world.rd,cell.x,cell.y-1,cell.z,B.AIR)
	world._edit_counter+=1
	reef.tick(live,BAY,DT)
	check(not reef.garden.has(key),"Plant survived removal of its substrate")
	var wall := Vector3(231.25,85.5,232.5)
	check(reef._clear(world,wall,wall+Vector3.RIGHT*2.5,1),"No clear water before wall test")
	for z in range(221,245):
		for y in range(83,89): WorldGen.set_block(world.rd,232,y,z,B.PLANKS)
	world._edit_counter+=1
	reef.tick(live,BAY,DT)
	check(not reef._clear(world,wall,wall+Vector3.RIGHT*2.5,1),"Swept through planks")
	var prev := {}
	var still := {}
	var longest := 0
	for i in 180:
		reef.tick(live,BAY,DT)
		for school in reef.schools.values():
			for f in school.fish:
				var q:Vector3 = f.q
				check(q.x+f.size*.5<232 or q.x-f.size*.5>233,"Tail clipped wall")
				var id:Vector3 = school.home+f.slot
				still[id] = still.get(id,0)+1 if prev.get(id)==q else 0
				longest = maxi(longest,still[id])
				check(prev.get(id,q).distance_to(q)<.1,"Teleported through wall")
				prev[id] = q
	print("REEF_WALL longest_stationary=",longest)
	check(longest<=45,"Fish stranded against an obstacle instead of turning")
	for cell_xz in reef.garden: check(cell_xz.x!=232,"Root in wall")
	var path := "user://reef_%d.gdr" % Time.get_ticks_usec()
	check(RegionIO.save_region(path,world.rd)==OK,"Could not save edited bay")
	var loaded := RegionIO.load_region(path)
	check(not loaded.is_empty(),"Failed reload")
	world.regions[Vector2i.ZERO] = {"heightmap":PackedByteArray()}
	reef.tick(live,BAY,DT)
	check(reef.garden.is_empty() and reef.schools.is_empty(),"Stale population in placeholder region")
	world.regions[Vector2i.ZERO] = loaded
	for i in 40: reef.tick(live,BAY,DT)
	check(not reef._clear(world,wall,wall+Vector3.RIGHT*2.5,1),"Ignored wall on reload")
	check(not reef.garden.has(key) and not reef.garden.is_empty(),"Removed substrate returned on reload")
	var hot:Vector2i = reef.garden.keys().front()
	check(reef._bed(world,hot.x,hot.y)>0,"Expected warm bed cache")
	for chunk in world._cols: world._cols[chunk] = {}
	check(reef._bed(world,hot.x,hot.y)==-1,"Cached reef visible in placeholder column")
	reef.tick(live,BAY,DT)
	check(reef.garden.is_empty() and reef.schools.is_empty(),"Stale population in placeholder columns")
	for chunk in world._cols: world._cols[chunk] = {node=live}
	for i in 40: reef.tick(live,BAY,DT)
	check(not reef.garden.is_empty() and not reef.schools.is_empty(),"Reef failed to return after remount")
	world._cols.clear()
	reef.tick(live,BAY,DT)
	check(reef.garden.is_empty() and reef.schools.is_empty(),"Stale population in unmounted columns")
	print("REEF_EDITS removed=",key," wall_tracking=",prev.size()," reload=",not loaded.is_empty())

func _trench(reef:Reef):
	var world := live.world
	world._cfg_seed = 51801
	world.rd = WorldGen.generate_region(world._cfg_seed,0,0)
	world.regions[Vector2i.ZERO] = world.rd
	for x in range(12,16):
		for z in 2: world._cols[Vector2i(x,z)] = {node=live}
	for x in [224.5,228.5,232.5]:
		_descent(reef,Vector3(x,88,12.5))

func _descent(reef:Reef,eye:Vector3):
	var world := live.world
	var prev := {}
	var nearest := 100.0
	var deepest := 100.0
	var elapsed := PackedInt64Array()
	for i in 580:
		eye.y = 88-i*.024
		var start := Time.get_ticks_usec()
		reef.tick(live,eye-Vector3.UP*1.59,DT)
		elapsed.append(Time.get_ticks_usec()-start)
		for q:Vector3 in prev:
			if not reef.schools.has(q):
				for f in prev[q].fish: nearest = minf(nearest,f.q.distance_to(eye))
		prev = reef.schools
		for plot in reef.garden.values(): deepest = minf(deepest,plot.pose.origin.y)
		check(not prev.is_empty(),"Empty layer diving toward deep bed")
	elapsed.sort()
	print("REEF_TRENCH seed=",world._cfg_seed," at=",eye," deep=",deepest," nearest_lost=",nearest," p95_us=",elapsed[551])
	check(deepest<=74 and nearest>4,"School popped across the diver when switching depth")
