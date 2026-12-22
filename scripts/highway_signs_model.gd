extends Node3D
## A pegged fingerpost. Bake the little pieces once, like the town roof kits;
## each blade turns independently with two painted faces, never billboards.
const Builder = preload("res://scripts/bastion.gd")
const Kit = preload("res://scripts/architecture46.gd")
static var meshes := {}

static func _mesh(count:int) -> Mesh:
	if meshes.has(count): return meshes[count]
	var b := Builder.new()
	b.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	if count<0: _bracket(b)
	elif count==0: _blade(b)
	else: _post(b,count)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = .85
	b.surface.set_material(mat)
	b.surface.index()
	meshes[count] = b.surface.commit()
	return meshes[count]

static func _post(b,count:int):
	var top := 1.36+.42*count
	b.box(Vector3.UP*top*.5,Vector3(.2,top,.2),Kit.BEAM)
	for side in [-1,1]:
		b.box(Vector3(.05,top*.5,.101*side),Vector3(.023,top,.008),Kit.OAK)
		b.box(Vector3(.101*side,.53,-.04),Vector3(.008,.84,.033),"754227")
	b.box(Vector3.UP*.11,Vector3(.44,.22,.44),"6a6259")
	b.box(Vector3.UP*.255,Vector3(.36,.08,.36),"978574")
	for y:float in [.34,.76,top-.09]:
		b.box(Vector3.UP*y,Vector3(.25,.09,.25),Kit.IRON)
		b.box(Vector3.UP*y,Vector3(.26,.024,.26),Kit.PEG)
	b.box(Vector3.UP*top,Vector3(.34,.1,.34),Kit.OAK)
	b.box(Vector3.UP*(top+.075),Vector3(.28,.055,.28),Kit.IRON)

static func _bracket(b):
	# Mortised corbel extending the lamp over the near face of the blades.
	b.box(Vector3(.31,-.066,0),Vector3(.91,.10,.18),Kit.BEAM)
	b.box(Vector3(.43,-.012,0),Vector3(.67,.04,.19),Kit.PEG)
	for i in 4:
		b.box(Vector3(.16+i*.076,-.16+i*.018,0),Vector3(.078,.12-i*.026,.14),Kit.OAK)
	b.box(Vector3(.68,-.024,0),Vector3(.36,.06,.34),Kit.IRON)
	b.box(Vector3(.68,.01,0),Vector3(.33,.025,.31),Kit.GOLD)
	b.box(Vector3(.68,-.10,0),Vector3(.085,.15,.22),Kit.IRON)
	b.box(Vector3(.68,-.101,0),Vector3(.048,.05,.24),Kit.GOLD)

static func _blade(b):
	# Broad dark heartwood with a cut stepped point, sapwood lip and iron strap.
	b.box(Vector3(.58,0,0),Vector3(1.45,.35,.13),"804625")
	for side in [-1,1]:
		b.box(Vector3(.58,.16*side,0),Vector3(1.46,.038,.143),Kit.PEG if side>0 else Kit.OAK)
		b.box(Vector3(.24,.115*side,0),Vector3(.29,.013,.135),"ae6636")
		b.box(Vector3(1.04,-.107*side,0),Vector3(.41,.01,.135),"9e5c2e")
	for i in 4:
		b.box(Vector3(1.33+.047*i,0,0),Vector3(.048,.305-.075*i,.132),Kit.OAK)
		b.box(Vector3(1.255+.045*i,0,0),Vector3(.045,.23-.057*i,.14),Kit.GOLD)
	b.box(Vector3.ZERO,Vector3(.15,.375,.232),Kit.IRON)
	for y:float in [-.088,.088]: b.box(Vector3(0,y,0),Vector3(.057,.057,.26),Kit.GOLD)

var light:OmniLight3D
var pane:StandardMaterial3D

func build(arms:Array,town:String,lit:bool,towards:Vector3):
	name = "HighwaySign"
	var post := MeshInstance3D.new()
	post.mesh = _mesh(arms.size())
	add_child(post)
	for i in arms.size():
		var heading:Vector3 = arms[i]
		var blade := MeshInstance3D.new()
		blade.mesh = _mesh(0)
		blade.position.y = 1.35+.42*i
		blade.rotation.y = atan2(-heading.z,heading.x)
		add_child(blade)
		var octant := posmod(roundi(atan2(heading.x,-heading.z)*4/PI),8)
		var title:String = ["North","NE","East","SE","South","SW","West","NW"][octant]
		if i==0 and not town.is_empty(): title = town
		for side in [-1,1]:
			var paint := Label3D.new()
			paint.text = title
			paint.position = Vector3(.66,0,.071*side)
			paint.rotation.y = 0 if side==1 else PI
			paint.double_sided = false
			paint.shaded = true
			paint.font_size = 64
			paint.pixel_size = .004
			paint.scale.x = minf(1.0,8.15/title.length())
			paint.modulate = Color("fff0ba")
			paint.outline_size = 6
			paint.outline_modulate = Color("321908")
			blade.add_child(paint)
	if lit:
		towards.y = 0
		_lamp(1.46+.42*arms.size(),towards.normalized())

func _lamp(top:float,towards:Vector3):
	var bracket := MeshInstance3D.new()
	bracket.mesh = _mesh(-1)
	bracket.rotation.y = atan2(-towards.z,towards.x)
	bracket.position.y = top+.045
	add_child(bracket)
	var perch := Vector3.UP*(top+.065)+towards*.68
	var lantern := MeshInstance3D.new()
	lantern.name = "BrassLantern"
	lantern.mesh = preload("res://scripts/frontier_assets.gd").model(524)
	var bounds := lantern.mesh.get_aabb()
	lantern.scale = Vector3.ONE*.62/bounds.size.y
	lantern.position = perch+Vector3.UP*.31-lantern.scale*bounds.get_center()
	add_child(lantern)
	# Never mutate the player's shared brass lantern material.
	for i in lantern.mesh.get_surface_count():
		var mat := lantern.mesh.surface_get_material(i) as StandardMaterial3D
		if mat and mat.emission_enabled:
			pane = mat.duplicate()
			lantern.set_surface_override_material(i,pane)
	light = OmniLight3D.new()
	light.name = "RoadLight"
	light.position = perch+Vector3.UP*.27
	light.light_color = Color("ffb05a")
	light.omni_range = 8
	light.omni_attenuation = .68
	light.distance_fade_enabled = true
	light.distance_fade_begin = 32
	light.distance_fade_length = 10
	add_child(light)

func daylight(time:float):
	if not light: return
	var dusk := smoothstep(.205,.27,absf(time-.5))
	light.visible = dusk>0
	light.light_energy = 2.7*dusk
	if pane: pane.emission_energy_multiplier = 3.2*dusk