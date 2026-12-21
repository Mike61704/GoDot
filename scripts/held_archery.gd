extends "res://scripts/grip_mesh.gd"
## Hand-local dimensions in mm while building. Each rigid assembly is one
## vertex-tinted mesh, using the glove's finish (including in dark interiors).
const YEW := Color("af5930")
const SAP := Color("eaa960")
const HORN := Color("39232a")
const STEEL := Color("556079")
const EDGE := Color("a6bece")
const BRASS := Color("e7ac46")
const CORD := Color("ffedbb")
const WRAP := Color("842d29")
var _cross: bool
var _arrow: MeshInstance3D
var _strings: Array[MeshInstance3D] = []
var _limbs: Array[MeshInstance3D] = []
var _tips: Array[Vector3] = []


func _block(x: float, y: float, z: float, w: float, h: float, d: float, tint: Color) -> void:
	_pad(Vector3(x,y,z)*.001, Vector3(w,h,d)*.001, tint, .0007)


func mount(crossbow: bool) -> Node3D:
	_cross = crossbow
	var rig := Node3D.new()
	rig.name = "ToolMount"
	var socket := Marker3D.new()
	socket.name = "Grip"
	rig.add_child(socket)
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_block(0,0,0,37,161,38,HORN)
	for i in range(-4,5):
		_block(0,i*15,0,42,13,43,WRAP if absi(i)<4 else BRASS)
	if _cross:
		_stock()
	else:
		_block(-19,73,0,32,8,38,BRASS)
		_block(0,87,0,34,42,39,YEW)
		_block(0,95,0,39,11,43,STEEL)
	rig.add_child(_finish("Stock" if _cross else "Riser"))
	for side in [-1,1]:
		var limb := _limb(side)
		limb.position = Vector3(side*.02,.112,-.267) if _cross else Vector3(0,side*.082,0)
		rig.add_child(limb)
		_limbs.append(limb)
		_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_block(0,500,0,4,1000,4,CORD)
		_block(0,35,0,6,70,6,WRAP)
		var strand := _finish("StringA" if side<0 else "StringB")
		rig.add_child(strand)
		_strings.append(strand)
	_arrow = projectile()
	rig.add_child(_arrow)
	return rig


func _stock() -> void:
	# Walnut tiller, split bolt track, steel bow socket and cheek piece.
	_block(0,83,-84,56,41,423,YEW)
	_block(0,71,86,60,62,112,HORN)
	_block(0,69,145,64,67,12,BRASS)
	_block(0,69,152,56,59,8,HORN)
	_block(0,69,157,26,26,4,STEEL)
	_block(0,69,160,12,12,4,BRASS)
	_block(0,104,-83,21,4,414,HORN)
	for side in [-1,1]:
		_block(side*19,106,-85,13,9,411,SAP)
		_block(side*32,83,-4,10,50,81,STEEL)
		_block(side*23,113,76,12,27,19,STEEL)
		for z in [-29,22]:
			_block(side*38,88,z,6,13,13,BRASS)
		_block(side*22,87,-319,9,11,75,STEEL)
	_block(0,87,-355,52,11,11,EDGE)
	_block(0,84,-267,87,40,48,STEEL)
	for z in [-286,-248,-130,43]:
		_block(0,81,z,64,46,9,BRASS)
	_block(0,39,-76,10,52,11,STEEL)
	_block(0,15,-63,10,10,32,EDGE)


func _limb(side: int) -> MeshInstance3D:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Stepped recurves. The pale back follows the darker heartwood belly.
	var depths := [0,0,2,5,10,17,26,37,50,65,82,100,117,129,134,132,126]
	var step := 18 if _cross else 20
	for i in depths.size():
		var u: int = side * i * step
		var z: float = depths[i] * (.66 if _cross else 1.0)
		var width := 34-i
		var tint := YEW if i%3 else YEW.lightened(.08)
		if i in [1,11,15]:
			tint = BRASS
		elif i in [0,2,10,12,14,16]:
			tint = STEEL if _cross else HORN
		if _cross:
			_block(u,0,z,step+1,width,28,tint)
			_block(u,0,z-12,step+1,width+2,6,EDGE)
		else:
			_block(0,u,z,width,step+1,33,tint)
			_block(0,u,z-12,width+2,step+1,10,SAP)
		if i == depths.size()-1:
			_tips.append((Vector3(u,0,z) if _cross else Vector3(0,u,z))*.001)
	return _finish("Limb")


func projectile() -> MeshInstance3D:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var length := 407 if _cross else 365
	_block(0,0,-length*.5,12,12,length,SAP)
	_block(0,0,-9,15,15,17,BRASS)
	for i in 6:
		var span := 41-i*5
		_block(0,0,-length-i*8,span,10,9,EDGE if i%2 else STEEL)
		_block(0,0,-length-i*8,10,span*.58,9,STEEL)
		var vane := 20+mini(i,4-i)*7
		var tint := CORD if i in [1,2] else Color("bd3026")
		_block(0,0,-26-i*10,vane,4,11,tint)
		_block(0,vane*.25,-26-i*10,4,vane*.5,11,tint)
	return _finish("Arrow")


func set_draw(loaded: bool, charge: float) -> void:
	var t := clampf(charge,0,1) if loaded else 0.0
	_arrow.visible = loaded
	_arrow.position = Vector3(0,.112,lerpf(-.184,.056,t)) if _cross else Vector3(-.026 if loaded else 0.0,.085,lerpf(.126,.285,t))
	for i in 2:
		var bend := (2*i-1)*t*.14
		var limb := _limbs[i]
		limb.rotation = Vector3(0,-bend,0) if _cross else Vector3(bend,0,0)
		var end := limb.transform * _tips[i]
		var span := end - _arrow.position
		var axis := span.normalized()
		var side := axis.cross(Vector3.BACK).normalized()
		_strings[i].transform = Transform3D(Basis(side,span,side.cross(axis)),_arrow.position)
