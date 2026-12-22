extends RefCounted
## Road coordinates are saved feet, not block centres. Fit the actual paved
## footprint (including both wheel tracks) rather than rotating a three-wide
## flight into the verge at each bend.
const B = Blocks.Id
const Gear = preload("res://scripts/frontier_assets.gd")
# One bit per half-cell. Where two edges meet, fit their union only once.
const EDGES = {Vector2i.LEFT:5,Vector2i.RIGHT:10,Vector2i.UP:3,Vector2i.DOWN:12}
const CORNERS = [Vector2i(-1,-1),Vector2i(1,-1),Vector2i(-1,1),Vector2i(1,1)]
const RADIUS = 40
const FOOTPRINT_MARGIN = 24
var active := {}
var anchor := Vector3.INF

var _sources := {}
var _columns := {}
var _mounted := false
var _towns := {}
var _grade := {}
var _edit := -1
var _fittings := -1
var _footprint := {}
var _footprint_center := Vector3.INF
var _torches := -1

func tick(live,p:Vector3) -> void:
	var world = live.world
	var moved := anchor.distance_squared_to(p)>=36
	var dirty:bool = moved or _edit!=world._edit_counter or _fittings!=live.decor.records.size()
	# Torch edits change the saved cell set, not the terrain edit counter.
	if _torches!=world._torch_cells.size():
		_torches = world._torch_cells.size()
		dirty = true
	# A placeholder can become a real region or vice versa without the
	# player moving or a change to the region count. Never retain terrain.
	if moved:
		anchor = p
		_sources.clear()
		for x in range(floori(p.x-RADIUS)>>8,(floori(p.x+RADIUS)>>8)+1):
			for z in range(floori(p.z-RADIUS)>>8,(floori(p.z+RADIUS)>>8)+1):
				_sources[Vector2i(x,z)] = null
	for cell in _sources:
		var rd:Variant = world.regions.get(cell)
		var roads:Variant = rd.get("king_roads") if rd is Dictionary else null
		if not is_same(_sources[cell],roads):
			_sources[cell] = roads
			dirty = true
	# Grade, LocalGrade and City55 mount their own limestone stair modules.
	# Index these once on settlement arrival, not on each step or edit.
	if _towns.size()!=live.homes.size()+live.hamlets.size() or _changed(live.homes) or _changed(live.hamlets):
		_towns.clear()
		_grade.clear()
		for village in live.homes.values()+live.hamlets.values():
			_towns[village] = true
			for part in village.get_children():
				if part is MeshInstance3D and part.mesh==Gear.model(802) and part.get_child_count()==4:
					_grade[Vector3i(part.global_position.floor())] = part
		dirty = true
	# HorseRideMotion resolves hoof height against whole voxels, then sweeps
	# the rider upwards. A tread under the rider would fail that headroom
	# probe. Exempt just the mounted capsule, never the terrain or scenery.
	if _mounted!=live.horse_ride.mounted:
		_mounted = live.horse_ride.mounted
		for item in active.values(): _rider(world.player,item.body,_mounted)
		dirty = true
	# Region data gets here before the engine finishes meshing its columns.
	# Watch only columns touched by the local survey, not the world's queue.
	if not dirty:
		for column in _columns:
			if _columns[column]!=world._cols.has(column):
				dirty = true
				break
	if not dirty: return
	_columns.clear()
	_edit = world._edit_counter
	# Keep a margin around the survey so ordinary six-block moves reuse it.
	if _fittings!=live.decor.records.size() or _footprint_center.distance_squared_to(anchor)>FOOTPRINT_MARGIN*FOOTPRINT_MARGIN:
		_fittings = live.decor.records.size()
		_footprint_center = anchor
		_index_furniture(live.decor)
	var near_grade := {}
	var paving := _paving(live,near_grade)
	for pos:Vector3i in _grade:
		var stair:MeshInstance3D = _grade[pos]
		if near_grade.has(pos):
			var upper := pos+Vector3i.UP-Vector3i(stair.basis.z.round())
			var intact := _intact(live,pos) and _intact(live,upper)
			if stair.visible!=intact:
				stair.visible = intact
				for body in stair.get_children(): body.get_child(0).disabled = not intact
		for body in stair.get_children(): _rider(world.player,body,_mounted and near_grade.has(pos))
	_sync(live,paving)

