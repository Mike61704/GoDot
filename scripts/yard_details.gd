extends RefCounted
## Local to Homes, like the hall fittings. Leave the cross street and the
## squire's east-west route at z=16 clear, including beside the mill leat.

const Timber = preload("res://scripts/bastion.gd")
static var pell_mesh:Mesh

static func install(v) -> void:
	_delivery(v)
	_drill(v)
	_pell(v)
	_forge(v)

static func _delivery(v) -> void:
	# One wagon backed up to stores, one waiting outside the east tower.
	v.prop(622,Vector3(15.35,0,8.45),PI*.47,true)
	v.prop(622,Vector3(30.15,0,11.45),PI,true)
	v.prop(522,Vector3(14.15,0,10.3),.09,true)
	v.prop(540,Vector3(14.15,.8125,10.3),-.24,true)
	v.prop(521,Vector3(15.12,0,10.4),0,true)
	v.prop(522,Vector3(13.8,0,11.3),-.22,true)
	v.prop(625,Vector3(16.86,0,10.9),PI/2,true)
	v.prop(624,Vector3(16.85,0,8.55),PI/2,true)
	for x in [14.75,15.8]:
		v.prop(539,Vector3(x,0,5.75),0,true)
	v.prop(539,Vector3(15.25,.86,5.75),.08,true)
	v.prop(626,Vector3(16.95,0,5.85),PI/2,true)
	v.prop(539,Vector3(28.28,0,11.75),-.12,true)
	v.prop(540,Vector3(28.28,0,10.78),.4,true)

static func _drill(v) -> void:
	# Shoot towards the curtain, not across the path to the tower.
	for z in [17.25,19.45]:
		v.prop(1157,Vector3(33.48,0,z),-PI/2,true)
		v.prop(526,Vector3(34.43,2.1,z),-PI/2).scale = Vector3(1.4,1.7,1)
	# Lash polearms to a hitching rail beside the firing line.
	v.prop(624,Vector3(30.55,0,17.55),PI,true)
	for x in [29.9,30.58,31.26]:
		v.prop(563,Vector3(x,0,17.38),PI)
	v.prop(568,Vector3(30.15,.013,17.21),PI)
	v.prop(568,Vector3(31.04,.013,17.17),PI+.24)

static func _forge(v) -> void:
	# Raw billets on the back bench; one laid out under the hammer.
	var bench = v.prop(518,Vector3(8.13,0,20.12),PI,true)
	var top:float = bench.mesh.get_aabb().end.y
	for z in [19.94,20.24]:
		v.prop(302,Vector3(7.68,top,z),PI)
	v.prop(302,Vector3(7.68,top+.13,20.09),PI+.08)
	v.prop(310,Vector3(8.42,top,20.05),.26)
	v.prop(302,Vector3(8.55,.722,18),.27)
	v.prop(526,Vector3(10.57,1.38,20),PI/2)

# One shared mesh for a padded post with a striped, replaceable chest pad.
static func _pell(v) -> void:
	if not pell_mesh:
		var m := Timber.new()
		m.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		m.box(Vector3(0,.065,0),Vector3(.28,.13,.84),"633721")
		m.box(Vector3(0,.07,0),Vector3(.9,.14,.22),"805133")
		m.box(Vector3(0,.88,0),Vector3(.17,1.76,.17),"6d4227")
		m.box(Vector3(0,1.33,0),Vector3(1.55,.14,.15),"955930")
		for side in [-1,1]:
			m.box(Vector3(side*.61,1.33,0),Vector3(.28,.26,.26),"bb853d")
			m.box(Vector3(side*.55,1.33,0),Vector3(.055,.28,.28),"653422")
		m.box(Vector3(0,1.11,0),Vector3(.59,.68,.41),"d7a351")
		m.box(Vector3(0,1.68,0),Vector3(.39,.38,.37),"ebc37b")
		m.box(Vector3(0,1.78,0),Vector3(.41,.08,.39),"932638")
		for h in [.82,1.4]:
			m.box(Vector3(0,h,0),Vector3(.61,.065,.43),"744527")
		m.box(Vector3(0,1.12,.21),Vector3(.35,.35,.03),"fff0bb")
		m.box(Vector3(0,1.12,.23),Vector3(.22,.22,.03),"aa2635")
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		m.surface.set_material(mat)
		m.surface.index()
		pell_mesh = m.surface.commit()
	var pell := MeshInstance3D.new()
	pell.name = "PracticePell"
	pell.mesh = pell_mesh
	v.add_child(pell)
	pell.position = Vector3(28.64,0,18.05)
	pell.rotation.y = PI+.33
	v.collider(pell,Vector3(0,.92,0),Vector3(.65,1.84,.52))
