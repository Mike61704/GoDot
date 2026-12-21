extends RefCounted

const Roof = preload('res://scripts/architecture46.gd')
const IDS := [828,833,838,843]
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
	m.roof(IDS.find(id),0)
	# Paired stepped rafters tie the outer courses back into pegged wall brackets.
	for x in [-7,7]:
		m.box(x,6,-10,3.5,12,4,Roof.BEAM)
		m.box(x,7,-5,3,3,6,Roof.OAK)
		m.box(x,6.25,-7.9,.65,.65,.3,Roof.PEG)
		for row in range(1,5):
			var bottom := maxi(0,4*row-6)
			m.box(x,bottom,10-4*row,3,4*row-2-bottom,4,Roof.OAK)
	surface.set_material(Roof.model(id).surface_get_material(0))
	surface.index()
	cache[id]=surface.commit()
	return cache[id]