extends RefCounted
## Pure seed survey of ONE cell. Neighbors run exactly this survey too, without
## generating or loading a region. Never use post-settlement terrain for routing.
const Witch = preload("res://scripts/wood_witch.gd")
const Grade = preload("res://scripts/town_grade.gd")
const Local = preload("res://scripts/local_grade.gd")
const DIRS = [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]
const STEP := 8
const GRID := Rect2i(0,0,33,33)
const INSIDE := Rect2i(0,0,256,256)
const SEA := WorldGen.SEA_LEVEL
const DECK := SEA+4
const MAX_SPAN := 26

var gen:WorldGen
var origin:Vector2i
var samples := {}
var grid := AStarGrid2D.new()
var rivers:Array[Vector2i] = []
var protected:Array[Rect2i] = []
var town_bounds:Array[Rect2i] = []
var spans:Array[Rect2i] = []
var anchors:Array[Vector3i] = []

func _sample(p:Vector2i) -> Vector2i:
	if not samples.has(p): samples[p] = gen.landscape(origin.x+p.x,origin.y+p.y)
	return samples[p]

func survey(generator:WorldGen,cell:Vector2i,town:Dictionary,vault:Dictionary) -> Dictionary:
	gen = generator
	origin = cell*256
	if not vault.is_empty():
		var e:Vector3i = vault.entry
		protected.append(Rect2i(e.x-29,e.z-16,59,118))
	_reserve_clearings(cell,town)
	var gates := _entrances(town)
	var hub := _grid(town)
	var arms := {}
	if gates.is_empty() and hub==Vector2i.ZERO: return arms
	for d:Vector2i in DIRS:
		var edge := _crossing(d)
		if edge==Vector2i.ZERO: continue
		var way := d
		if not gates.is_empty() and gates[Vector2i.RIGHT]==gates[Vector2i.DOWN] and d==Vector2i.RIGHT:
			way = Vector2i.DOWN # ruin crypt
		var lead:Array[Vector2i] = []
		if gates.has(d):
			var length := Local.LIMIT if not Local.exits(town).is_empty() else Grade.LENGTH
			for i in range(length+1):
				var q:Vector2i = gates[d]+way*i
				if not INSIDE.grow(-2).has_point(q) or _reserved(q) or _sample(q).x<SEA: break
				lead.append(q)
			if lead.size()<3: continue
		else: lead.append(hub)
		var arm := _route(lead,edge,way,d)
		if arm.is_empty() or not _compatible(arm,town): continue
		arms[d] = arm
		if arm.has("span"): spans.append(arm.span)
	return arms

# Check fixed landings before admitting a branch. Any subset of these arms
# must grade together. Allow one column on each side for the wheel tracks;
# even diagonal shortcuts through another arm cannot move a seam or a gate.
func _compatible(arm:Dictionary,town:Dictionary) -> bool:
	var pins:Array[Vector3i] = anchors.duplicate()
	var path:Array[Vector2i] = arm.path
	if not town.is_empty(): pins.append(Vector3i(path[0].x,town.center.y,path[0].y))
	pins.append(Vector3i(path[-1].x,arm.grade,path[-1].y))
	if arm.has("span"):
		for i in range(arm.first-1,arm.last+2): pins.append(Vector3i(path[i].x,DECK,path[i].y))
	for i in range(anchors.size(),pins.size()):
		for j in i:
			var delta := (pins[i]-pins[j]).abs()
			if delta.y>0 and delta.y+2>maxi(delta.x,delta.z): return false
	anchors = pins
	return true

# Mirror WoodWitch's seeded candidates conservatively. Trees can disqualify a
# grass clearing but cannot create one. Reserve every plausible flat clearing,
# not just the first: the neighbor cannot query our pre-road canopy/heightmap.
func _reserve_clearings(cell:Vector2i,town:Dictionary) -> void:
	if not Witch.new().eligible(gen,cell): return
	var rng := RandomNumberGenerator.new()
	rng.seed = WorldGen._hash2(gen._seed+817,cell.x,cell.y)
	for i in 520:
		var q := Vector2i(rng.randi_range(12,243),rng.randi_range(12,243))
		if not town.is_empty() and q.distance_to(Vector2i(town.center.x,town.center.z))<96: continue
		if _sample(q).y not in [WorldGen.Biome.WOODS,WorldGen.Biome.TAIGA]: continue
		var h := _sample(q+Vector2i(0,4)).x
		if _sample(q).x not in [h,h-1]: continue
		if _sample(q+Vector2i(-1,3)).x!=h or _sample(q+Vector2i(1,5)).x!=h: continue
		if _trunk(q): continue
		protected.append(Rect2i(q-Vector2i(8,8),Vector2i(17,17)))

