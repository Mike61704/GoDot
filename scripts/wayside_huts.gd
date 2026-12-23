extends RefCounted
## One small clearing at most per road region. Never pave, cut trees or edit the save.
const Sites = preload('res://scripts/realm_sites.gd')
const Vault = preload('res://scripts/deep_vault.gd')
const Mines = preload('res://scripts/old_mines.gd')
const Witch = preload('res://scripts/wood_witch.gd')
const B = Blocks.Id
const INSET := Rect2i(10,10,236,236)
const House = preload('res://scripts/wayside_huts_house.gd')
var witch := Witch.new()
var active:Dictionary = {}
var candidates := {}
var next_scan := 0.0

func tick(live,p:Vector3):
	var regions:Dictionary = live.world.regions
	for cell in candidates.keys():
		var rd = regions.get(cell)
		# A replacement road array also invalidates a cached empty survey.
		if not rd is Dictionary or not is_same(rd.get('king_roads'),candidates[cell].roads) or (
			absf(p.x-cell.x*256-128)>224 or absf(p.z-cell.y*256-128)>224):
			candidates.erase(cell)
	for cell in active.keys():
		var site:Dictionary = active[cell]
		if not candidates.has(cell) or site.base.distance_to(p)>96 or (
			live.clock>=next_scan and not _clear(live,regions[cell],site)):
			site.house.queue_free()
			active.erase(cell)
	if live.clock<next_scan: return
	next_scan = live.clock+.65
	# LivingWorld passes feet. Only defer new mounts; entering a hut must not evict it.
	var player := AABB(p-Vector3(.34,0,.34),Vector3(.68,1.8,.68))
	for cell:Vector2i in regions:
		if active.has(cell) or not eligible(live.gen,cell): continue
		if absf(p.x-cell.x*256-128)>200 or absf(p.z-cell.y*256-128)>200: continue
		var rd = regions[cell]
		if not rd is Dictionary or not rd.get('king_roads') is Array or rd.king_roads.is_empty(): continue
		if rd.get('heightmap',[]).size()!=65536 or rd.get('blocks',[]).size()!=16777216: continue
		if not candidates.has(cell):
			candidates[cell] = {roads=rd.king_roads,site=find_site(live.gen,cell,rd,_mapped(live,cell))}
		var site:Dictionary = candidates[cell].site
		if site.is_empty() or p.distance_to(site.base)>72: continue
		if _bounds(site.base).intersects(player) or not _clear(live,rd,site): continue
		var house := House.new()
		house.wayhouse = site.title==House.WAYHOUSE
		house.position = site.base
		house.rotation.y = site.yaw
		house.build()
		live.add_child(house)
		active[cell] = site.duplicate()
		active[cell].house = house

# After discovery the Wayfinder pin owns the location. If a subsequent build
# rules out this site, do not choose another clearing under the same pin ID.
func _mapped(live,cell:Vector2i) -> Vector2:
	var book = live.state.get('wayfinder')
	if not book is Dictionary or not book.get('places') is Dictionary: return Vector2.INF
	var marker = book.places.get('wayhouse/'+str(cell))
	if marker is Array and marker.size()==4 and marker[2]=='wayhouse' and (
		marker[0] is float or marker[0] is int) and (marker[1] is float or marker[1] is int):
		return Vector2(marker[0],marker[1])
	return Vector2.INF

func _bounds(base:Vector3) -> AABB:
	return AABB(base-Vector3(4.5,2,4.5),Vector3(9,10,9))

# Recheck the cached clearing on remount and while visible. Player work wins,
# including offscreen furniture which is recorded but not physically mounted.
func _clear(live,rd:Dictionary,site:Dictionary) -> bool:
	var q := Vector3i(site.base.floor())
	var local := Vector2i(q.x&255,q.z&255)
	var offset:Vector3 = site.road-site.base
	var front := Vector2i(signi(roundi(offset.x)),signi(roundi(offset.z)))
	if not _fits(rd,local,front,q.y-1,roundi(offset.length())): return false
	var bounds := _bounds(site.base)
	for record in live.decor.records.values():
		if absf(record[1]-site.base.x)>16 or absf(record[3]-site.base.z)>16: continue
		if bounds.intersects(live.decor.box_for(record)): return false
	if live.world is WorldRoot:
		for torch in live.world._torch_cells:
			if bounds.has_point(Vector3(torch)+Vector3.ONE*.5): return false
	return true

