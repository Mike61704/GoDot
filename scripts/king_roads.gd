extends RefCounted
## Fresh generation only. One survey per worker; never read a neighboring region,
## the scene tree, or player edits. Coordinates stay local until the final export.
const B = Blocks.Id
const Grade = preload("res://scripts/town_grade.gd")
const Local = preload("res://scripts/local_grade.gd")
const Witch = preload("res://scripts/wood_witch.gd")
const DIRS = [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]
const INSIDE = Rect2i(0,0,256,256)
const GRID = Rect2i(1,1,63,63)
const STEP = 4
const SEA = WorldGen.SEA_LEVEL
const DECK = SEA+4
const AROUND = [Vector2i(-1,-1),Vector2i(0,-1),Vector2i(1,-1),Vector2i(-1,0),
	Vector2i(1,0),Vector2i(-1,1),Vector2i(0,1),Vector2i(1,1)]

var origin:Vector2i
var grid := AStarGrid2D.new()
var ground:PackedByteArray
var level := {}
var fixed := {}
var approach := {}
var paths := []
var timber := {}
var protected:Array[Rect2i] = []

func build(gen, rd:Dictionary, heights:PackedByteArray, town:Dictionary, vault:Dictionary) -> Array:
	var cell := Vector2i(rd.rx,rd.rz)
	origin = cell*256
	ground = heights
	var witch := Witch.new().find_site(gen,cell,rd)
	var hub := _survey(gen,town,vault,witch)
	var gates := _entrances(town)
	for d:Vector2i in DIRS:
		var edge := _crossing(gen,d)
		var path:Array[Vector2i] = []
		if gates.has(d):
			_approach(path,rd,gates[d],d,town)
		else:
			path.append(hub)
		_route(path,edge)
		paths.append(path)
		for p in path:
			level[p] = maxi(DECK,ground[_index(p)])
			if ground[_index(p)]<SEA and not approach.has(p):
				timber[p] = true
				for offset:Vector2i in AROUND: timber[p+offset] = true
	# Widen after laying out ALL centerlines. Branches share one grade, and
	# shoulders and parapets can never block a second route through a junction.
	for path in paths:
		for p:Vector2i in path:
			if p==path[0] and not gates.is_empty(): continue
			for offset:Vector2i in AROUND:
				var q := p+offset
				if INSIDE.has_point(q) and not level.has(q): level[q] = level[p]
	for p in level:
		if ground[_index(p)]<SEA and not approach.has(p): timber[p] = true
	_grade()
	_bridge(rd)
	for p:Vector2i in level:
		_pave(rd,p,level[p])
	var routes := []
	for path in paths:
		var points := PackedVector3Array()
		for p:Vector2i in path:
			points.append(Vector3(origin.x+p.x+.5,level[p]+1,origin.y+p.y+.5))
		routes.append(points)
	return routes

static func _index(p:Vector2i) -> int:
	return p.x+256*p.y

# Both sides sample the same signed world-space boundary. Prefer an easy dry
# saddle, but carry a deck across the seam when the entire shore is flooded.
func _crossing(gen,d:Vector2i) -> Vector2i:
	var across := d.abs()
	var along := Vector2i(across.y,across.x)
	var boundary := origin+d.max(Vector2i.ZERO)*256
	var roll:int = gen._hash2(gen._seed+515+across.x,boundary.x,boundary.y)
	var best := INF
	var edge:Vector2i
	var grade := 0
	for i in 12:
		var t := 72+4*((roll+11*i)%29)
		var p := boundary+along*t
		var a:int = gen.surface_height(p.x,p.y)
		var b:int = gen.surface_height(p.x-across.x,p.y-across.y)
		var cost := absi(a-b)*3+maxi(0,SEA+2-mini(a,b))*2+absf(a-98)*.18+i*.4
		if cost>=best: continue
		best = cost
		edge = p-origin-d.max(Vector2i.ZERO)
		grade = maxi(DECK,roundi((a+b)*.5))
	# Pin only the winning crossing, including the two outer wheel tracks.
	for s in [-1,0,1]: fixed[edge+along*int(s)] = grade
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

