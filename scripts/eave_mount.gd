extends RefCounted

const Roof = preload('res://scripts/architecture46.gd')
const IDS := [828,833,838,843,721]
const SIDE := 'wall_eave'
static var cache := {}

# Five-field records keep the original half-rise, floor-mounted mesh.
static func is_side(data:Array) -> bool:
	return int(data[0]) in IDS and data.size()>5 and data[5]==SIDE

static func model(id:int) -> Mesh:
	if cache.has(id): return cache[id]
	# The matching full-pitch course rises from local +Z to the wall at -Z.
	var m := Roof.new()
	var surface := m.build.surface
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	if id == 721: slate(m.build,1.0)
	else: m.roof(IDS.find(id),0)
	# Paired stepped rafters tie the outer courses back into pegged wall brackets.
	for x in [-7,7]:
		m.box(x,6,-10,3.5,12,4,Roof.BEAM)
		m.box(x,7,-5,3,3,6,Roof.OAK)
		m.box(x,6.25,-7.9,.65,.65,.3,Roof.PEG)
		for row in range(1,5):
			var bottom := maxi(0,4*row-6)
			var top:float = 3.5*(row+.5) if id==721 else 4*row-2
			m.box(x,bottom,10-4*row,3,top-bottom,4,Roof.OAK)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = .88
	surface.set_material(mat)
	surface.index()
	cache[id]=surface.commit()
	return cache[id]

# Match Slate Roof's four overlapping courses and straight quarter-block cuts.
# Keep the lip inside the placement cell even at the high (wall) end.
const SLATE := ['314358','526c83','3e5369','4a6076']
static func slate(builder, height:float) -> void:
	var cube:PackedVector3Array = builder.cube.get_faces()
	var surface:SurfaceTool = builder.surface
	for piece in range(-1,16):
		var backing := piece == -1
		var row := piece / 4
		var col := piece % 4
		var color:String = '62341b' if backing else SLATE[posmod(col-row,4)]
		var points := cube.duplicate()
		for i in points.size():
			var v := points[i]
			var run := .5-v.z
			var y := (v.y+.5)*.0625
			if not backing:
				v.x = (col+.5+v.x)*.25-.5
				y = .0625+(v.y+.5)*(.10416667-run/24.0)
				run = (row+run)*.25
			points[i] = Vector3(v.x,height*(run*.875+y),.5-run)
		surface.set_color(Color(color).srgb_to_linear())
		for i in range(0,points.size(),3):
			surface.set_normal(Plane(points[i],points[i+1],points[i+2]).normal)
			for j in 3: surface.add_vertex(points[i+j])
