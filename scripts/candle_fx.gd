extends RefCounted
## Local centres of the existing flames, after each catalog's pivot and scale.
## Per-instance surface overrides keep the inventory, ghost and collisions intact.
const CENTRES := {
	525: [Vector3(-.09375,.31875,.03125), Vector3(0,.475,-.0625), Vector3(.09375,.25625,.0625)],
	934: [Vector3(0,1.1975,0)],
	935: [Vector3(-.3,.9125,0), Vector3(0,1.0875,0), Vector3(.3,.9125,0)],
	980: [Vector3(-.5,1.1875,.00075)],
	1110: [Vector3(-.5625,1.0875,.15625), Vector3(.5625,1.0875,.15625)],
	1117: [Vector3(-.3125,.7125,.125), Vector3(.3125,.7125,.125)],
	1135: [Vector3(-.25,.525,.3125), Vector3(.25,.65,.3125)],
	1144: [Vector3(0,.4625,.703125), Vector3(.713292,.4625,.184888), Vector3(.440839,.4625,-.653638),
		Vector3(-.440839,.4625,-.653638), Vector3(-.713292,.4625,.184888)],
	1149: [Vector3(-.4375,.797317,-.381562), Vector3(.4375,.797317,-.381562)],
	1156: [Vector3(.625,1.2125,-.3125)],
}
static var _materials := {}

static func mount(item: MeshInstance3D, id: int) -> void:
	if id not in CENTRES and id != 992 and id != 1115: return
	if not item or not item.mesh: return
	if not _materials.has(id):
		var centres := PackedVector3Array(CENTRES.get(id, []))
		# Mirror the staggered votive rows in interiors47 and adventure49.
		if id == 992:
			for i in 3:
				for x in [-6, -2, 2, 6]:
					centres.append(Vector3(x, 5.75+i*3+(x+i+8)%3, 4-i*4)/20.0)
		if id == 1115:
			for i in 4:
				for j in 5:
					centres.append(Vector3(j*3-6, 5.4+i*3+(j*3+i)%4, 6-i*4)/16.0)
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://scripts/candle.gdshader")
		mat.set_shader_parameter("count", centres.size())
		centres.resize(20)
		mat.set_shader_parameter("centres", centres)
		mat.set_shader_parameter("diamond", id >= 1100)
		_materials[id] = mat
	if id == 525:
		# fittings.py exports ember and tip separately from brass, wax and wick.
		item.set_surface_override_material(4, _materials[id])
		item.set_surface_override_material(5, _materials[id])
	else:
		item.set_surface_override_material(0, _materials[id])