func _survey(gen,town:Dictionary,vault:Dictionary,witch:Vector3) -> Vector2i:
	grid.region = GRID
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var avoid:Array[Rect2i] = []
	if not vault.is_empty():
		var e:Vector3i = vault.entry
		protected.append(Rect2i(e.x-29,e.z-16,59,118))
	if witch.is_finite():
		var q := Vector2i(floori(witch.x),floori(witch.z))-origin
		protected.append(Rect2i(q-Vector2i(7,7),Vector2i(15,16)))
	avoid.append_array(protected)
	if not town.is_empty():
		var c := Vector2i(town.center.x,town.center.z)
		if town.get("city",false): avoid.append(Rect2i(c-Vector2i(60,60),Vector2i(121,121)))
		elif town.get("hamlet",false): avoid.append(Rect2i(c-Vector2i(12,11),Vector2i(25,23)))
		else:
			avoid.append(Rect2i(c+Vector2i(18,-7),Vector2i(40,15))) # crypt
			if town.get("prototype",false): avoid.append(Rect2i(c-Vector2i(37,60),Vector2i(74,99)))
			elif town.town: avoid.append(Rect2i(c-Vector2i(29,52),Vector2i(59,71)))
			else: avoid.append(Rect2i(c-Vector2i(19,14),Vector2i(39,29)))
	for rect in avoid:
		# Keep the outer ring open even at a corner clearing. With a four-
		# block inset the route still clears a witch's 7x9 foundation.
		var box := rect.grow(3).intersection(Rect2i(5,5,247,247))
		var lo := (box.position+Vector2i(3,3))/STEP
		var hi := (box.end-Vector2i.ONE)/STEP
		grid.fill_solid_region(Rect2i(lo,hi-lo+Vector2i.ONE).intersection(GRID))
	var roll:int = gen._hash2(gen._seed+1515,origin.x,origin.y)
	var target := Vector2i(96+roll%65,96+(roll>>8)%65)
	var hub:Vector2i
	var best := INF
	# Four-block survey, not a per-voxel script search. Favor contours, shallow
	# crossings and gentle bends through meadows over cliffs and open water.
	for z in range(1,64):
		for x in range(1,64):
			var key := Vector2i(x,z)
			if grid.is_point_solid(key): continue
			var p := key*STEP
			var j := _index(p)
			var h := ground[j]
			var slope := maxi(absi(ground[j+2]-ground[j-2]),absi(ground[j+512]-ground[j-512]))
			var cost:float = 1.45+.65*gen._detail.get_noise_2d(origin.x+p.x,origin.y+p.y)
			cost += .38*maxi(0,slope-1) if h>=SEA else 1.6+.08*(SEA-h)
			grid.set_point_weight_scale(key,maxf(1,cost))
			var score := p.distance_to(target)+cost*12
			if score<best:
				best = score
				hub = p
	return hub

func _approach(path:Array[Vector2i],rd:Dictionary,gate:Vector2i,d:Vector2i,town:Dictionary) -> void:
	if not town.town and not town.get("hamlet",false) and d==Vector2i.RIGHT: d = Vector2i.DOWN
	var side := Vector2i(d.y,-d.x)
	var local:bool = town.get("expansion",false) and (town.town or town.get("hamlet",false))
	var length := 10 if town.get("city",false) else (Local.LIMIT if local else Grade.LENGTH)
	var surveying := true
	for i in range(length+1):
		var p := gate+d*i
		var j := _index(p)
		var h:int = rd.heightmap[j]
		if i>0 and _reserved(p,5): break
		if rd.blocks[(j<<8)+h]!=B.GRAVEL: surveying = false
		if not surveying and i>=10: break
		path.append(p)
		if i==0: h = town.center.y
		if surveying or i==0:
			for s in [-1,0,1]:
				var q := p+side*int(s)
				fixed[q] = h
				approach[q] = true

func _reserved(p:Vector2i,pad:int) -> bool:
	for rect in protected:
		if rect.grow(pad).has_point(p): return true
	return false

func _route(path:Array[Vector2i],edge:Vector2i) -> void:
	var start := (path[-1]+Vector2i(2,2))/STEP
	# Some gates (the southern keep and outer city wall) open into a broad
	# exclusion rectangle. Walk straight out before starting the search.
	if grid.is_point_solid(start):
		var direction := path[-1]-path[-2]
		while grid.is_point_solid(start): start += direction
	var end := (edge/STEP).clamp(GRID.position,GRID.end-Vector2i.ONE)
	var points := grid.get_id_path(start,end)
	for i in points.size():
		var p:Vector2i = points[i]*STEP
		if i and i+1<points.size():
			p += points[i-1]+points[i+1]-points[i]*2
		_line(path,p)
	_line(path,edge)

