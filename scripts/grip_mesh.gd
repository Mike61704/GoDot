extends RefCounted
## A single mesh per moving part. Chamfered leather pads have face tints
## so the glove stays legible in caves without a viewmodel light.

const HIDE := Color("985532")
const SEAM := Color("4b2a22")
const PAD := Color("c47a43")
const CLOTH := Color("315467")
var _st := SurfaceTool.new()


func glove() -> MeshInstance3D:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Shaft runs along Y. Palm on the right, fingertips curl back toward us.
	_pad(Vector3(.036, -.005, 0), Vector3(.049,.111,.094), HIDE, .009)
	_pad(Vector3(.019, -.012,.035), Vector3(.070,.088,.036), SEAM)
	for i in 4:
		var y := .042 - i * .028
		var length := .089 - .005 * absf(i - 1)
		var shade := HIDE.lightened(.055 * (3-i))
		_pad(Vector3(.003,y,-.036), Vector3(length,.028,.034), shade)
		_pad(Vector3(-.034,y,0), Vector3(.033,.027,.071), shade)
		_pad(Vector3(-.022,y,.031), Vector3(.046,.026,.031), PAD.darkened(.065*i))
	# Opposing thumb crosses the index finger, with a separate bent tip.
	_pad(Vector3(.022,.022,.050), Vector3(.078,.038,.038), HIDE, .007, -.56)
	_pad(Vector3(-.010,.038,.050), Vector3(.044,.035,.037), PAD, .007, .1)
	return _finish("Glove")


func sleeve() -> MeshInstance3D:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Local Z runs from wrist to elbow. The cuff shares the sleeve's axis.
	_pad(Vector3(0,0,.195), Vector3(.119,.117,.220), CLOTH, .014)
	_pad(Vector3(0,0,.031), Vector3(.094,.093,.070), SEAM, .009)
	_pad(Vector3(0,0,.042), Vector3(.105,.104,.040), HIDE, .006)
	_pad(Vector3(0,0,.080), Vector3(.127,.125,.028), Color("527584"))
	_pad(Vector3(-.052,.006,.042), Vector3(.011,.036,.027), Color("e3ae58"), .003)
	return _finish("Forearm")


func _finish(label: String) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_st.set_material(mat)
	_st.index()
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = _st.commit()
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part


func _pad(center: Vector3, size: Vector3, tint: Color, bevel := .004, roll := 0.0) -> void:
	var h := size * .5
	var r := Basis(Vector3.BACK, roll)
	var prev: Array[Vector3] = []
	for layer in 4:
		var inset := bevel * .65 if layer == 0 or layer == 3 else 0.0
		var x := h.x - inset
		var y := h.y - inset
		var b := bevel - inset
		var z: float = [-h.z, -h.z + bevel, h.z - bevel, h.z][layer]
		var ring: Array[Vector3] = []
		for p in [Vector2(x-b,y),Vector2(-x+b,y),Vector2(-x,y-b),Vector2(-x,-y+b),
				Vector2(-x+b,-y),Vector2(x-b,-y),Vector2(x,-y+b),Vector2(x,y-b)]:
			ring.append(center + r * Vector3(p.x,p.y,z))
		for i in 8:
			var j := (i+1)%8
			if not prev.is_empty():
				_tri(prev[i],prev[j],ring[j],tint)
				_tri(prev[i],ring[j],ring[i],tint)
			if layer == 0:
				_tri(center + Vector3.BACK*z,ring[j],ring[i],tint)
			elif layer == 3:
				_tri(center + Vector3.BACK*z,ring[i],ring[j],tint)
		prev = ring


func _tri(a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	var normal := (b-a).cross(c-a).normalized()
	var light := normal.dot(Vector3(-.5,.8,.35).normalized())
	_st.set_color(Color(tint.srgb_to_linear() * (.76 + .46 * light), 1.0))
	_st.add_vertex(a)
	_st.add_vertex(c)
	_st.add_vertex(b)
