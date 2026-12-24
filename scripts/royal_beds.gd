extends RefCounted

const CLAIM := "royal_bed"
const FOOT := .85 # Centered player capsule, scenes/player.tscn.

static func hint(live,use:bool) -> String:
	var feet:Vector3 = live.world.player.global_position - Vector3.UP * FOOT
	var best := 2.4
	var bed := Vector3.INF
	var reserved := false
	for village in live.homes.values():
		var beds:Dictionary = village.get_meta("royal_beds",{})
		for key in beds:
			var point:Vector3 = village.to_global(beds[key])
			var distance := feet.distance_to(point)
			if distance < best and live.unobstructed(feet + Vector3.UP * 1.5,point + Vector3.UP):
				best = distance
				bed = point
				reserved = key == "king"
	if bed == Vector3.INF: return ""
	if reserved:
		if use: live.say("Only the king may claim this bed")
		return "King's bed   •   Reserved"
	if use and _beside(live.world,bed) == null:
		live.say("No safe place beside this bed")
		return "Bed blocked"
	if _saved(live) == bed: return "Your bed   •   Respawn point"
	if use:
		live.state[CLAIM] = [bed.x,bed.y,bed.z]
		live.save()
		live.say("Respawn point set at the castle")
	return OS.get_keycode_string(Bindings.key("interact")) + "   Claim guest bed"

static func _saved(live) -> Vector3:
	var data = live.state.get(CLAIM)
	# Guest beds retain their original coordinate array. A house selection
	# points to its inventory receipt, never a second copy of the deed.
	if data is String and data.begins_with('estate/'):
		return live.estates.feet(live,data)
	if not data is Array or data.size() != 3: return Vector3.INF
	for value in data:
		if not (value is int or value is float) or not is_finite(value) or absf(value) > 2147483647:
			return Vector3.INF
	return Vector3(data[0],data[1],data[2])

static func spawn(live) -> Variant:
	var bed := _saved(live)
	if bed == Vector3.INF: return null
	if live.state.get(CLAIM) is String: return live.estates.spawn(live,bed)
	return _beside(live.world,bed)

static func _clear_column(world,cell:Vector3i) -> bool:
	var floor_id:int = world.get_block_world(cell.x,cell.y-1,cell.z)
	return floor_id > 0 and Blocks.is_solid(floor_id) \
		and world.get_block_world(cell.x,cell.y,cell.z) == Blocks.Id.AIR \
		and world.get_block_world(cell.x,cell.y+1,cell.z) == Blocks.Id.AIR

static func _beside(world,bed:Vector3) -> Variant:
	if bed.y < 1 or bed.y >= WorldGen.REGION_HEIGHT-1: return null
	var base := Vector3i(bed.floor())
	if not _clear_column(world,base): return null
	var space:PhysicsDirectSpaceState3D = world.player.get_world_3d().direct_space_state
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.shape = CapsuleShape3D.new()
	probe.shape.radius = .3
	probe.shape.height = FOOT * 2
	probe.exclude = [world.player.get_rid()]
	# Center the capsule within a single voxel column, never on the mattress.
	for side in [Vector3i.LEFT,Vector3i.RIGHT,Vector3i.FORWARD,Vector3i.BACK]:
		var cell:Vector3i = base + side
		if not _clear_column(world,cell): continue
		probe.transform.origin = Vector3(cell) + Vector3(.5,FOOT+.01,.5)
		if space.intersect_shape(probe,1).is_empty(): return probe.transform.origin
	return null