func _line(path:Array[Vector2i],to:Vector2i) -> void:
	var start := path[-1]
	var steps := (to-start).abs()
	var count := maxi(steps.x,steps.y)
	for i in range(1,count+1):
		var p := Vector2i(Vector2(start).lerp(to,float(i)/count).round())
		if path.size()>1 and path[-2]==p: path.pop_back()
		else: path.append(p)

# A two-pass slope envelope over the union, including diagonal wheel tracks.
# Cut peaks first, then raise low ground to meet the fixed approaches.
func _grade() -> void:
	for p in fixed:
		if level.has(p): level[p] = fixed[p]
	for sign_value:int in [1,-1]:
		var queue := level.keys() if sign_value==1 else fixed.keys()
		if sign_value<0:
			for q in fixed: level[q] = fixed[q]
		var index := 0
		while index<queue.size():
			var p:Vector2i = queue[index]
			index += 1
			if not level.has(p): continue
			var limit:int = level[p]+sign_value
			for offset:Vector2i in AROUND:
				var q := p+offset
				if level.has(q) and (level[q]-limit)*sign_value>0:
					level[q] = limit
					queue.append(q)

func _pave(rd:Dictionary,p:Vector2i,h:int) -> void:
	var j := _index(p)
	var base := j<<8
	var flower:int = rd.blocks[base+ground[j]+1]
	if flower>=B.FLOWER_RED and flower<=B.FLOWER_ORANGE: _verge(rd,p,flower)
	for y in range(h+1,rd.heightmap[j]+2): rd.blocks[base+y] = B.AIR
	if timber.has(p) and not approach.has(p):
		rd.blocks[base+h] = B.PLANKS
		rd.heightmap[j] = h
		return
	# Cobble under gravel identifies existing straight stair flights to LocalGrade.
	# New winding lanes use a stone bed so they cannot extend a flight around a bend.
	for y in range(ground[j]+1,h-1): rd.blocks[base+y] = B.COBBLESTONE
	rd.blocks[base+h-1] = B.STONE
	if approach.has(p): rd.blocks[base+h-1] = B.COBBLESTONE
	rd.blocks[base+h] = B.GRAVEL
	rd.heightmap[j] = h

# Displaced wildflowers belong on the verge, not buried in the roadbed.
func _verge(rd:Dictionary,p:Vector2i,flower:int) -> void:
	for offset:Vector2i in AROUND:
		var q := p+offset*2
		if not INSIDE.has_point(q) or level.has(q) or _reserved(q,1): continue
		var j := _index(q)
		var at:int = (j<<8)+rd.heightmap[j]
		if rd.blocks[at]!=B.GRASS or rd.blocks[at+1] not in [B.AIR,B.GRASS_TUFT]: continue
		rd.blocks[at+1] = flower
		return

# A rim of hewn oak ties the deck together. Pairs of piles run all the way
# to the riverbed; leave the center free for water, boats and swimmers.
func _bridge(rd:Dictionary) -> void:
	var rim := {}
	for p:Vector2i in timber:
		if not level.has(p): continue
		for d:Vector2i in AROUND:
			var q := p+d
			if not INSIDE.has_point(q) or level.has(q): continue
			var j := _index(q)
			if ground[j]>SEA+2 or _reserved(q,0): continue
			var pier := (not d.x or not d.y) and posmod((q.x+origin.x)*d.y+(q.y+origin.y)*d.x,5)==0
			if rim.has(q) and not pier: continue
			rim[q] = true
			var h:int = level[p]
			var base := j<<8
			for y in range(h+2,rd.heightmap[j]+2): rd.blocks[base+y] = B.AIR
			if pier:
				for y in range(ground[j]+1,h+2): rd.blocks[base+y] = B.LOG
			else:
				rd.blocks[base+h] = B.PLANKS
				rd.blocks[base+h+1] = B.HEWN_OAK
			rd.heightmap[j] = h+1
