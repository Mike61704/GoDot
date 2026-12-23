extends RefCounted
## Streamed with Homes. Shapes and lamps are owned by that town, not the save.
const Timber = preload("res://scripts/bastion.gd")
const GOLD := "e6b655"
const OAK := "693923"
const RED := "921e36"
static var chair:Mesh

static func install(v,places:Dictionary) -> void:
	preload("res://scripts/yard_details.gd").install(v)
	_smith(v)
	_chambers(v,places)
	_feast(v)
	_throne(v)
	# Stone jambs outside the three-cell openings. +Z is the show face.
	for gate in [Vector3(11,0,4),Vector3(19,0,18)]:
		v.prop(856,gate+Vector3(0,0,-.36),PI).scale = Vector3(4.3,4.6,2)
		v.prop(609,gate+Vector3(0,4.1,-.63),PI).scale = Vector3.ONE*1.65
		for s in [-1,1]:
			v.prop(526,gate+Vector3(s*2.5,2,-.58),PI).scale = Vector3(1.3,1.7,1)
			v.prop(524,gate+Vector3(s*1.85,2,-.87),PI)
		v.lamp(gate+Vector3(0,3,-1),3.1,6)
	for c in [Vector3(6,12,7),Vector3(32,12,7),Vector3(6,12,34),Vector3(32,12,34)]:
		v.prop(530,c+Vector3(-1.8,0,0),0,true)
		# Standards face out over the approach and rear curtain.
		var outward := -1 if c.z==7 else 1
		for dx in [-1.8,1.8]:
			v.prop(526,c+Vector3(dx,-5,3.58*outward),PI if outward<0 else 0).scale = Vector3(1.3,2.3,1)
		for y in [5,11]:
			v.prop(735,Vector3(c.x,y-1.84,c.z))
			v.lamp(Vector3(c.x,y-1,c.z),2.6,5)

static func _smith(v) -> void:
	v.prop(628,Vector3(6.15,0,18),PI/2,true)
	v.prop(532,Vector3(6.3,0,16.55),0,true)
	v.prop(630,Vector3(5.62,1,19.5),PI/2)
	v.prop(506,Vector3(8.55,0,18),0,true)
	v.prop(629,Vector3(6.5,0,19.8),0,true)
	v.prop(533,Vector3(9,0,15.6),PI/2,true)
	v.prop(952,Vector3(7.6,0,15.65),0,true)
	v.lamp(Vector3(7.2,1.3,18),4.6,6)
	v.lamps.back()[0].light_color = Color("ff853f")

static func _chambers(v,places:Dictionary) -> void:
	for key in places:
		var pos:Vector3 = places[key]
		pos.y = 0
		var royal:bool = key=="king"
		var side := 1 if royal else -1
		var bed = v.prop(940 if royal else 516,pos,PI,true)
		if royal: bed.scale = Vector3(1.5,1.25,1.22)
		v.prop(527,pos+Vector3(0,.01,-2.25)).scale = Vector3(1.7,1,1.25)
		v.prop(942 if royal else 945,Vector3(pos.x-side*2,0,29),PI,true)
		v.prop(948,Vector3(pos.x,0,23),0,true)
		v.prop(524,pos+Vector3(-side*1.7,1.8,1.14),PI)
		v.lamp(pos+Vector3(-side*1.4,2,0),3.8,6)
		if royal:
			v.prop(959,Vector3(26.9,0,23.6),PI*.22,true)
			v.prop(609,Vector3(29,2.7,29.38),PI)
			v.prop(944,Vector3(30,0,24.5),-PI*.5,true)
		else: v.prop(943,Vector3(8,0,24),PI*.5,true)

static func _feast(v) -> void:
	for side in [-1,1]:
		var x:int = 19+side*3
		for z in [22,28]:
			v.prop(934,Vector3(x,0,z),side*PI/2,true)
			for dz in [-.55,.55]:
				v.prop(517,Vector3(x+side*.9,0,z+dz),-side*PI/2,true)
			v.lamp(Vector3(x,1.45,z),2.7,4)
		# Contrast the high tables' individual places with the shared platters.
		var table = v.prop(518,Vector3(x,0,24),PI/2,true)
		var top:float = table.mesh.get_aabb().end.y
		for i in 3:
			var food:int = [910,933,911][i] if side<0 else [923,917,913][i]
			v.prop(food,Vector3(x,top,23.44+.56*i),side*PI/2).scale = Vector3.ONE*.75
		v.prop(519,Vector3(x+side*.86,0,24),PI/2,true)
		v.prop(900,Vector3(19+side*4,0,19.1),0,true)
		v.prop(526,Vector3(19+side*5.36,3.35,26),-side*PI/2).scale = Vector3(1.5,2,1)
		v.prop(929 if side<0 else 922,Vector3(19+side*4.5,0,32.7),PI,true)
	for z in [20,26,32]:
		v.prop(735,Vector3(19,5.15,z))
		v.lamp(Vector3(19,6,z),5.2,10)
	for z in [21,24,27]: v.prop(527,Vector3(19,.012,z),PI/2).scale = Vector3(1.5,1,1.5)

static func _throne(v) -> void:
	if not chair:
		var m := Timber.new()
		m.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		m.box(Vector3(0,1.03,.41),Vector3(1.45,2.06,.17),OAK)
		m.box(Vector3(0,1.22,.29),Vector3(1.06,1.5,.12),RED)
		m.box(Vector3(0,.24,0),Vector3(1.46,.48,.98),OAK)
		m.box(Vector3(0,.55,-.1),Vector3(1.2,.14,.82),RED)
		for side in [-1,1]:
			for end in [-1,1]:
				var h := 2.4 if end==1 else .96
				m.box(Vector3(side*.69,h*.5,end*.43),Vector3(.18,h,.18),OAK)
				m.box(Vector3(side*.69,h,end*.43),Vector3(.23,.16,.23),GOLD)
			m.box(Vector3(.69*side,.83,0),Vector3(.22,.13,.95),GOLD)
			m.box(Vector3(.53*side,1.38,.18),Vector3(.06,1.57,.06),GOLD)
		for i in range(-3,4):
			m.box(Vector3(i*.17,2.1,.36),Vector3(.17,.78-.17*abs(i),.26),GOLD)
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		m.surface.set_material(mat)
		m.surface.index()
		chair = m.surface.commit()
	var throne := MeshInstance3D.new()
	throne.name = "Throne"
	throne.mesh = chair
	v.add_child(throne)
	throne.position = Vector3(19,1,32.55)
	v.collider(throne,Vector3(0,.5,0),Vector3(1.55,1,1))
	v.prop(609,Vector3(19,3.62,33.38),PI).scale = Vector3.ONE*1.8
	for side in [-1,1]:
		var x:int = 19+side*2
		v.prop(526,Vector3(x,2.8,33.36),PI).scale = Vector3(1.65,2,1)
		v.prop(935,Vector3(x,1,32),PI).scale = Vector3.ONE*1.9
		v.lamp(Vector3(x,2.65,31.9),4.3,6)
