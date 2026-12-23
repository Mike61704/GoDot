extends RefCounted
## Reuse the garden props' lit voxel baker. Each animal costs three surfaces.
const Kit = preload("res://scripts/nature48.gd")
var meshes := {}

func make(kind:String) -> MeshInstance3D:
	if not meshes.has(kind):
		var body := Kit.new()
		var wing := Kit.new()
		match kind:
			"Songbird": _robin(body,wing)
			"Bee": _bee(body,wing)
			_: _butterfly(body,wing,"00cfff" if kind=="ButterflyBlue" else "ff5d0b")
		meshes[kind] = [body.bake(),wing.bake()]
	var animal := MeshInstance3D.new()
	animal.mesh = meshes[kind][0]
	animal.name = kind
	animal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for side in [-1,1]:
		var pivot := Node3D.new()
		pivot.position.y = animal.mesh.get_aabb().size.y*.55
		animal.add_child(pivot)
		var feather := MeshInstance3D.new()
		feather.mesh = meshes[kind][1]
		feather.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var size := feather.mesh.get_aabb().size
		feather.position = Vector3(side*size.x*.5,-size.y*.5,0)
		feather.scale.x = side
		pivot.add_child(feather)
	return animal

func _robin(b,w):
	b.box(Vector3.ZERO,4,3.6,7,"604232")
	b.box(Vector3(0,-1.4,-.5),3.4,1.7,5,"efc993")
	b.box(Vector3(0,1.3,-3),3.6,3.8,3.2,"45322b")
	b.box(Vector3(0,-.35,-3.6),3.7,3,2.5,"eb6824")
	b.box(Vector3(0,1.1,-5),1.4,.85,2,"e69933")
	for s in [-1,1]:
		b.box(Vector3(s*1.8,1.8,-3.65),.35,.9,.9,"130d11")
		b.box(Vector3(s*1,.4,4.8),1.8,.7,5,"382834")
	w.box(Vector3(3,0,0),6,.88,4.8,"754732")
	w.box(Vector3(4,.15,-1.25),5,.82,.9,"d79959")
	for i in 4:
		w.box(Vector3(7+i,-i*.16,i*.84),1.15,.68,4-i*.52,"342737" if i%2 else "513836")

func _bee(b,w):
	b.box(Vector3.ZERO,1.15,1.1,2.2,"ffb810")
	for z in [-1.0,-.12,.72]: b.box(Vector3(0,0,z),1.2,1.15,.36,"341f20")
	for side in [-1,1]: b.box(Vector3(side*.47,.15,-1.15),.36,.42,.35,"120e14")
	w.box(Vector3.ZERO,1.28,.12,1.02,"cafbff")
	w.box(Vector3(1,0,.25),.84,.12,.76,"ffffff")

func _butterfly(b,w,hue:String):
	b.box(Vector3.ZERO,.46,.55,2.35,"25172e")
	for side in [-1,1]: b.rod(Vector3.FORWARD, Vector3(side*.62,.65,-1.8),.13,"361627")
	for row in [[1.67,-.74,3.34,1.96],[1.22,1.06,2.42,1.44]]:
		var p := Vector3(row[0],0,row[1])
		w.box(p,row[2],.14,row[3],"29162e")
		w.box(p,row[2]-.65,.18,row[3]-.54,hue)
		w.box(p+Vector3(.48,0,.13),.46,.21,.49,"fff48a")
	w.box(Vector3(2.85,0,-1.25),.45,.22,.46,"ffffff")

# A low, weathered hollow stump with exposed amber comb, not a crafted skep.
func nest() -> Mesh:
	if not meshes.has("nest"):
		var b := Kit.new()
		for i in 9:
			var angle := i*TAU/9
			var h := 3.0 if i in [0,1,8] else 9.0+sin(i*4)*1.4
			b.box(b.radial(angle)*5+Vector3.UP*h*.5,4,h,2.1,"67402c" if i%2 else "503021",Basis(Vector3.UP,angle))
		for i in 8:
			var width := 9.0-.28*(i-3)*(i-3)
			b.box(Vector3(0,2+i,1),width,1.15,width,"efa52f" if i%2 else "c77323",Basis(Vector3.UP,i*.22))
		b.box(Vector3(0,4.6,5.4),2.4,1.4,1.7,"3a211e")
		meshes.nest = b.bake()
	return meshes.nest
