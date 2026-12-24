extends RefCounted
## One lit surface per species; the same voxel baker used by small_life.
const Kit = preload("res://scripts/nature48.gd")
const U := Vector3.UP
const O := Vector3.ZERO
const X := Vector3.RIGHT
const Z := Vector3.BACK
var material: ShaderMaterial
var batches := {}
var counts := {}

func begin():
	counts.clear()

func draw(parent:Node3D, kind:String, pose:Transform3D, beat:float, capacity:int, rooted:=false):
	if not batches.has(kind):
		var node := MultiMeshInstance3D.new()
		node.name = kind
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _mesh(kind)
		mm.instance_count = capacity
		mm.visible_instance_count = 0
		node.multimesh = mm
		node.extra_cull_margin = .25
		parent.add_child(node)
		batches[kind] = mm
	var batch:MultiMesh = batches[kind]
	var i:int = counts.get(kind,0)
	if rooted:
		var bounds := batch.mesh.get_aabb().size
		pose.basis.y /= bounds.y
		var fit := .94/(Vector2(bounds.x,bounds.z).length()+.16)
		pose.basis.x *= fit
		pose.basis.z *= fit
	else:
		pose.origin -= pose.basis.y*batch.mesh.get_aabb().size.y*.5
	batch.set_instance_transform(i,pose)
	batch.set_instance_custom_data(i,Color(sin(beat),cos(beat),1 if rooted else 0,0))
	counts[kind] = i+1

func finish():
	for kind in batches:
		var mm:MultiMesh = batches[kind]
		var n:int = counts.get(kind,0)
		if mm.visible_instance_count != n: mm.visible_instance_count = n

# Compile once while the world boots, never on approaching a new coastline.
func _init(shared:ShaderMaterial = null):
	if shared:
		material = shared
		return
	material = ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode diffuse_lambert_wrap;
