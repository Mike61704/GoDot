extends RefCounted

const Beds = preload("res://scripts/royal_beds.gd")
const CLAIM := "home_spawn"
const ANCHORS := [516, 940, 1152, 945, 507, 615]
const B = Blocks.Id

# The furniture key identifies the placement cell, not the mesh's pivot.
static func _anchor(live, key: String) -> Vector3i:
	var record = live.decor.records.get(key)
	if not record is Array or record.size() < 5: return Vector3i.ZERO
	for i in 5:
		if typeof(record[i]) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(record[i]) or absf(record[i]) > 16777215: return Vector3i.ZERO
	if int(record[0]) != record[0] or int(record[0]) not in ANCHORS: return Vector3i.ZERO
	var cell := Vector3i(floori(record[1]), roundi(record[2]), floori(record[3]))
	if cell.y < 1 or cell.y >= WorldGen.REGION_HEIGHT - 1 or str(cell) != key: return Vector3i.ZERO
	return cell

static func bind_home(live, key: String) -> bool:
	var base := _anchor(live, key)
	if base == Vector3i.ZERO or _beside(live, base) == null:
		live.say("Home not set: clear a safe space beside it")
		return false
	live.state[CLAIM] = [key, live.decor.records[key][0]]
	live.state.erase(Beds.CLAIM)
	live.save()
	live.say("Home set • Respawn here after death")
	return true

static func anchor(live) -> Vector3i:
	var claim = live.state.get(CLAIM)
	if not claim is Array or claim.size() != 2 or not claim[0] is String: return Vector3i.ZERO
	var base := _anchor(live, claim[0])
	if base == Vector3i.ZERO or typeof(claim[1]) not in [TYPE_INT,TYPE_FLOAT] or live.decor.records[claim[0]][0] != claim[1]: return Vector3i.ZERO
	return base

static func _safe(world, cell: Vector3i) -> bool:
	if not Beds._clear_column(world, cell): return false
	var floor_id: int = world.get_block_world(cell.x, cell.y-1, cell.z)
	# Molten pools appear on bare stone at these depths, even after remount.
	if floor_id == B.STONE and cell.y in [2,6,10]: return false
	if floor_id == B.GRAVEL: return false # Spike plates
	if floor_id == B.BRICK:
		var region: Dictionary = world.regions.get(Vector2i(cell.x >> 8, cell.z >> 8), {})
		if region.get("sites53", false):
			var plan := preload("res://scripts/deep_vault.gd").plan(world._living.gen, cell.x >> 8, cell.z >> 8, region.get("vault_version",1))
			if Vector3i(cell.x & 255,cell.y,cell.z & 255) in plan.get("traps",[]): return false
	return true

static func _beside(live, base: Vector3i) -> Variant:
	var world = live.world
	if not Beds._clear_column(world, base): return null
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.shape = world.player.get_node("CollisionShape3D").shape
	probe.exclude = [world.player.get_rid()]
	var space: PhysicsDirectSpaceState3D = world.player.get_world_3d().direct_space_state
	for side in [Vector3i.LEFT, Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.BACK]:
		var cell: Vector3i = base + side
		if not _safe(world, cell): continue
		probe.transform.origin = Vector3(cell) + Vector3(.5, Beds.FOOT+.01, .5)
		if space.intersect_shape(probe,1).is_empty(): return probe.transform.origin
	return null

static func spawn(live) -> Variant:
	var base := anchor(live)
	var world = live.world
	var target := base
	if base == Vector3i.ZERO and live.state.get(Beds.CLAIM) is String:
		var feet := Beds._saved(live)
		if feet.is_finite(): target = Vector3i(feet.floor())
	if target != Vector3i.ZERO and world.streaming and not _loaded(world, target):
		# Keep the resume transform at the fallback, never inside the bed.
		world._home_target = target
		_hold(world)
		return null
	var pos: Variant
	if base == Vector3i.ZERO:
		pos = Beds.spawn(live)
	else:
		live.decor.stream(Vector3(base))
		pos = _beside(live, base)
	if pos == null and world is WorldRoot and world.streaming:
		var origin: Vector3 = live.origin
		if not world.regions.has(Vector2i(floori(origin.x)>>8, floori(origin.z)>>8)):
			_hold(world)
	return pos

static func _hold(world) -> void:
	world.player_held_by_stream = true
	world._hold_pinned = false
	world.player.set_physics_process(false)

static func _loaded(world, base: Vector3i) -> bool:
	for side in [Vector3i.ZERO, Vector3i.LEFT, Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.BACK]:
		var cell: Vector3i = base + side
		if world.load_radius == 0 and side != Vector3i.ZERO: continue
		if not world.regions.has(Vector2i(cell.x >> 8, cell.z >> 8)): return false
	return true

static func finish_stream(live) -> bool:
	var world = live.world
	var base: Vector3i = world._home_target
	if not _loaded(world, base): return false
	world._home_target = Vector3i.ZERO
	var pos = spawn(live)
	world.player.global_position = pos if pos != null else live.origin
	world._inventory.mark_dirty()
	world._inventory_save_if_dirty()
	return true
