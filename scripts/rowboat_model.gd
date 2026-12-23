extends Node3D

# Clinker-built river skiff. All planks, pins and paint are batched into
# one mesh; only the two rowlocks and the broken foam rings move.
const Carpenter = preload('res://scripts/bastion.gd')
const OAK := ['68391f','844225','a55c31','bf7a40']
const RIM := 'dfaa61'
const IRON := '373335'
const BRASS := 'efb850'
const BLUE := '215463'
var oars:Array[MeshInstance3D] = []
var foam:Array[MeshInstance3D] = []
var wake := Node3D.new()
var phase := 0.0
var effort := 0.0
var submerged := false
var builder

func _start():
	builder = Carpenter.new()
	builder.surface.begin(Mesh.PRIMITIVE_TRIANGLES)

func _piece(parent:Node,title:String,water:=false) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = .78
	if water: mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	builder.surface.set_material(mat)
	builder.surface.index()
	var part := MeshInstance3D.new()
	part.name = title
	part.mesh = builder.surface.commit()
	if water: part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part

func _ready():
	_start()
	# Sweep the strakes inward and lift the sheer towards the stem.
	var widths := [.13,.34,.49,.58,.62,.62,.62,.62,.59,.54,.46,.37]
	for i in widths.size():
		var z := -.25*(5.5-i)
		var w:float = widths[i]
		var sheer := (.62-w)*.38
		if i<4 or i>7:
			builder.box(Vector3(0,.1+sheer,z),Vector3(2*w,.27,.252),OAK[0])
		builder.box(Vector3(0,.02,z),Vector3(2*w-.085,.095,.251),OAK[1+i%2])
		builder.box(Vector3(0,.074,z),Vector3(2*w-.14,.036,.235),OAK[2+i%2])
		if i>=4 and i<=7:
			builder.box(Vector3(.12*(i%3-1),.093,z+.035),Vector3(.4,.004,.013),OAK[1+i%2])
		for side in [-1,1]:
			for row in 4:
				var p := Vector3(side*(w+.026*row-.06),-.085+.118*row+sheer,z)
				builder.box(p,Vector3(.126,.127,.26),OAK[row] if row!=2 else BLUE)
				if row==2:
					builder.box(p+Vector3(side*.067,0,0),Vector3(.018,.034,.034),BRASS)
			builder.box(Vector3(side*(w+.02),.35+sheer,z),Vector3(.15,.065,.252),RIM)
			if i%2==1:
				builder.box(Vector3(side*(w+.02),.385+sheer,z),Vector3(.031,.009,.031),IRON)
				builder.box(Vector3(side*(w-.105),.21+sheer,z),Vector3(.065,.26,.075),OAK[0])
	# Transom, deck cap and thwarts with iron straps.
	builder.box(Vector3(0,.17,1.46),Vector3(.76,.52,.09),OAK[1])
	for z in [-.8,.63,1.28]:
		var width := .88 if z>1 else 1.13
		for j in 2:
			builder.box(Vector3(0,.29,z+j*.135),Vector3(width,.085,.13),OAK[3-j])
		for side in [-1,1]:
			var pin := Vector3(side*(width*.5-.075),.334,z+.065)
			builder.box(pin,Vector3(.055,.015,.27),IRON)
			builder.box(pin+Vector3.UP*.01,Vector3(.03,.018,.03),BRASS)
	# Gilt prow, painted stem and a coil of hemp rope.
	builder.box(Vector3(0,.37,-1.23),Vector3(.63,.09,.32),OAK[2])
	builder.box(Vector3(0,.29,-1.43),Vector3(.18,.8,.18),OAK[0])
	builder.box(Vector3(0,.56,-1.43),Vector3(.19,.18,.19),BLUE)
	for y in [.47,.68]: builder.box(Vector3(0,y,-1.43),Vector3(.21,.045,.21),BRASS)
	for i in 26:
		var a := i*TAU/10.0
		var coil := Basis(Vector3.UP,a)*Vector3(0,0,.124)
		builder.box(Vector3(-.09,.435+i*.003,-1.19)+coil,Vector3(.085,.036,.032),'dcb16b' if i%2 else 'c19051',a)
	for side in [-1,1]:
		for z in [-.49,-.31]:
			builder.box(Vector3(side*.64,.41,z),Vector3(.08,.18,.047),IRON)
			builder.box(Vector3(side*.64,.495,z),Vector3(.09,.035,.054),BRASS)
	_piece(self,'Strakes')
	wake.name = 'Wake'
	add_child(wake)
	for side in [-1,1]:
		_start()
		builder.box(Vector3(side*.284,0,0),Vector3(1.52,.069,.069),RIM)
		builder.box(Vector3(-side*.37,0,0),Vector3(.23,.083,.083),OAK[1])
		builder.box(Vector3.ZERO,Vector3(.19,.084,.084),IRON)
		for x in [-.1,.1,.91]: builder.box(Vector3(side*x,0,0),Vector3(.031,.09,.09),BRASS)
		builder.box(Vector3(side*1.14,0,0),Vector3(.44,.17,.069),OAK[3])
		builder.box(Vector3(side*1.27,0,0),Vector3(.13,.179,.077),BLUE)
		builder.box(Vector3(side*1.36,0,0),Vector3(.046,.181,.08),BRASS)
		var oar := _piece(self,'Port' if side<0 else 'Starboard')
		oar.position = Vector3(side*.64,.43,-.4)
		oars.append(oar)
		_start()
		for i in 16:
			if i%5==0: continue
			var a := TAU*i/16.0
			var p := Basis(Vector3.UP,a)*Vector3(0,0,.36)
			builder.box(p,Vector3(.127,.012,.029),'d5f6ed' if i%3 else '8bd6d9',a)
		foam.append(_piece(wake,'Ripple'+str(side),true))
	builder = null
	stroke(0,0,0)

func stroke(dt:float,power:float,turn:float) -> bool:
	var strength := minf(1,maxf(absf(power),absf(turn)))
	effort = move_toward(effort,1 if strength>.05 else 0,dt*5)
	var before := submerged
	phase = fposmod(phase+dt*(3.6+strength*2.7),TAU) if effort>0 else 0.0
	# The blade centre is 1.27 m from the rowlock. Catch only on entry,
	# including the first stroke when the blades start above the surface.
	var dip := .17+effort*(.12+.19*sin(phase))
	submerged = 1.27*sin(dip)>=.43
	wake.visible = effort>.08 and (submerged or phase>PI*.5)
	for i in 2:
		var side := i*2-1
		var direction := signf(power) if absf(power)>.05 else -side*signf(turn)
		oars[i].rotation = Vector3(0,side*direction*.73*cos(phase)*effort,-side*dip)
		var age := fposmod(phase-.3,TAU)/TAU
		foam[i].position = Vector3(side*(1.56+.32*age),.022,-1.02+age*2.55)
		foam[i].scale = Vector3(.3+age,1,.35+age*1.8)*maxf(.001,effort)
	return not before and submerged and strength>.05