uniform float tide;
void vertex() {
	if (INSTANCE_CUSTOM.z > .5) {
		// Height-weighted current holds the lowest vertices on the bed.
		VERTEX.x += sin(tide + INSTANCE_CUSTOM.x*2.0 + VERTEX.y) * min(.078, VERTEX.y*.08);
	} else {
		// Fixed head, flexible tail; pectorals scull a quarter beat behind.
		VERTEX.x += INSTANCE_CUSTOM.x * max(0.0,VERTEX.z - .10) * .42;
		VERTEX.y += INSTANCE_CUSTOM.y * max(0.0,abs(VERTEX.x) - .11) * .38;
	}
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = .9;
}
"""
	material.shader = shader

func _mesh(kind:String) -> Mesh:
	var b := Kit.new()
	match kind:
		"RibbonGrass": _grass(b)
		"Kelp": _kelp(b)
		"SeaFan": _fan(b)
		"WaterViolet": _flowers(b)
		"Dace": _dace(b)
		"Pike": _pike(b)
		"RoseBream": _bream(b)
		_: _perch(b)
	var mesh:Mesh = b.bake()
	mesh.surface_set_material(0,material)
	mesh.resource_name = kind
	return mesh

func _perch(b:Kit):
	# Burnished flanks, transverse bars and a stepped dorsal comb.
	b.box(O,3.8,4.5,8,"e69b27")
	b.box(U*2,3.7,1.4,7,"936728")
	b.box(-U*2,3.25,1.1,6.4,"ffe7a2")
	b.box(-Z*4.3,3.3,3.6,2,"f7be43")
	b.box(-Z*5.5-U*.72,2.6,1.1,1.1,"f28130")
	for i in 4:
		var h := 1.9-.32*i
		b.box(Vector3(0,2.4+h*.5,i*1.1-1.5),.63,h,1.12,"ed6628" if i%2 else "a33b1d")
	for s in [-1,1]:
		for i in 3:
			b.box(Vector3(s*1.9,1.02,i*2-1.2),.15,3-i*.3,.84,"593625")
		b.box(Vector3(s*1.72,.5,-4.15),.43,1.37,1.4,"fff4be")
		b.box(Vector3(s*1.96,.5,-4.25),.18,.84,.82,"191727")
		b.box(Vector3(s*2.6,-1,-.5),2.4,.55,2.6,"f66421",Basis(U,s*.47))
	b.box(Z*4.35,2.2,2.8,2,"dc781c")
	b.box(Z*5.5,1.1,2.2,1.9,"fa9733")
	for s in [-1,1]:
		b.box(Vector3(0,s*1.22,6.7),.78,1.7,3,"ff5713",Basis(X,-s*.51))
func _dace(b:Kit):
	# Silver dart, blue-black mantle and pale yellow fork.
	b.box(O,2.35,2.6,8.2,"8fcdec")
	b.box(U*1.3,2.25,.73,7.2,"205c89")
	b.box(-Z*4.4,1.9,1.9,2,"d6f8ff")
	b.box(U*1.94,.4,1.15,2.2,"4082ba",Basis(X,.56))
	b.box(Z*4.9,1.2,1.25,2.4,"70b7d0")
	for s in [-1,1]:
		b.box(Vector3(s*1.19,.05,-.15),.15,.68,7.5,"fffde3")
		b.box(Vector3(s*.96,.27,-4.46),.26,.86,.88,"0b173e")
		b.box(Vector3(s*1.8,-.81,-.35),1.44,.34,1.99,"83e5fa",Basis(U,s*.5))
		b.box(Vector3(0,s*.93,6.65),.49,1.04,2.77,"ffd847",Basis(X,-s*.65))

func _pike(b:Kit):
	# Olive ambush hunter: low duckbill, rear-set dorsal and ivory flecks.
	b.box(O,2.36,2.4,9,"719447")
	b.box(-U*1.08,2.05,.67,8.7,"f5dda4")
	b.box(U*1.1,2.29,.64,8,"34594a")
	b.box(Vector3(0,-.15,-5),2.07,1.9,2,"81a34f")
	b.box(Vector3(0,-.27,-6.28),1.8,.72,2.24,"beac55")
	b.box(Vector3(0,-.91,-6.59),1.73,.44,2.2,"f8eaba")
	b.box(Vector3(0,1.62,3.19),.6,1.28,2.46,"aabb47",Basis(X,.41))
	b.box(Z*4.99,1.54,1.41,1.95,"4f6a42")
	for s in [-1,1]:
		for i in 5:
			b.box(Vector3(s*1.2,.49-.78*(i%2),i*1.3-2.48),.11,.52,.72,"ffe389")
		b.box(Vector3(s*1.07,.43,-5.18),.27,.84,.93,"ffd22e")
		b.box(Vector3(s*1.24,.43,-5.29),.11,.48,.5,"191827")
		b.box(Vector3(s*1.87,-.73,-2.67),1.84,.41,1.7,"d9aa43",Basis(U,s*.59))
		b.box(Vector3(0,s*.89,6.36),.57,1.36,2.29,"d79030",Basis(X,-s*.63))

func _bream(b:Kit):
	# High rose-coloured back, pearl scale chevrons and a broad fan tail.
	b.box(O,3.7,5.38,7.7,"dc423d")
	b.box(U*2.61,3.19,1.5,5.8,"b32e55")
	b.box(U*3.64,.73,1.61,4.2,"f85a48",Basis(X,.3))
	b.box(-U*2.46,3.2,1.73,5.99,"ffb56a")
	b.box(-Z*4,3.3,3.66,2.16,"f27549")
	b.box(Vector3(0,-.52,-5.22),2.31,1.2,1.4,"ffd479")
	b.box(Z*4.2,2.15,3.4,2.74,"e68545")
	b.box(Z*5.99,1.1,4.77,2.24,"f44a50")
	b.box(Z*7.31,.84,5.77,1.14,"ffc069")
	for s in [-1,1]:
		for i in 3:
			b.box(Vector3(s*1.86,.17+i%2,2.57-i*1.21),.11,1.32,.68,"ffe6c1")
		b.box(Vector3(s*1.68,.68,-4.08),.41,1.36,1.43,"ffd973")
		b.box(Vector3(s*1.91,.68,-4.18),.19,.91,.84,"241426")
		b.box(Vector3(s*2.64,-1.54,-.76),2.53,.52,3,"ffab4b",Basis(U,s*.68))
		b.box(Vector3(s*.81,-3.44,.85),.58,2.22,1.3,"ce3758",Basis(X,-.67))
func _grass(b:Kit):
	for i in 8:
		var dir := b.radial(i*2.4)
		var a:Vector3 = dir*1.7
		var joint:Vector3 = a+dir*1.2+U*(3+i%4)
		b.rod(a,joint,1.38,"178760" if i%2 else "2c8045",.67)
		b.rod(joint,joint+dir*(1+i%3)+U*(3+i%5),1.12,"9ecf3f" if i%2 else "53c069",.49)

func _kelp(b:Kit):
	var a := O
	for i in 8:
		var d := b.radial(i*2.87)
		var end := Vector3(sin(i*1.8)*1.12,(i+1)*4,0)
		b.rod(a,end,.89,"568329")
		b.leaf(a+U,i*2.87,4.56,4.83,2.39,"7fba28" if i%2 else "49a539")
		if i%2:
			b.box(a+d*1.24+U*1.96,1.56,1.88,1.49,"e7b532")
		a = end
	b.leaf(a,1.6,2.52,5.63,2.21,"d3de49")

func _fan(b:Kit):
	b.box(U*1.6,2.94,3.2,2.39,"993748")
	for i in 5:
		var branch := Vector3((i-2)*2.54,5+i%3,(i%2)*3-1.5)
		var tip := branch+U*(3+i%3)
		b.rod(U*2,branch,1.16,"cd3751")
		b.rod(branch,tip,1.08,"fa6755")
		b.box(tip,1.35,1.81,1.42,"ffbe73")
		var bud := branch+Vector3(1.15,1.85,1.89)
		b.rod(branch,bud,.8,"f66642")
		b.box(bud,1.1,1.27,1.16,"ffcb96")

func _flowers(b:Kit):
	for i in 6: b.leaf(O,i*1.05,5,3+i%3,2.9,"19b584" if i%2 else "208766")
	for i in 3:
		var tip := b.radial(i*2.1)*3+U*(9+i*2)
		b.rod(O,tip,.71,"3cb573")
		for j in 4:
			b.box(tip+b.radial(j*PI*.5)*1.3,1.61,2.33,1.6,"d76cff" if j%2 else "f193ff")
		b.box(tip+U,1.44,1.42,1.44,"ffdf69")