func _trunk(q:Vector2i) -> bool:
	for x in range(-3,4):
		for z in range(-3,6):
			var p := q+Vector2i(x,z)
			var hv := WorldGen._hash2(gen._seed,origin.x+p.x,origin.y+p.y)%1000
			if hv<27 and hv<WorldGen.TREES[_sample(p).y] and _sample(p).x>SEA+1: return true
	return false

func _reserved(p:Vector2i) -> bool:
	for rect in protected:
		if rect.grow(2).has_point(p): return true
	return false

# Canonical signed boundary; no wet seams or diagonal arrival at the join.
func _crossing(d:Vector2i) -> Vector2i:
	var across := d.abs()
	var along := Vector2i(across.y,across.x)
	var boundary := d.max(Vector2i.ZERO)*256
	var best := INF
	var edge := Vector2i.ZERO
	for t in range(64,193,STEP):
		var p := boundary+along*t
		var a := _sample(p).x
		var b := _sample(p-across).x
		if mini(a,b)<SEA or maxi(a,b)>130: continue
		var cost := absi(a-b)*3+absf((a+b)*.5-98)*.6+absi(t-128)*.09
		if cost>=best: continue
		var dry := true
		for s in [-1,0,1]:
			for n in [-8,-2,-1,0,1,8]:
				if _sample(p+along*int(s)+across*int(n)).x<SEA: dry = false
		if dry:
			best = cost
			edge = p-d.max(Vector2i.ZERO)
	return edge

func _entrances(town:Dictionary) -> Dictionary:
	if town.is_empty(): return {}
	var c := Vector2i(town.center.x,town.center.z)
	var exits := {}
	if town.get("prototype",false):
		for pair in Grade.EXITS:
			if not exits.has(pair[1]): exits[pair[1]] = c+pair[0]
		# The first west exit is on Guild Street, the main one by the square.
		exits[Vector2i.LEFT] = c+Vector2i(-36,0)
	elif town.get("city",false):
		for d:Vector2i in DIRS: exits[d] = c+d*50
	elif town.town or town.get("hamlet",false):
		for p:Vector2i in Local.exits(town):
			var d := Local.direction(p)
			if not exits.has(d): exits[d] = c+p
	else:
		# The ruin's east road descends into a crypt. Branch south instead.
		for d:Vector2i in DIRS:
			var way := Vector2i.DOWN if d==Vector2i.RIGHT else d
			# Keep a full landing between the road and the conserved west arch.
			exits[d] = c+way*(19 if way.x else 13)
	return exits

# Half-steps on the rim leave four columns for each seam landing. A narrow
# shore path beside a vault still has to pass every exact footprint test.
func _point(key:Vector2i) -> Vector2i:
	return (key*STEP).clamp(Vector2i(4,4),Vector2i(251,251))

func _grid(town:Dictionary) -> Vector2i:
	grid.region = GRID
	grid.update()
	if not town.is_empty():
		var c := Vector2i(town.center.x,town.center.z)
		if town.get("city",false): town_bounds.append(Rect2i(c-Vector2i(60,60),Vector2i(121,121)))
		elif town.get("hamlet",false): town_bounds.append(Rect2i(c-Vector2i(12,11),Vector2i(25,23)))
		else:
			town_bounds.append(Rect2i(c+Vector2i(18,-7),Vector2i(40,15))) # crypt
			if town.get("prototype",false): town_bounds.append(Rect2i(c-Vector2i(37,60),Vector2i(74,99)))
			elif town.town: town_bounds.append(Rect2i(c-Vector2i(29,52),Vector2i(59,71)))
			else: town_bounds.append(Rect2i(c-Vector2i(19,14),Vector2i(39,29)))
	var best := INF
	var hub := Vector2i.ZERO
	for z in 33:
		for x in 33:
			var key := Vector2i(x,z)
			var p := _point(key)
			for rect in town_bounds:
				if rect.grow(4).has_point(p): grid.set_point_solid(key)
			if grid.is_point_solid(key) or _reserved(p):
				grid.set_point_solid(key)
				continue
			var sample := _sample(p)
			if sample.y==WorldGen.Biome.SEA or sample.x>145:
				grid.set_point_solid(key)
				continue
			if sample.y==WorldGen.Biome.RIVER:
				rivers.append(key)
				grid.set_point_weight_scale(key,5)
				continue
			var cost := 1.0+absf(sample.x-98)*.035
			grid.set_point_weight_scale(key,cost)
			var score := p.distance_to(Vector2i(128,128))+cost*16
			if score<best and INSIDE.grow(-32).has_point(p) and _footprint(p)==0:
				best = score
				hub = p
	return hub

