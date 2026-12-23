extends RefCounted
## Fresh generation only. Worker-local surveys; never read a neighboring region,
## the scene tree, or player edits. Coordinates stay local until the final export.
const B = Blocks.Id
const Plan = preload("res://scripts/king_roads_plan.gd")
const Vault = preload("res://scripts/deep_vault.gd")
const Sites = preload("res://scripts/realm_sites.gd")
const DIRS = Plan.DIRS
const INSIDE = Plan.INSIDE
const DECK = Plan.DECK
const AROUND = [Vector2i(-1,-1),Vector2i(0,-1),Vector2i(1,-1),Vector2i(-1,0),
	Vector2i(1,0),Vector2i(-1,1),Vector2i(0,1),Vector2i(1,1)]

var gen:WorldGen
var sites := {}
var plans := {}
var origin:Vector2i
var ground:PackedByteArray
var level := {}
var fixed := {}
var approach := {}
var paths := []
var timber := {}
var protected:Array[Rect2i] = []

# Keep the union of short, complete itineraries. Any seam on a successful
# chain can rediscover that same chain in either direction. Unlike a local
# degree check, this cannot leave a spur if another edge is later rejected.
func _site(cell:Vector2i) -> Dictionary:
	if not sites.has(cell): sites[cell] = Sites.plan(gen,cell.x,cell.y)
	return sites[cell]

func _arms(cell:Vector2i) -> Dictionary:
	if not plans.has(cell):
		var vault := Vault.plan(gen,cell.x,cell.y)
		plans[cell] = Plan.new().survey(gen,cell,_site(cell),vault)
	return plans[cell]

func _connected(chain:Array) -> bool:
	var front := _site(chain[0]).is_empty()
	if not front and not _site(chain[-1]).is_empty():
		for i in chain.size()-1:
			var d:Vector2i = chain[i+1]-chain[i]
			if not _arms(chain[i]).has(d) or not _arms(chain[i+1]).has(-d): return false
		return true
	if chain.size()>=5: return false
	for d:Vector2i in DIRS:
		var next:Vector2i = (chain[0] if front else chain[-1])+d
		if chain.has(next): continue
		if _connected([next]+chain if front else chain+[next]): return true
	return false

func build(generator:WorldGen,rd:Dictionary,heights:PackedByteArray,town:Dictionary,vault:Dictionary) -> Array:
	var cell := Vector2i(rd.rx,rd.rz)
	gen = generator
	origin = cell*256
	ground = heights
	sites[cell] = town
	var survey := Plan.new()
	var arms := survey.survey(gen,cell,town,vault)
	plans[cell] = arms
	protected = survey.protected
	var selected := {}
	for d:Vector2i in DIRS:
		if arms.has(d) and _connected([cell,cell+d]): selected[d] = arms[d]
	var skip := _fork(selected.values()) if town.is_empty() else 0
	for d:Vector2i in selected:
		var arm:Dictionary = selected[d]
		var path:Array[Vector2i] = arm.path.slice(skip)
		paths.append(path)
		var along := Vector2i(-d.y,d.x)
		for s in range(-1,2): fixed[path[-1]+along*s] = arm.grade
		if not town.is_empty():
			var side := Vector2i(arm.way.y,-arm.way.x)
			for s in range(-1,2): fixed[path[0]+side*s] = town.center.y
		for p in path: level[p] = maxi(DECK,ground[_index(p)])
		if arm.has("span") and arm.first>skip:
			var axis:Vector2i = arm.path[arm.first]-arm.path[arm.first-1]
			var side := Vector2i(axis.y,-axis.x)
			for i in range(arm.first-1,arm.last+2):
				for s in range(-1,2):
					var q:Vector2i = arm.path[i]+side*s
					if i>=arm.first and i<=arm.last: timber[q] = axis
					fixed[q] = DECK
	if not town.is_empty():
		for arm in selected.values(): _approach(rd,arm,town.center.y)
	# Widen after laying out ALL centerlines. Branches share one grade, and
	# shoulders and parapets can never block a second route through a junction.
	for path in paths:
		for p:Vector2i in path:
			if p==path[0] and not town.is_empty(): continue
			for offset:Vector2i in AROUND:
				var q := p+offset
				if INSIDE.has_point(q) and not level.has(q): level[q] = level[p]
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

# All retained arms may start along the same track. Begin at their actual
# fork, before widening or placing bridge supports, not at an orphan tail.
func _fork(arms:Array) -> int:
	if arms.size()<2: return 0
	var first:Array = arms[0].path
	for i in range(1,first.size()):
		for arm in arms:
			if i>=arm.path.size() or arm.path[i]!=first[i]: return i-1
	return 0

static func _index(p:Vector2i) -> int:
	return p.x+256*p.y

# Honor existing cut-and-fill lanes, but never pin natural gravel or trees
# as a stair flight. LocalGrade uses cobble under intact approaches.
func _approach(rd:Dictionary,arm:Dictionary,start:int) -> void:
	var side := Vector2i(arm.way.y,-arm.way.x)
	var h := start
	for i in arm.lead:
		var p:Vector2i = arm.path[i]
		var j := _index(p)
		if i:
			var y:int = rd.heightmap[j]
			if absi(y-h)>1 or rd.blocks[(j<<8)+y]!=B.GRAVEL: break
			# The canopy-dependent local approach is a preference, not a
			# reason to change a port already promised to another region.
			for q:Vector2i in fixed:
				var delta := (p-q).abs()
				var distance := maxi(delta.x-absi(side.x),delta.y-absi(side.y))
				if absi(fixed[q]-y)>distance: return
			h = y
		for s in range(-1,2):
			var q := p+side*s
			fixed[q] = h
			approach[q] = true

func _reserved(p:Vector2i,pad:int) -> bool:
	for rect in protected:
		if rect.grow(pad).has_point(p): return true
	return false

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
	for p:Vector2i in timber:
		var axis:Vector2i = timber[p]
		var side := Vector2i(axis.y,-axis.x)
		for s in [-1,1]:
			var q := p+side*int(s)
			if level.has(q) or not INSIDE.has_point(q): continue
			var j := _index(q)
			if ground[j]>DECK or rd.biomes[j]==WorldGen.Biome.SEA or _reserved(q,0): continue
			var pier := posmod((q.x+origin.x)*axis.x+(q.y+origin.y)*axis.y,5)==0
			var h:int = level[p]
			var base := j<<8
			for y in range(h+2,rd.heightmap[j]+2): rd.blocks[base+y] = B.AIR
			if pier:
				for y in range(ground[j]+1,h+2): rd.blocks[base+y] = B.LOG
			else:
				rd.blocks[base+h] = B.PLANKS
				rd.blocks[base+h+1] = B.HEWN_OAK
			rd.heightmap[j] = h+1
