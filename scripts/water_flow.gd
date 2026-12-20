extends RefCounted
## Only edits and their advancing fronts wake water. Unmarked WATER is a
## permanent source; derived cells carry the remaining horizontal reach.
const I := Blocks.Id
const REACH := 7
const SIDES := [Vector3i.LEFT, Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.BACK]
const BUDGET := 96
var levels := {}
var pending := {}
var edges := {}
var elapsed := 0.0

# Revisit only disturbed border voxels when their neighbor streams in.
func _track_edge(pos: Vector3i) -> void:
	if (pos.x & 255) in [0, 255] or (pos.z & 255) in [0, 255]:
		edges[pos] = true

func region_ready(cell: Vector2i) -> void:
	for pos: Vector3i in edges:
		for side: Vector3i in SIDES:
			if _region(pos + side) == cell and _region(pos) != cell:
				pending[pos] = true
				pending[pos + side] = true

func edited(world: Node, pos: Vector3i, old_id: int, new_id: int) -> void:
	_track_edge(pos)
	if old_id == I.WATER or new_id == I.WATER:
		levels.erase(pos)
		_wake(pos)
		pending[pos] = true
	# Placing/removing a floor changes whether the cell above can spread.
	if world.get_block_world(pos.x, pos.y + 1, pos.z) == I.WATER:
		_wake(pos + Vector3i.UP)
	elif new_id == I.AIR:
		for side: Vector3i in SIDES:
			var q := pos + side
			if world.get_block_world(q.x, q.y, q.z) == I.WATER:
				pending[pos] = true
				break

func _wake(pos: Vector3i, world: Node = null) -> void:
	if pos.y > 0:
		pending[pos + Vector3i.DOWN] = true
	for side: Vector3i in SIDES:
		pending[pos + side] = true
	# A wave can refill a mined floor after the source's sides sampled air.
	# The source itself never changes level, so revisit its outlets directly.
	var above := pos + Vector3i.UP
	if world and not levels.has(above) and world.get_block_world(above.x, above.y, above.z) == I.WATER:
		for side: Vector3i in SIDES:
			pending[above + side] = true

func _supply(world: Node, pos: Vector3i) -> int:
	var above := pos + Vector3i.UP
	if world.get_block_world(above.x, above.y, above.z) == I.WATER:
		return levels.get(above, REACH)
	var best := -1
	for side: Vector3i in SIDES:
		var q := pos + side
		if world.get_block_world(q.x, q.y, q.z) != I.WATER:
			continue
		var floor_id: int = world.get_block_world(q.x, q.y - 1, q.z)
		if Blocks.is_solid(floor_id) or (floor_id == I.WATER and not levels.has(q)):
			best = maxi(best, int(levels.get(q, REACH)) - 1)
	return best

func advance(world: Node, dt: float) -> void:
	if pending.is_empty():
		return
	elapsed += dt
	if elapsed < 0.1:
		return
	elapsed = 0.0
	# Sample one wave before writing: queue order cannot teleport water.
	var batch: Array[Vector3i] = []
	for pos in pending:
		batch.append(pos)
		if batch.size() >= BUDGET:
			break
	var changes := {}
	for pos in batch:
		pending.erase(pos)
		var id: int = world.get_block_world(pos.x, pos.y, pos.z)
		if id != I.AIR and not levels.has(pos):
			continue
		var supply := _supply(world, pos)
		if supply != levels.get(pos, -1):
			changes[pos] = supply
	for pos: Vector3i in changes:
		_track_edge(pos)
		var supply: int = changes[pos]
		if supply < 0:
			levels.erase(pos)
			world._set_flow(pos, I.AIR)
		else:
			if not levels.has(pos):
				world._set_flow(pos, I.WATER)
			levels[pos] = supply
		_wake(pos, world)

# RegionIO reads exactly the lengths in its header. An optional trailer keeps
# provenance and pending edits with the same snapshot, including mid-wave saves.
# Each word holds a region-local voxel index and either reach or a wake marker.
const MAGIC := 0x31574c46 # FLW1
const WAKE := 8

func _region(pos: Vector3i) -> Vector2i:
	return Vector2i(pos.x >> 8, pos.z >> 8)

func _word(pos: Vector3i, value: int) -> int:
	return (value << 24) | ((pos.z & 255) << 16) | ((pos.x & 255) << 8) | pos.y

func save_region(path: String, cell: Vector2i, data: Dictionary) -> bool:
	var words := PackedInt32Array()
	for pos: Vector3i in levels:
		if _region(pos) == cell:
			words.append(_word(pos, levels[pos]))
	for pos: Vector3i in pending:
		if _region(pos) == cell and pos.y >= 0 and pos.y < WorldGen.REGION_HEIGHT:
			words.append(_word(pos, WAKE))
	for pos: Vector3i in edges:
		if _region(pos) == cell and not levels.has(pos) and not pending.has(pos):
			words.append(_word(pos, WAKE))
	if words.is_empty():
		return RegionIO.save_region(path, data) == OK
	var temp := path + ".flow.tmp"
	if RegionIO.save_region(temp, data) != OK:
		return false
	var file := FileAccess.open(temp, FileAccess.READ_WRITE)
	if not file:
		return false
	file.seek_end()
	file.store_buffer(words.to_byte_array())
	file.store_32(words.size())
	file.store_32(MAGIC)
	file.flush()
	if file.get_error() != OK:
		return false
	file.close()
	return DirAccess.rename_absolute(temp, path) == OK

func restore(path: String, cell: Vector2i, data: Dictionary) -> void:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		return
	file.seek_end(-8)
	var count := file.get_32()
	if file.get_32() != MAGIC or count > 2 * data.blocks.size():
		return
	file.seek(32)
	var end := RegionIO.HEADER_SIZE + file.get_32() + file.get_32()
	if end + count * 4 + 8 != file.get_length():
		return
	file.seek(end)
	for word in file.get_buffer(count * 4).to_int32_array():
		var pos := Vector3i(cell.x * 256 + ((word >> 8) & 255), word & 255,
			cell.y * 256 + ((word >> 16) & 255))
		_track_edge(pos)
		var value: int = word >> 24
		if value >= 0 and value <= REACH and data.blocks[word & 0xffffff] == I.WATER:
			levels[pos] = value
			_wake(pos)
		pending[pos] = true

func unload(cell: Vector2i) -> void:
	for table: Dictionary in [levels, pending, edges]:
		for pos: Vector3i in table.keys():
			if _region(pos) == cell:
				table.erase(pos)