func _changed(group:Dictionary) -> bool:
	for key in group:
		if not _towns.has(group[key]): return true
	return false

func _index_furniture(decor) -> void:
	# Saved placements precede streamed meshes. Rasterize nearby rotated
	# bounds once, never scan the furniture list per road tile. Include
	# the survey margin plus room for overhangs (as in HighwayStops).
	var reach := RADIUS+FOOTPRINT_MARGIN+12
	_footprint.clear()
	for key in decor.records:
		var data:Array = decor.records[key]
		if absf(data[1]-anchor.x)>reach or absf(data[3]-anchor.z)>reach: continue
		# Match the box and cell insets from Furnishings.occupied.
		var box:AABB = decor.box_for(data).grow(-.019)
		for x in range(floori(box.position.x),ceili(box.end.x)):
			for z in range(floori(box.position.z),ceili(box.end.z)):
				for y in range(floori(box.position.y),ceili(box.end.y)):
					_footprint[Vector3i(x,y,z)] = true

func _occupied(live,at:Vector3i) -> bool:
	return live.world._torch_cells.has(at) or _footprint.has(at) or (_fittings and live.decor.records.has(str(at)))

func _intact(live,at:Vector3i) -> bool:
	var rd:Variant = live.world.regions.get(Vector2i(at.x>>8,at.z>>8))
	if not rd is Dictionary or not rd.has("blocks"): return false
	return WorldGen.block_at(rd,at.x&255,at.y-1,at.z&255)==B.GRAVEL and WorldGen.block_at(rd,at.x&255,at.y,at.z&255)==B.AIR and not _occupied(live,at)

func _rider(player,body:StaticBody3D,excepted:bool) -> void:
	# Godot retains dead RIDs in a character's exceptions after a body frees.
	var clear:Callable = player.remove_collision_exception_with.bind(body)
	if body.tree_exiting.is_connected(clear)==excepted: return
	if excepted:
		player.add_collision_exception_with(body)
		body.tree_exiting.connect(clear,CONNECT_ONE_SHOT)
	else:
		body.tree_exiting.disconnect(clear)
		clear.call()

func _paving(live,near_grade:Dictionary) -> Dictionary:
	var paving := {}
	for cell:Vector2i in _sources:
		if not _sources[cell] is Array: continue
		var rd:Dictionary = live.world.regions[cell]
		if not rd.has("heightmap") or not rd.has("blocks"): continue
		for path:PackedVector3Array in rd.get("king_roads",[]):
			for point in path:
				if point.distance_squared_to(anchor)>RADIUS*RADIUS: continue
				var center := Vector2i(floori(point.x),floori(point.z))
				for x in range(center.x-1,center.x+2):
					for z in range(center.y-1,center.y+2):
						var at := Vector2i(x,z)
						if x>>8!=cell.x or z>>8!=cell.y or paving.has(at): continue
						var y := _foot(live,rd,at,roundi(point.y),near_grade)
						if y>0: paving[at] = y
	return paving

func _foot(live,rd:Dictionary,at:Vector2i,level:int,near_grade:Dictionary) -> int:
	if not _grade.is_empty():
		for dy in range(-1,2):
			var foot := Vector3i(at.x,level+dy,at.y)
			if _grade.has(foot): near_grade[foot] = true
	var column := Vector2i(at.x>>4,at.y>>4)
	if not _columns.has(column): _columns[column] = live.world._cols.has(column)
	if not _columns[column]: return -1
	var x := at.x&255
	var z := at.y&255
	var h := WorldGen.column_height(rd,x,z)
	if absi(h+1-level)>1 or WorldGen.block_at(rd,x,h,z) not in [B.GRAVEL,B.PLANKS]: return -1
	# A placed block on top of paving is not a new road grade.
	if WorldGen.block_at(rd,x,h-1,z) in [B.GRAVEL,B.PLANKS]: return -1
	if (_fittings or _torches) and _occupied(live,Vector3i(at.x,h+1,at.y)): return -1
	return h+1

