extends RefCounted
## Straight roof runs only. Imported panels pitch along X; procedural ones along Z.
const PANELS := [598, 599, 710, 711, 824, 829, 834, 839, 1208, 1218, 1228, 1238, 1248, 1258, 1268, 1278]
const TAG := "roof_edge"
const SNAP := &"roof_snap_preview"

static func extended(data: Array) -> bool:
	return data.size() > 5 and data[5] == TAG and int(data[0]) in PANELS

static func axis(id: int, yaw: float) -> Vector3i:
	var along := Vector3.BACK if id in [598, 599] else Vector3.RIGHT
	return Vector3i((Basis(Vector3.UP, yaw) * along).round())

# Clip the real mesh hit to the voxel ray. Dismantle also sees non-solid furnishings.
static func aim(world, cam: Camera3D, id: int, voxel: Dictionary) -> Dictionary:
	if id not in PANELS or not world._living: return voxel
	var decor = world._living.decor
	var previous: Dictionary = decor.get_meta(SNAP, {})
	if not previous.is_empty(): decor.remove_meta(SNAP)
	var limit: float = voxel.get("dist", world.REACH)
	var first: Dictionary = world._dismantle.aim(decor, cam, limit)
	if first.is_empty(): return voxel
	if not first.has("key"): return {}
	var data: Array = decor.records[first.key]
	if int(data[0]) != id: return {}
	var eye := cam.global_position
	var ray := PhysicsRayQueryParameters3D.create(eye, eye - cam.global_basis.z * limit)
	ray.exclude = [world.player.get_rid()]
	var hit := cam.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty(): return voxel
	var panel: MeshInstance3D = decor.pieces[first.key]
	if not panel.is_ancestor_of(hit.collider):
		# A neighboring slope's empty upper corner may win the box test.
		# Trust only a real triangle on another mounted panel of this type.
		var actual := hit.collider.get_parent() as MeshInstance3D
		if not actual: return {}
		var key := str(Vector3i(actual.position.floor()))
		if decor.pieces.get(key) != actual or int(decor.records[key][0]) != id: return {}
		panel = actual
		data = decor.records[key]
	var along := axis(id, data[4])
	var offset := Vector3(along).dot(hit.position - panel.global_position)
	var cell := Vector3i(panel.position.floor())
	var face := along if offset > 0 else -along
	# Give the open end more room, but never redirect a seam to the far side.
	if absf(offset) < .125:
		if absf(offset) < .06 or not decor.records.has(str(cell - face)) or decor.records.has(str(cell + face)): return {}
	var distance := eye.distance_to(hit.position)
	# A run over a wall stands on the floor, not on its neighbor. Use the
	# ordinary rotatable placement path; keep the actual hit for actor checks.
	var floor_cell := cell + face + Vector3i.DOWN
	var ground: int = world.get_block_world(floor_cell.x, floor_cell.y, floor_cell.z)
	if ground >= 0 and Blocks.is_solid(ground):
		# The source yaw already includes earlier turns. Cancel only the turns
		# present when this snap began, so new clicks still rotate the preview.
		if decor.current_id != id or decor.preview_cell != cell + face or previous.get("source") != cell:
			previous = {"source": cell, "turns": decor.turns}
		decor.set_meta(SNAP, previous)
		var initial_turns := int(previous.turns)
		var yaw := float(data[4]) - initial_turns * PI * .5
		if id in [598, 599]: yaw -= PI * .5
		return {"block": floor_cell, "normal": Vector3i.UP, "dist": distance,
			"roof_look": Vector3.FORWARD.rotated(Vector3.UP, yaw)}
	return {"block": cell, "normal": face, "dist": distance, "roof_edge": true}

static func plan(decor, id: int, cell: Vector3i, face: Vector3i) -> Array:
	var key := str(cell - face)
	if id not in PANELS or not decor.pieces.has(key): return []
	var data: Array = decor.records[key]
	if int(data[0]) != id or axis(id, data[4]).abs() != face.abs(): return []
	return [id, cell.x + .5, cell.y, cell.z + .5, data[4], TAG]
