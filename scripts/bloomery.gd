extends RefCounted
## Cold shaft furnace. Work in furnace_fx's 32nds; +Z faces the smith.
const STONE := ["817976", "9a8e80", "726e6d", "8e867e", "a3998a", "857e79", "93887b"]
const IRON := "32313a"
const EDGE := "595964"
const BRASS := "d29a54"
var _baker := preload("res://scripts/bastion.gd").new()

func _block(x: float, y: float, z: float, w: float, h: float, d: float, color: String) -> void:
	_baker.box(Vector3(x,y,z)/32.0, Vector3(w,h,d)/32.0, color)

func build() -> Mesh:
	_baker.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Dark backing mortar stops daylight leaking through the masonry joints.
	_block(0, 10, -2, 22, 20, 18, "494044")
	_block(0, 3, 9, 22, 6, 6, "494044")
	_block(0, 12, 7, 14, 12, 2, "1b171c")
	for row in 11:
		var r: float = [13,12,12,12,12,11,9,8,7,7,7][row]
		var y := row*4 + 2
		if row >= 5:
			_block(0, y, 0, 2*r-1, 4, 2*r-1, "463f43")
		var n := (3 if row < 7 else 2) + row%2
		for side in [-1,1]:
			for i in n:
				var stone: String = STONE[(row*3+i*5+side+7)%7]
				var u := (2.0*i+1)/n-1
				_block(side*(r-1.5), y, u*(r-3), 3, 3.86, (2*r-6)/n-.14, stone)
				if side == 1 and row in [1,2,3,4]: continue
				_block(u*r, y, side*(r-1.5), 2*r/n-.14, 3.86, 3, stone)
				# Small dressed edges and pits break up the flat stone faces.
				var mark := Color(stone)
				if (i+row)%3 != 0:
					_block(u*r-.8,y+1.35,side*r,2,.55,.12,mark.lightened(.12).to_html(false))
				if (i+row)%2 == 0:
					_block(u*r+1,y-.7,side*r,1,.8,.14,mark.darkened(.14).to_html(false))
	_firebox()
	_band(12, 20)
	_band(7, 33)
	# Hammered diamond clasp on the front of the upper strap.
	_block(0,33,7.6,3,3,.6,IRON)
	_block(0,33,8,1,3,.5,BRASS)
	_block(0,33,8,3,1,.5,BRASS)
	_block(0,33,8.3,1,1,.4,"7d492b")
	_band(7, 43)
	# Open, soot-lined crown.
	_block(0,44,0,12,.3,12,"211e23")
	for s in [-1,1]:
		_block(s*6.5,46,0,3,4,10,"665e5b")
		for i in 3:
			_block((i-1)*5.35,46,s*6.5,5.2,4,3,STONE[i+2])
	_bellows()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = .9
	_baker.surface.set_material(mat)
	_baker.surface.index()
	return _baker.surface.commit()

func _band(r: float, y: float) -> void:
	for s in [-1,1]:
		_block(0,y,s*r,2*r+1,2,1,IRON)
		_block(s*r,y,0,1,2,2*r-1,IRON)
		_block(0,y+.8,s*(r+.5),2*r+1,.36,.15,EDGE)
		_block(s*(r+.5),y+.8,0,.15,.36,2*r,EDGE)
		for t in [-1,1]:
			_block(t*(r-2),y,s*(r+.6),.8,.8,.5,BRASS)
			_block(s*(r+.6),y,t*(r-2),.5,.8,.8,BRASS)

func _firebox() -> void:
	_block(0,5,11,24,2,5,"665d57")
	_block(0,6.5,11,17,1,8,"454049")
	for i in 8:
		_block(i*1.6-5.6,7,11.6,1.55,.6,4,"30282b" if i%3 else "433636")
	for s in [-1,1]:
		for i in 3:
			_block(s*9.3,8+i*4,11,5.6,3.86,5,STONE[i+1])
		_block(s*7,14.5,12,3,3,3.7,"b49371")
		_block(s*5,16.5,12,4,3,4,"c0a380")
		_block(s*4.25,18.5,11,5,2,4,"786960")
	_block(0,18,12,5.8,4,4,"b9a082")
	_block(0,17.5,14,3,5,1.5,"e0bd89")
	_block(0,18,14.9,1,1,.5,IRON)
	for i in range(-2,3):
		_block(i*2.8,8.5,14.5,.65,3.8,.8,IRON)
	_block(0,8,14.8,14,.7,.7,EDGE)

func _bellows() -> void:
	# Oak boards, pleated hide, and an iron tuyere into the hearth.
	_block(13.5,10,-3,4,2.5,3,IRON)
	_block(15,10,-1,3,2.5,5,BRASS)
	for z in [0,8]:
		_block(15,4,z,3,8,2,"60402e")
		_block(15,1,z,4,2,3,IRON)
	for i in 5:
		var h := 2+i*1.4
		var z := i*2
		_block(15,9+h*.5,z,5,h,2,"713728")
		for j in 3:
			_block(15,9+h*(j+.5)/3,z,5.8,h*.18,2,"ad5430")
		_block(15,9.5+h,z,6,1.2,2,"c08a4d")
	_block(15,8.4,4,6,1.2,10,"956034")
	_block(15,17.5,11,2,1.5,6,"74452b")
	_block(15,17.5,13,5,1.7,1.7,"b78145")
	for x in [13,17]:
		_block(x,17.5,13,.7,2,2,IRON)
