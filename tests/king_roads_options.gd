extends SceneTree

const Sites = preload("res://scripts/realm_sites.gd")
const SEED := 885
const SIZE := WorldGen.REGION_SIZE
# Opposite corners are the starter town and a hamlet. The other two are
# wilderness: leaving west or south must take you to the same destination.
const LOOP := [Vector2i.ZERO, Vector2i.LEFT, Vector2i(-1, 1), Vector2i.DOWN]

func _initialize() -> void:
	var error := _check_loop()
	if error.is_empty():
		print("KING_ROADS_OPTIONS_OK seed=", SEED, " routes=west-south,south-west")
	else:
		print("FAIL ", error)
	quit(int(not error.is_empty()))

func _check_loop() -> String:
	var gen := WorldGen.new()
	gen._setup(SEED)
	var ends := {}
	for cell:Vector2i in LOOP:
		var rd := WorldGen.generate_region(SEED, cell.x, cell.y)
		var site := Sites.plan(gen, cell.x, cell.y)
		if cell == LOOP[0] and not site.get("prototype", false): return "missing home town"
		if cell == LOOP[2] and not site.get("hamlet", false): return "missing hamlet"
		if cell in [LOOP[1], LOOP[3]] and not site.is_empty(): return "expected wilderness at %s" % cell
		var roads:Array = rd.king_roads
		if roads.size() != 2: return "expected two through arms at %s" % cell
		ends[cell] = {}
		for arm:PackedVector3Array in roads:
			if arm.size() < 2: return "empty road at %s" % cell
			var edge := _local(arm[-1], cell)
			var outward := edge - edge.clamp(Vector2i.ONE, Vector2i(SIZE-2, SIZE-2))
			var error := _check_arm(rd, cell, site, arm, outward)
			if not error.is_empty(): return error
			ends[cell][outward] = arm[-1]
		if site.is_empty() and (roads[0][0] != roads[1][0] or roads[0][1] == roads[1][1]):
			return "split junction or dead tail at %s" % cell
	# Four distinct reciprocal seams close the ring; counting forks alone
	# would accept two disconnected roads or a spur ending on a border.
	for i in LOOP.size():
		var a:Vector2i = LOOP[i-1]
		var b:Vector2i = LOOP[i]
		var d := b - a
		if not ends[a].has(d) or not ends[b].has(-d): return "missing seam %s -> %s" % [a, b]
		if ends[a][d] + Vector3(d.x, 0, d.y) != ends[b][-d]: return "uneven seam %s -> %s" % [a, b]
	return ""

func _local(point:Vector3, cell:Vector2i) -> Vector2i:
	return Vector2i(floori(point.x), floori(point.z)) - cell * SIZE

func _check_arm(rd:Dictionary, cell:Vector2i, site:Dictionary, arm:PackedVector3Array, outward:Vector2i) -> String:
	for i in arm.size():
		if i:
			var step := (arm[i] - arm[i-1]).abs()
			if maxf(step.x, step.z) != 1 or step.y > 1: return "broken grade at %s" % arm[i]
		var p := _local(arm[i], cell)
		if not _paved(rd, p, int(arm[i].y)-1): return "broken road at %s" % arm[i]
		for x in range(-1, 2):
			for z in range(-1, 2):
				var q := p + Vector2i(x, z)
				if not Rect2i(0, 0, SIZE, SIZE).has_point(q): continue
				if rd.biomes[q.x + q.y * SIZE] == WorldGen.Biome.SEA:
					return "sea under road or shoulder at %s" % (cell * SIZE + q)
	# Follow the actual gate back to the square, not just the site label.
	if not site.is_empty():
		var gate := _local(arm[0], cell)
		var center := Vector2i(site.center.x, site.center.z)
		if (gate - center).sign() != outward or arm[0].y != site.center.y + 1:
			return "bad gate at %s" % arm[0]
		for j in range(int(gate.distance_to(center)) + 1):
			if not _paved(rd, center + outward * j, site.center.y): return "detached gate at %s" % arm[0]
	return ""

func _paved(rd:Dictionary, p:Vector2i, y:int) -> bool:
	return WorldGen.block_at(rd, p.x, y, p.y) == Blocks.Id.GRAVEL \
		and WorldGen.block_at(rd, p.x, y+1, p.y) == Blocks.Id.AIR \
		and WorldGen.block_at(rd, p.x, y+2, p.y) == Blocks.Id.AIR
