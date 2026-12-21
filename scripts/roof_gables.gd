extends RefCounted
## Decoration only. The slate owns its infills; nothing is written to the save.
const Timber = preload("res://scripts/bastion.gd")
const RoofEdge = preload("res://scripts/roof_edge.gd")
const SLATE := 598
static var meshes := {}

static func sync(builder) -> void:
	for key in builder.pieces:
		if int(builder.records[key][0]) != SLATE or RoofEdge.extended(builder.records[key]): continue
		var panel: MeshInstance3D = builder.pieces[key]
		var cell := Vector3i(panel.position.floor())
		var along := Vector3i(panel.basis.z.round())
		for side: int in [-1, 1]:
			var neighbor: Array = builder.records.get(str(cell + along * side), [])
			var joined := not neighbor.is_empty() and not RoofEdge.extended(neighbor) and int(neighbor[0]) == SLATE and \
				cos(float(neighbor[4]) - panel.rotation.y) > .999
			var label := "GableFront" if side > 0 else "GableBack"
			var existing := panel.get_node_or_null(label)
			if joined:
				if existing: existing.free()
			elif not existing:
				var end := MeshInstance3D.new()
				end.name = label
				end.mesh = _mesh(side)
				panel.add_child(end)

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
