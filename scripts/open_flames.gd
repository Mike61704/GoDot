extends RefCounted
## Only placed props get motion. Never edit the shared inventory/preview mesh.
const Sound = preload("res://scripts/fire_sound.gd")
const Adventure = preload("res://scripts/adventure49.gd")
const Architecture = preload("res://scripts/architecture46.gd")
const FireShader = preload("res://scripts/open_flames.gdshader")
const FIRES = {
	# Local fuel bed, width / height / depth in metres.
	530: [Vector3(0,.52,0), Vector3(.56,.47,.54)], # Iron Brazier
	549: [Vector3(0,.61,.527), Vector3(.39,.25,.015)], # Bread Oven, behind loaves
	628: [Vector3(0,1.07,0), Vector3(1.12,.56,.47)], # Smithy Hearth
	734: [Vector3(0,.2,.14), Vector3(.96,.69,.33)], # Stone Fireplace
	897: [Vector3(0,.825,0), Vector3(.47,.39,.44)], # Beacon Cresset
	1151: [Vector3(0,.19,0), Vector3(.47,.36,.39)], # Roasting Spit
	1153: [Vector3(0,.2,.173), Vector3(.43,.35,.36)], # Trail Cookpot
	1161: [Vector3(0,1.64,0), Vector3(.82,.91,.77)], # Signal Beacon
	1189: [Vector3(0,1.15,0), Vector3(.36,.102,.34)], # Sky Balloon burner
}
static var _bases := {}
static var _fire: Mesh

static func mount(item: MeshInstance3D, id: int) -> void:
	if not FIRES.has(id) or item.has_node("OpenFlames"): return
	if not _bases.has(id):
		_bases[id] = _base(item.mesh, id)
	item.mesh = _bases[id]
	if not _fire: _fire = _bake()
	var fire := MeshInstance3D.new()
	fire.name = "OpenFlames"
	fire.mesh = _fire
	fire.position = FIRES[id][0]
	fire.scale = FIRES[id][1]
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fire.extra_cull_margin = .25
	item.add_child(fire)
	Sound.attach(item, fire.position, 8.0)

static func _base(preview: Mesh, id: int) -> Mesh:
	if id == 549: return preview
	if id == 897: return Architecture.bake(id, false)
	if id >= 1100:
		var maker := Adventure.new()
		maker.static_fire = false
		maker.build(id)
		return maker.bake()
	# GLB ember and hot core materials; fireplace emission is a separate surface.
	var baked: Array = {530: [3,2], 628: [5,4], 734: [1]}[id]
	var base := preview.duplicate() as ArrayMesh
	base.shadow_mesh = null # Use the stripped geometry for depth and shadows, too.
	for index in baked: base.surface_remove(index)
	return base

# One shared opaque draw, no per-prop animation callbacks or shadow passes.
static func _bake() -> Mesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var material := ShaderMaterial.new()
	material.shader = FireShader
	surface.set_material(material)
	var cube := BoxMesh.new().get_faces()
	# x, z, height. Shorter foreground tongues expose the hot cores.
	var tongues := [[-.34,0,.56],[-.18,-.18,.84],[.04,-.13,1.0],[.31,-.06,.71],
		[-.2,.22,.53],[.13,.21,.65],[0,.33,.35]]
	for i in tongues.size():
		var p: Array = tongues[i]
		surface.set_uv(Vector2(i * 2.4, 0))
		for j in 3:
			var center := Vector3(p[0], [.18,.51,.82][j] * p[2], p[1])
			var size := Vector3(.31-j*.09, .38*p[2], .33-j*.09)
			var color := Color(["fff09a","ffab29","ff551a"][j]).srgb_to_linear()
			for k in range(0, cube.size(), 3):
				var normal := Plane(cube[k], cube[k+1], cube[k+2]).normal
				var shade := 1.0 + normal.dot(Vector3(-.32,.25,.04))
				surface.set_color(Color(color * shade, 1.0))
				for corner in 3: surface.add_vertex(center + cube[k+corner]*size)
	surface.index()
	return surface.commit()