func _sync(live,paving:Dictionary) -> void:
	var wanted := {}
	for at:Vector2i in paving:
		var y:int = paving[at]
		var mask := 0
		for d:Vector2i in EDGES:
			if paving.get(at+d)==y+1: mask |= EDGES[d]
		for i in 4:
			var d:Vector2i = CORNERS[i]
			if paving.get(at+d)!=y+1: continue
			if paving.get(at+Vector2i(d.x,0))==y and paving.get(at+Vector2i(0,d.y))==y: mask |= 1<<i
		if not mask: continue
		var timber:bool = live.world.get_block_world(at.x,y-1,at.y)==B.PLANKS
		var pos := Vector3i(at.x,y,at.y)
		if _grade.has(pos) and _grade[pos].visible: continue
		var cap := mask==15 and _recess(paving,at,y)
		# A projecting upper stone covers the exposed gravel riser. Never
		# project over a gap or around a corner into a crossing lane.
		var rim := false
		for d:Vector2i in EDGES:
			if mask==EDGES[d]:
				rim = paving.get(at+d)==y+1 or (paving.get(at+d)==y and _recess(paving,at+d,y))
		wanted[pos] = Vector4i(mask,int(timber),int(cap),int(rim))
		if active.has(pos) and active[pos].profile==wanted[pos]: continue
		if active.has(pos): active[pos].body.queue_free()
		var body := StaticBody3D.new()
		body.position = Vector3(pos)+Vector3(.5,0,.5)
		_fit(body,mask,timber,cap,rim)
		live.add_child(body)
		if _mounted: _rider(live.world.player,body,true)
		active[pos] = {"body":body,"profile":wanted[pos]}
	for pos in active.keys():
		if not wanted.has(pos):
			active[pos].body.queue_free()
			active.erase(pos)

# A one-cell notch bounded by three upper faces can finish flush if
# the entrance already has a half-step spanning both corners.
func _recess(paving:Dictionary,at:Vector2i,y:int) -> bool:
	var open := Vector2i.ZERO
	for d:Vector2i in EDGES:
		if paving.get(at+d)==y+1: continue
		if open!=Vector2i.ZERO or paving.get(at+d)!=y: return false
		open = d
	if open==Vector2i.ZERO: return false
	var side := Vector2i(open.y,-open.x)
	return paving.get(at+open+side)==y and paving.get(at+open-side)==y

func _fit(body:StaticBody3D,mask:int,timber:bool,cap:bool,rim:bool) -> void:
	if mask==15:
		_tread(body,Vector3.ZERO,Vector3(1,.5,1),timber)
		if cap: _tread(body,Vector3.UP*.5,Vector3(1,.5,1),timber)
		return
	for d:Vector2i in EDGES:
		if (mask & EDGES[d])!=EDGES[d]: continue
		var up := Vector3(d.x,0,d.y)
		var size := Vector3(1,.5,1)-up.abs()*.5
		_tread(body,up*.25,size,timber)
		if rim: _tread(body,up*.4375+Vector3.UP*.5,size-up.abs()*.375,timber)
		mask &= ~EDGES[d]
	for i in 4:
		if mask & (1<<i):
			var d:Vector2i = CORNERS[i]
			_tread(body,Vector3(d.x,0,d.y)*.25,Vector3.ONE*.5,timber)

func _tread(body:StaticBody3D,pos:Vector3,size:Vector3,timber:bool) -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = Gear.model(807 if timber else 809)
	mesh.position = pos
	mesh.scale = Vector3(size.x,1,size.z)
	body.add_child(mesh)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	shape.position = pos+Vector3.UP*.25
	body.add_child(shape)