# 0 dry, 1 stream, -1 blocked. Check the actual widened lane, not just grid
# vertices. A single sea pixel on either shoulder vetoes the whole path.
func _footprint(p:Vector2i) -> int:
	if _reserved(p): return -1
	var wet := 0
	for x in range(-1,2):
		for z in range(-1,2):
			var q := p+Vector2i(x,z)
			if not INSIDE.has_point(q): continue
			var terrain := _sample(q)
			if terrain.y==WorldGen.Biome.SEA or terrain.x>145: return -1
			if terrain.y==WorldGen.Biome.RIVER: wet = 1
	return wet

func _route(lead:Array[Vector2i],edge:Vector2i,way:Vector2i,out:Vector2i) -> Dictionary:
	var start := (lead[-1]+Vector2i(4,4))/STEP
	if lead.size()>1:
		while GRID.has_point(start) and Vector2(_point(start)-lead[-1]).dot(way)<0: start += way
		while GRID.has_point(start) and grid.is_point_solid(start): start += way
	if not GRID.has_point(start) or grid.is_point_solid(start): return {}
	var end := (edge+Vector2i(4,4))/STEP
	if grid.is_point_solid(end): return {}
	var grade := maxi(DECK,roundi((_sample(edge).x+_sample(edge+out).x)*.5))
	# First seek a dry contour. Only then allow a straight, expensive bridge.
	for wet in [false,true]:
		for key in rivers: grid.set_point_solid(key,not wet)
		grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER if wet else AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		var blocked:Array[Vector2i] = []
		var arm := {}
		for attempt in 5:
			var points := grid.get_id_path(start,end)
			if points.is_empty(): break
			var path:Array[Vector2i] = lead.duplicate()
			for key in points: _line(path,_point(key))
			_line(path,edge)
			if path.size()>255 or path.size()<lead.size() or path[lead.size()-1]!=lead[-1]: break
			arm = {"path":path,"lead":lead.size(),"way":way,"grade":grade}
			var bad := _inspect(arm,wet)
			if bad<0: break
			arm = {}
			var key := (path[bad]+Vector2i(4,4))/STEP
			if key==start or key==end or not GRID.has_point(key) or grid.is_point_solid(key): break
			blocked.append(key)
			grid.set_point_solid(key)
		for key in blocked: grid.set_point_solid(key,false)
		for key in rivers: grid.set_point_solid(key,false)
		if not arm.is_empty(): return arm
	return {}

# Return an offending index for the bounded replan. Never fall back to a
# straight line. Only one crossing, dry abutments and no turns over water.
func _inspect(arm:Dictionary,wet:bool) -> int:
	var path:Array[Vector2i] = arm.path
	var first := -1
	var last := -1
	# A* starts beyond the gate. Replan the returning leg if it crosses
	# the approach, but allow other arms to share this road.
	var visited := {}
	for i in path.size():
		var p := path[i]
		if visited.has(p): return i
		visited[p] = true
		if i>=arm.lead:
			for rect in town_bounds:
				if rect.grow(1).has_point(p): return i
		var water := _footprint(p)
		if water<0: return i
		if water==0: continue
		if not wet or i<arm.lead+2 or i>=path.size()-3: return i
		if first==-1: first = i
		elif last!=i-1 or i-first>=MAX_SPAN: return i
		last = i
	if first<0: return -1
	var d := path[first]-path[first-1]
	if d.length_squared()!=1: return first
	var side := Vector2i(d.y,-d.x)
	var channel := 0
	var last_wet := -1
	for i in range(first,last+2):
		if path[i]-path[i-1]!=d: return i
		if _sample(path[i]).y==WorldGen.Biome.RIVER:
			if channel>0 and i!=last_wet+1: return i
			last_wet = i
			channel += 1
		for s in [-2,2]:
			if _sample(path[i]+side*int(s)).y==WorldGen.Biome.SEA: return i
	if channel<3: return first
	var span := Rect2i(path[first],Vector2i.ONE).expand(path[last])
	for old in spans:
		if old!=span and old.grow(32).intersects(span): return first
	arm.span = span
	arm.first = first
	arm.last = last
	return -1

func _line(path:Array[Vector2i],to:Vector2i) -> void:
	var start := path[-1]
	var steps := (to-start).abs()
	var count := maxi(steps.x,steps.y)
	for i in range(1,count+1):
		var p := Vector2i(Vector2(start).lerp(to,float(i)/count).round())
		if path.size()>1 and path[-2]==p: path.pop_back()
		else: path.append(p)