func eligible(gen,cell:Vector2i) -> bool:
	# Reserve the entire witch region, including a persisted or relocated clearing.
	return WorldGen._hash2(gen._seed+51603,cell.x,cell.y)%3==0 and not witch.eligible(gen,cell)

func _reserved(gen,cell:Vector2i,rd:Dictionary) -> Array[Rect2i]:
	var avoid:Array[Rect2i] = []
	var version:int = rd.get('vault_version',1)
	var town := Sites.plan(gen,cell.x,cell.y,version)
	if not town.is_empty():
		var c:Vector3i = town.center
		avoid.append(Rect2i(c.x-70,c.z-80,145,150)) # includes approaches and crypt
	var vault := Vault.plan(gen,cell.x,cell.y,version)
	if not vault.is_empty():
		var e:Vector3i = vault.entry
		avoid.append(Rect2i(e.x-33,e.z-18,67,124))
	var mine:Dictionary = rd.old_mine if rd.has('old_mine') else Mines.recover(rd)
	if not mine.is_empty():
		var m:Vector3i = mine.mouth
		var end:Vector3i = m+mine.runs[0][1]*mine.runs[0][2]
		avoid.append(Rect2i(m.x,m.z,1,1).expand(Vector2i(end.x,end.z)).grow(18))
	return avoid

func find_site(gen,cell:Vector2i,rd:Dictionary,mapped:=Vector2.INF) -> Dictionary:
	if not eligible(gen,cell) or not rd.get('king_roads') is Array or rd.king_roads.is_empty(): return {}
	var avoid := _reserved(gen,cell,rd)
	var roll := WorldGen._hash2(gen._seed+51604,cell.x,cell.y)
	var title := House.WAYHOUSE if roll%2==0 else 'Woodcutter’s hut'
	var roads:Array = rd.king_roads.filter(func(path): return path.size()>=32)
	roads.sort_custom(func(a,b): return a[-1]<b[-1])
	for n in roads.size():
		var path:PackedVector3Array = roads[(roll+n)%roads.size()]
		for i in range(14+(roll>>6)%4,path.size()-12,4):
			var road := path[i]
			var start := Vector2i(floori(road.x),floori(road.z))-cell*256
			var delta := (path[i+3]-path[i-3]).abs()
			var across := Vector2i.RIGHT if delta.z>delta.x else Vector2i.DOWN
			for side in [-1,1]:
				var front:Vector2i = across*side
				var distance := 10+WorldGen._hash2(roll,start.x,start.y)%6
				var q := start-front*distance
				if not INSET.has_point(q): continue
				var base := road-Vector3(front.x,0,front.y)*distance
				if mapped.is_finite() and Vector2(base.x,base.z)!=mapped: continue
				if avoid.any(func(box): return box.grow(5).has_point(q)): continue
				if not _fits(rd,q,front,int(road.y)-1,distance): continue
				if not _clear_of_roads(base,rd.king_roads): continue
				return {base=base,road=road,title=title,yaw=atan2(front.x,front.y)}
	return {}

func _clear_of_roads(base:Vector3,roads:Array) -> bool:
	for path in roads:
		for point:Vector3 in path:
			if Vector2(point.x-base.x,point.z-base.z).length_squared()<81: return false
	return true

# Keep the path from the road level. Allow one block of fall under the plinth.
func _fits(rd:Dictionary,q:Vector2i,front:Vector2i,h:int,distance:int) -> bool:
	if h<=WorldGen.SEA_LEVEL or h>WorldGen.REGION_HEIGHT-10: return false
	var right := Vector2i(front.y,-front.x)
	for z in range(distance,-4,-1):
		var width := 3 if z<=4 else 0
		for x in range(-width,width+1):
			var pos := q+front*z+right*x
			var y:int = rd.heightmap[pos.x+256*pos.y]
			if y!=h and (z>=3 or y!=h-1): return false
			var ground := WorldGen.block_at(rd,pos.x,y,pos.y)
			if ground!=B.GRASS and not (z>4 and ground==B.GRAVEL): return false
			var top := WorldGen.block_at(rd,pos.x,y+1,pos.y)
			if top!=B.AIR and (top==B.SAPLING or not Blocks.is_plant(top)): return false
	return true
