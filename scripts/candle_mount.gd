extends RefCounted
## Keep the original candle mesh and flame pivots. Only the support changes.
const WALL := "sconce"
const TOP := "tabletop"
static var bracket: ArrayMesh

static func aim(world, cam: Camera3D, voxel: Dictionary) -> Dictionary:
	var decor = world._living.decor
	var first: Dictionary = world._dismantle.aim(decor, cam, voxel.get("dist", world.REACH))
	if first.is_empty():
		if voxel.is_empty() or voxel.dist < .02: return voxel
		var eye := cam.global_position
		var query := PhysicsRayQueryParameters3D.create(eye, eye - cam.global_basis.z * (voxel.dist - .015))
		query.exclude = [world.player.get_rid()]
		return voxel if cam.get_world_3d().direct_space_state.intersect_ray(query).is_empty() else {}
	if not first.has("key"): return {}
	var data: Array = decor.records[first.key]
	if int(data[0]) != 518 or absf(first.point.y - decor.box_for(data).end.y) > .001: return {}
	var cell := Vector3i(Vector3(data[1],data[2],data[3]).floor())
	if str(cell) != first.key: return {}
	return {"block":cell, "normal":Vector3i.UP, "dist":first.dist, "tabletop":true}

static func on_table(data: Array) -> bool:
	return int(data[0]) == 525 and data.size() > 5 and data[5] == TOP

static func has_table(decor, support: Vector3i) -> bool:
	var key := str(support)
	return decor.pieces.has(key) and int(decor.records[key][0]) == 518

static func wall_model(base: Mesh) -> Mesh:
	if bracket: return bracket
	# Append after the two animated flame surfaces, not before them.
	bracket = ArrayMesh.new()
	for i in base.get_surface_count():
		bracket.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,base.surface_get_arrays(i))
		bracket.surface_set_material(i,base.surface_get_material(i))
	var m := preload("res://scripts/bastion.gd").new()
	m.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	m.box(Vector3(0,-.04,0),Vector3(.48,.08,.46),"433435")
	m.box(Vector3(0,-.04,.23),Vector3(.49,.032,.016),"c6954c")
	m.box(Vector3(0,-.06,-.22),Vector3(.19,.59,.04),"554240")
	for i in 4:
		m.box(Vector3(0,-.12-i*.05,.05-i*.065),Vector3(.074,.065,.11),"846039")
	for y in [.17,-.3]:
		m.box(Vector3(0,y,-.19),Vector3(.045,.045,.025),"d49f54")
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.metallic = .25
	m.surface.set_material(mat)
	m.surface.index()
	m.surface.commit(bracket)
	return bracket
