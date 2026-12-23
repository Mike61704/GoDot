extends RefCounted
## Survey data is optional and owned by the streamed region. Never pave,
## generate neighbours, save markers, or make scenery a collision obstacle.
const Model = preload("res://scripts/highway_signs_model.gd")
const B = Blocks.Id
const LIMIT = 6
var active := 0
var surveys := {}
var next_scan := 0.0

func tick(live,p:Vector3):
	for cell:Vector2i in surveys.keys():
		var rd:Variant = live.world.regions.get(cell)
		if not rd is Dictionary or not is_same(rd.get("king_roads"),surveys[cell].roads) or not _near(cell,p):
			for spot in surveys[cell].spots: _remove(spot)
			surveys.erase(cell)
	if live.clock<next_scan: return
	next_scan = live.clock+.55
	for cell:Vector2i in live.world.regions:
		if not _near(cell,p): continue
		var rd:Variant = live.world.regions[cell]
		if not rd is Dictionary or not rd.get("king_roads") is Array or rd.king_roads.is_empty(): continue
		if not surveys.has(cell):
			var site:Dictionary = live.sites.get(cell,{})
			if not live.sites.has(cell): site = live.Sites.plan(live.gen,cell.x,cell.y,rd.get("vault_version",1))
			surveys[cell] = _survey(rd.king_roads,cell,site)
		var survey:Dictionary = surveys[cell]
		for spot in survey.spots:
			if spot.at.distance_to(p)>72:
				_remove(spot)
			elif spot.node:
				if not _clear(live,spot.node.position): _remove(spot)
			elif active<LIMIT and spot.at.distance_to(p)<60 and live.clock>=spot.get("retry",0.0):
				var foot := _verge(live,spot.at,survey.line)
				if not foot.is_finite():
					spot.retry = live.clock+5
					continue
				spot.node = Model.new()
				spot.node.build(spot.arms,spot.town,spot.lit,spot.at-foot)
				spot.node.position = foot
				live.add_child(spot.node,true)
				active += 1
			if spot.node: spot.node.daylight(live.world._time)

func _near(cell:Vector2i,p:Vector3) -> bool:
	return absf(p.x-cell.x*256-128)<205 and absf(p.z-cell.y*256-128)<205

func _remove(spot:Dictionary):
	if spot.node:
		spot.node.queue_free()
		spot.node = null
		active -= 1

func _town(site:Dictionary,cell:Vector2i,gate:Vector3) -> String:
	if not site.get("town",false) and not site.get("hamlet",false): return ""
	var offset := Vector2i(floori(gate.x),floori(gate.z))-cell*256-Vector2i(site.center.x,site.center.z)
	if site.get("prototype",false):
		for pair in preload("res://scripts/town_grade.gd").EXITS:
			if offset==pair[0]: return "Castle town"
	elif site.get("city",false):
		if offset.length_squared()==2500 and (offset.x==0 or offset.y==0): return "Royal city"
	elif offset in preload("res://scripts/local_grade.gd").exits(site):
		if site.get("hamlet",false): return "Hamlet"
		return "Castle town" if site.get("keep",false) else "Town"
	return ""

func _survey(roads:Array,cell:Vector2i,site:Dictionary) -> Dictionary:
	var line := {}
	var joins := {}
	for road in roads:
		if not road is PackedVector3Array or road.size()<7: continue
		for i in road.size():
			var at:Vector3 = road[i]
			var key := Vector2i(floori(at.x),floori(at.z))
			if line.has(key): joins[at] = true
			line[key] = true
	var spots := []
	for at:Vector3 in joins:
		if spots.any(func(s): return s.at.distance_to(at)<22): continue
		var arms := []
		var exits := {}
		for road in roads:
			if not road is PackedVector3Array: continue
			var i:int = road.find(at)
			if i<0: continue
			if i>0: exits[road[i-1]] = true
			if i+1<road.size(): exits[road[i+1]] = true
			for j:int in [maxi(0,i-7),mini(road.size()-1,i+7)]:
				var dir:Vector3 = road[j]-at
				dir.y = 0
				if dir.length()<3: continue
				dir = dir.normalized()
				if not arms.any(func(a): return a.dot(dir)>.86): arms.append(dir)
		if exits.size()>=3 and arms.size()>=3 and arms.size()<=4:
			spots.append({at=at,arms=arms,node=null,town="",lit=true})
	# Return blades only name a settlement at a verified gate of this road.
	# Beyond the approaches use local bearings, not predictions about a seam.
	for road in roads:
		if not road is PackedVector3Array or road.size()<20: continue
		var town := _town(site,cell,road[0])
		var roll := hash(road[-1])
		var targets := []
		if not town.is_empty(): targets.append(9)
		if road.size()>=65: targets.append(road.size()*2/3)
		for j:int in targets:
			var at:Vector3 = road[j]
			if spots.any(func(s): return s.at.distance_to(at)<30): continue
			var back:Vector3 = road[j-7]-at
			var out:Vector3 = road[j+7]-at
			back.y = 0
			out.y = 0
			if back.length()<3 or out.length()<3 or back.normalized().dot(out.normalized())>-.4: continue
			var lit := absf(back.z)>absf(back.x) if j==9 else roll%4==0
			spots.append({at=at,arms=[back.normalized(),out.normalized()],node=null,town=town if j==9 else "",lit=lit})
	return {roads=roads,line=line,spots=spots}

func _verge(live,at:Vector3,line:Dictionary) -> Vector3:
	var center := Vector2i(floori(at.x),floori(at.z))
	for x in [-4,4,-3,3,0,-2,2,-1,1]:
		for z in [-4,4,-3,3,0,-2,2,-1,1]:
			var cell := center+Vector2i(x,z)
			if not Rect2i(2,2,252,252).has_point(Vector2i(cell.x&255,cell.y&255)): continue
			if not _beside(cell,line): continue
			var y:int = live.floor_at(cell.x,roundi(at.y),cell.y,true)
			if y<=WorldGen.SEA_LEVEL: continue
			var foot := Vector3(cell.x+.5,y,cell.y+.5)
			if _clear(live,foot): return foot
	return Vector3.INF

func _beside(cell:Vector2i,line:Dictionary) -> bool:
	var near := false
	for x in range(-4,5):
		for z in range(-4,5):
			if not line.has(cell+Vector2i(x,z)): continue
			var d := x*x+z*z
			if d<13: return false
			if d<=16: near = true
	return near

func _clear(live,foot:Vector3) -> bool:
	var base := Vector3i(foot.floor())
	if live.world.get_block_world(base.x,base.y-1,base.z) not in [B.GRASS,B.SAND]: return false
	# A loaded furnishing may span many tiles beyond its anchor. Never evict
	# it, and respect saved records even before the furniture streamer mounts.
	var space := AABB(foot-Vector3(1.55,0,1.55),Vector3(3.1,4,3.1))
	for part:MeshInstance3D in live.decor.pieces.values():
		if part.position.distance_squared_to(foot)>144: continue
		if space.intersects(part.transform*part.mesh.get_aabb()): return false
	var torches:Dictionary = live.world._torch_cells if live.world is WorldRoot else {}
	for x in range(base.x-1,base.x+2):
		for z in range(base.z-1,base.z+2):
			for y in range(base.y,base.y+4):
				var cell := Vector3i(x,y,z)
				if torches.has(cell) or (not live.decor.records.is_empty() and live.decor.records.has(str(cell))): return false
				var block:int = live.world.get_block_world(x,y,z)
				if block!=B.AIR and not (y==base.y and block==B.GRASS_TUFT): return false
	return true