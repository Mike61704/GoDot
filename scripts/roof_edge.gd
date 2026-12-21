extends RefCounted
## Straight roof runs only. Imported panels pitch along X; procedural ones along Z.
const PANELS := [598, 599, 710, 711, 824, 829, 834, 839, 1208, 1218, 1228, 1238, 1248, 1258, 1268, 1278]
const TAG := "roof_edge"

static func extended(data: Array) -> bool:
	return data.size() > 5 and data[5] == TAG and int(data[0]) in PANELS

static func axis(id: int, yaw: float) -> Vector3i:
	var along := Vector3.BACK if id in [598, 599] else Vector3.RIGHT
	return Vector3i((Basis(Vector3.UP, yaw) * along).round())

# Clip the real mesh hit to the voxel ray. Dismantle also sees non-solid furnishings.
static func aim(world, cam: Camera3D, id: int, voxel: Dictionary) -> Dictionary:
	if id not in PANELS or not world._living: return voxel
	var decor = world._living.decor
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
	if not panel.is_ancestor_of(hit.collider): return {}
	var along := axis(id, data[4])
	var offset := Vector3(along).dot(hit.position - panel.global_position)
	# Include a narrow strip of the top and underside when aiming obliquely.
	if absf(offset) < .32: return {}
	return {"block": Vector3i(panel.position.floor()), "normal": along if offset > 0 else -along,
		"dist": eye.distance_to(hit.position), "roof_edge": true}

static func plan(decor, id: int, cell: Vector3i, face: Vector3i) -> Array:
	var key := str(cell - face)
	if id not in PANELS or not decor.pieces.has(key): return []
	var data: Array = decor.records[key]
	if int(data[0]) != id or axis(id, data[4]).abs() != face.abs(): return []
	return [id, cell.x + .5, cell.y, cell.z + .5, data[4], TAG]
