extends RefCounted
## Bed runs along X. The axle flanges sit on y=0; ore is scenery, not saved inventory.
const Builder = preload("res://scripts/bastion.gd")
const IRON := "414452"
const EDGE := "87919b"
const OAK := ["87502d", "ae6c37", "9a572a"]
static var _models := {}

static func mesh(loaded: bool = false) -> Mesh:
	if _models.has(loaded): return _models[loaded]
	var b := Builder.new()
	b.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1, 1]:
		var x: float = side * .274
		b.box(Vector3(x,.142,0),Vector3(.084,.084,.76),IRON)
		b.box(Vector3(x,.204,0),Vector3(.135,.102,.53),"513528")
		for face in [-1,1]:
			var z: float = face * .34
			# Stepped tyre, recessed web, brass axle bushing and square pin.
			for i in 5:
				var width: float = [.14,.232,.284,.232,.14][i]
				b.box(Vector3(x,.142+(i-2)*.0568,z),Vector3(width,.0568,.084),"313341")
			b.box(Vector3(x,.142,face*.384),Vector3(.174,.174,.016),"626775")
			b.box(Vector3(x,.142,face*.398),Vector3(.102,.102,.03),"b97b40")
			b.box(Vector3(x,.142,face*.418),Vector3(.054,.054,.026),EDGE)
	b.box(Vector3(0,.268,0),Vector3(.842,.076,.596),"613720")
	for i in 3:
		var y := .362 + .116*i
		var length := .812 + .046*i
		var depth := .59 + .04*i
		for side in [-1,1]:
			b.box(Vector3(0,y,side*(depth-.06)*.5),Vector3(length,.114,.06),OAK[i])
			b.box(Vector3(side*(length-.06)*.5,y,0),Vector3(.06,.114,depth-.12),OAK[(i+1)%3])
			# Short streaks follow the grain rather than repeating a tiled texture.
			var knot: float = [-.17,.09,-.03][i] * side
			b.box(Vector3(knot,y+.021,side*depth*.5),Vector3(.13,.014,.006),"794124")
			b.box(Vector3(-knot,y-.024,side*depth*.5),Vector3(.087,.011,.006),"c78449")
			for end in [-1,1]:
				b.box(Vector3(end*length*.5,y,side*.216),Vector3(.04,.117,.055),IRON)
				b.box(Vector3(end*(length*.5+.022),y,side*.216),Vector3(.012,.023,.023),EDGE)
				b.box(Vector3(end*.319,y,side*depth*.5),Vector3(.078,.117,.045),IRON)
				b.box(Vector3(end*.319,y,side*(depth*.5+.026)),Vector3(.029,.029,.016),EDGE)
	for side in [-1,1]:
		b.box(Vector3(0,.673,side*.311),Vector3(.954,.058,.086),IRON)
		b.box(Vector3(side*.434,.673,0),Vector3(.086,.058,.622),IRON)
		b.box(Vector3(0,.705,side*.339),Vector3(.954,.012,.026),EDGE)
		b.box(Vector3(side*.47,.705,0),Vector3(.014,.012,.652),EDGE)
		b.box(Vector3(side*.444,.385,0),Vector3(.07,.106,.16),IRON)
		b.box(Vector3(side*.48,.385,0),Vector3(.029,.046,.084),EDGE)
	if loaded:
		b.box(Vector3(0,.46,0),Vector3(.69,.31,.45),"252431")
		for i in 5:
			for j in 3:
				var at := Vector3((i-2)*.134,.655+.035*sin(4*i+j),(j-1)*.149)
				at.y += .14-.046*(abs(i-2)+abs(j-1))
				b.box(at,Vector3(.145,.17,.158),["474353","292838","5b565d"][(i+j)%3],.19*sin(i+j))
				if (i+j)%3 == 1:
					b.box(at+Vector3(.023,.087,.021),Vector3(.08,.032,.06),"d58a48")
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = .78
	b.surface.set_material(mat)
	b.surface.index()
	_models[loaded] = b.surface.commit()
	return _models[loaded]
