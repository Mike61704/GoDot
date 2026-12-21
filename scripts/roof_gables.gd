extends RefCounted
## Decoration only. The roof panel owns its infills; nothing is written to the save.
const Timber = preload("res://scripts/bastion.gd")
const RoofEdge = preload("res://scripts/roof_edge.gd")
const SLATE := 598
const SLATE_CAP := 600
const CAPS := [SLATE_CAP,827,832,837,842]
static var meshes := {}

# Imported slate pitches along +X. The hollow procedural courses rise along -Z.
# Masonry slopes and the 716/717 ridges already have solid backing.
static func applies(id: int) -> bool:
	return id in CAPS or id in [SLATE, 710, 711, 824, 829, 834, 839]

static func _axis(id: int, yaw: float) -> Vector3i:
	return RoofEdge.axis(SLATE if id == SLATE_CAP else id, yaw)

static func _supported(world, cell: Vector3i, data: Array) -> bool:
	# Preserve legacy freestanding imported slate runs. A saved snap tag alone
	# cannot identify an overhang: the player may have built a wall underneath.
	if int(data[0]) == SLATE and not RoofEdge.extended(data): return true
	var floor_id: int = world.get_block_world(cell.x, cell.y - 1, cell.z)
	return floor_id >= 0 and Blocks.is_solid(floor_id)

# Compare pitch rather than material or raw yaw (a full turn is common in saves).
static func _joined(builder, next: Vector3i, id: int, along: Vector3i) -> bool:
	var data: Array = builder.records.get(str(next), [])
	if data.is_empty(): return false
	var other := int(data[0])
	if not applies(other) or (id == SLATE) != (other == SLATE): return false
	if (id in CAPS) != (other in CAPS): return false
	var axis := _axis(other, data[4])
	return (axis == along or (id in CAPS and axis == -along)) and _supported(builder.world, next, data)

static func sync(builder) -> void:
	for key in builder.pieces:
		var data: Array = builder.records[key]
		var id := int(data[0])
		if not applies(id): continue
		var panel: MeshInstance3D = builder.pieces[key]
		var cell := Vector3i(panel.position.floor())
		var along := _axis(id, data[4])
		var supported := _supported(builder.world, cell, data)
		for side: int in [-1, 1]:
			var next := cell + along * side
			var label := "GableFront" if side > 0 else "GableBack"
			var existing := panel.get_node_or_null(label)
			if not supported or _joined(builder, next, id, along):
				if existing: existing.free()
			elif not existing:
				var end := MeshInstance3D.new()
				end.name = label
				if id in CAPS: end.mesh = _peak(side, id == SLATE_CAP)
				elif id == SLATE: end.mesh = _mesh(side)
				else: end.mesh = _courses(side, 8 if id < 800 else 6)
				panel.add_child(end)

static func _peak(side: int, slate: bool) -> Mesh:
	var key := "peak:%s:%s" % [side,slate]
	if meshes.has(key): return meshes[key]
	var wood := Timber.new()
	var surface := wood.surface
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	if slate:
		# Imported slate has a straight 45-degree underside along local Z.
		surface.set_normal(Vector3.BACK * side)
		surface.set_color(Color("ac7d52").srgb_to_linear())
		for point in [Vector2(-.375,0),Vector2(0,.375),Vector2(.375,0)]:
			surface.add_vertex(Vector3(point.x,point.y,.46*side))
		wood.box(Vector3(0,.022,.47*side),Vector3(.68,.044,.04),"714125")
	else:
		# Match the two open steps underneath a six-course cap.
		wood.box(Vector3(.455*side,1./24,0),Vector3(.056,2./24,2./3),"b68554")
		wood.box(Vector3(.455*side,4./24,0),Vector3(.056,4./24,1./3),"986c46")
		wood.box(Vector3(.485*side,.009,0),Vector3(.012,.018,2./3),"714125")
		wood.box(Vector3(.485*side,.091,0),Vector3(.012,.018,1./3),"714125")
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = .9
	surface.set_material(mat)
	surface.index()
	meshes[key] = surface.commit()
	return meshes[key]

# Horizontal boards follow the actual stepped underside. The first course
# touches the floor, then each rises one step less half a step of backing.
static func _courses(side: int, rows: int) -> Mesh:
	var key := side * rows
	if meshes.has(key): return meshes[key]
	var wood := Timber.new()
	wood.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := 1.0 / rows
	var palette := ["a4774b", "b68554", "986c46", "ac7d52"]
	for i in range(1, rows):
		var high := (i - .5) * step
		var low := maxf(0, high - step)
		var width := 1.0 - i * step
		var pos := Vector3(side*.455, (high+low)*.5, (width-1)*.5)
		wood.box(pos, Vector3(.056, high-low, width), palette[i%4])
		wood.box(Vector3(side*.485,low+.009,pos.z),Vector3(.012,.018,width),"714125")
	wood.box(Vector3(side*.469,.375,-.46),Vector3(.058,.75,.075),"654027")
	wood.box(Vector3(side*.494,.047,-.46),Vector3(.011,.032,.032),"d7a469")
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = .9
	wood.surface.set_material(mat)
	wood.surface.index()
	meshes[key] = wood.surface.commit()
	return meshes[key]

# Local slate underside rises from (-.5, 0) to (.5, 1). Cut horizontal
# boards on that bias, with inset faces behind the sill and upright.
static func _mesh(side: int) -> Mesh:
	if meshes.has(side): return meshes[side]
	var wood := Timber.new()
	var surface := wood.surface
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var palette := ["ba7641", "ce8c50", "bf7c43", "d39556", "b57642"]
	for i in 5:
		var low := i * .2
		var high := low + .2
		var z := side * .446
		var a := Vector3(low - .5, low, z)
		var b := Vector3(.5, low, z)
		var c := Vector3(.5, high, z)
		var d := Vector3(high - .5, high, z)
		var color := Color(palette[i]).srgb_to_linear()
		surface.set_normal(Vector3.BACK * side)
		# Slight shade along the rebated lower edge of each plank.
		for point in [a,c,b] if side > 0 else [a,b,c]:
			surface.set_color(color if point == c else color.darkened(.24))
			surface.add_vertex(point)
		if i < 4:
			for point in [a,d,c] if side > 0 else [a,c,d]:
				surface.set_color(color.darkened(.24) if point == a else color)
				surface.add_vertex(point)
			wood.box(Vector3(high*.5, high, side*.448), Vector3(.99-high,.015,.012), "754528")
	wood.box(Vector3(.05,.043,side*.452), Vector3(.895,.08,.076), "754329")
	wood.box(Vector3(.45,.463,side*.455), Vector3(.092,.92,.08), "603821")
	wood.box(Vector3(.45,.065,side*.495), Vector3(.042,.042,.008), "d7a469")
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = .9
	surface.set_material(mat)
	surface.index()
	meshes[side] = surface.commit()
	return meshes[side]
