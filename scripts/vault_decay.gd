extends RefCounted
## Passive dressing only. One cullable batch per chamber, sharing a unit cube.
const IVORY := Color("e6d2a4")
const BONE := Color("b8a37f")
const HOLLOW := Color("21191d")
const SILK := Color("c8c6b9")
var transforms:Array[Transform3D] = []
var colors:Array[Color] = []
var rng := RandomNumberGenerator.new()
var frame := Transform3D.IDENTITY

static func dress(parent:Node3D,plan:Dictionary) -> void:
	if not plan.has("rooms"): return
	var cube := BoxMesh.new()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = .95
	cube.material = mat
	for i in plan.rooms.size():
		var room:Vector3i = plan.rooms[i]
		var batch := new()
		batch.rng.seed = hash([room,i,plan.get("style",0)])
		var wide:bool = i%4==0 or plan.get("switches",[]).has(room)
		batch._chamber(i,wide)
		var mesh := MultiMesh.new()
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.use_colors = true
		mesh.mesh = cube
		mesh.instance_count = batch.transforms.size()
		for j in mesh.instance_count:
			mesh.set_instance_transform(j,batch.transforms[j])
			mesh.set_instance_color(j,batch.colors[j])
		var node := MultiMeshInstance3D.new()
		node.name = "VaultDecay%d"%i
		node.multimesh = mesh
		node.position = Vector3(room)+Vector3(.5,0,.5)
		node.rotation.y = -PI*.5 if i==0 else -PI*.5*batch.rng.randi_range(1,3)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end = 30
		parent.add_child(node)

func _box(at:Vector3,size:Vector3,color:Color,rot:=Basis.IDENTITY) -> void:
	transforms.append(frame*Transform3D(rot.scaled_local(size),at))
	colors.append(color.srgb_to_linear())

func _strand(a:Vector3,b:Vector3,width:float,color:Color) -> void:
	var axis := b-a
	var rot := Basis(Quaternion(Vector3.RIGHT,axis.normalized()))
	_box((a+b)*.5,Vector3(axis.length()+width,width,width),color,rot)

func _chamber(i:int,wide:bool) -> void:
	# A projecting pier in larger rooms, a chamfer in the narrow ones.
	var a := Vector3(2.5,0,2.5)
	var b := Vector3(1.59,0,4.51 if wide else 3.51)
	if not wide and i%2==1:
		a.z = 1.59
		b.z = 2.5
	var story := 0 if i==0 else 1+(i-1)%5
	if story in [0,1,4]: _web(a,b)
	if story in [0,2,4]:
		_skull(Vector3(2.14,0,2.15),rng.randf_range(.42,1.04))
		_bone(Vector3(1.94,0,1.73),.31,.51)
		_bone(Vector3(1.74,0,2.17),1.35,.39)
		if wide:
			_bone(Vector3(2.76,0,1.99),-.6,.53)
			_bone(Vector3(2.57,0,1.72),.08,.36)
	if story in [0,1,3,5]:
		_rubble(Vector3(2.05,0,2.93 if wide else 2.06))
	if story in [0,5]:
		_timbers(Vector3(3.19,0,1.94) if wide else Vector3(1.94,0,1.73))
	if story==2:
		# A fragment of spine and a rib fan, separated from the jaw.
		var base := Vector3(2.09,0,2.83) if wide else Vector3(2.32,0,1.97)
		_box(base+Vector3.UP*.028,Vector3(.057,.054,.39),BONE)
		for j in 4:
			var joint := base+Vector3(0,.06,j*.094-.146)
			_strand(joint,joint+Vector3(-.17+j*.017,.06,.023),.032,IVORY)
			_strand(joint+Vector3(-.17+j*.017,.06,.023),joint+Vector3(-.21+j*.018,-.04,.032),.031,BONE)

func _bone(at:Vector3,yaw:float,length:float) -> void:
	frame = Transform3D(Basis(Vector3.UP,yaw),at)
	_box(Vector3.UP*.044,Vector3(length,.048,.055),IVORY)
	for s in [-1,1]:
		_box(Vector3(s*length*.47,.041,0),Vector3(.067,.082,.085),BONE)
		_box(Vector3(s*length*.505,.058,.027),Vector3(.053,.072,.057),IVORY)
	frame = Transform3D.IDENTITY

func _rubble(at:Vector3) -> void:
	frame = Transform3D(Basis(Vector3.UP,rng.randf_range(-.26,.26)),at)
	# Split ashlar with a stepped fracture and a missing corner.
	_box(Vector3(-.121,.11,0),Vector3(.256,.22,.33),Color("777681"))
	_box(Vector3(.136,.098,-.038),Vector3(.218,.196,.253),Color("85818a"))
	_box(Vector3(-.033,.135,-.079),Vector3(.16,.19,.144),Color("787780"))
	_box(Vector3(-.049,.105,.154),Vector3(.144,.21,.075),Color("706d73"))
	for j in 14:
		var angle := j*2.4
		var size := rng.randf_range(.034,.11)
		var radius := rng.randf_range(.276,.342)
		var tint := Color("66636a").lerp(Color("ad9b83"),rng.randf())
		_box(Vector3(cos(angle)*radius,size*.29,sin(angle)*radius),Vector3(size,size*.58,size*.72),tint,Basis(Vector3.UP,angle))
	frame = Transform3D.IDENTITY

func _timbers(at:Vector3) -> void:
	frame = Transform3D(Basis(Vector3.UP,-.19),at)
	for j in 3:
		var length := rng.randf_range(.36,.66)
		var end := Vector3(.29,.026,j*.064-.06)
		_box(end-Vector3.RIGHT*length*.5,Vector3(length,.052,.061),Color("986342").darkened(j*.12))
		_box(end-Vector3.RIGHT*(length+.04),Vector3(.084,.036,.027),Color("bf9360"))
	_box(Vector3(.17,.055,0),Vector3(.055,.018,.205),Color("543831"))
	for s in [-1,1]: _box(Vector3(.17,.07,.064*s),Vector3.ONE*.024,Color("a4794d"))
	frame = Transform3D.IDENTITY

func _web(a:Vector3,b:Vector3) -> void:
	var right := (b-a).normalized()
	var front := right.cross(Vector3.UP)
	var hub := a.lerp(b,rng.randf_range(.38,.57))+Vector3.UP*rng.randf_range(1.72,2.23)
	var tips:Array[Vector3] = []
	for end in [a,b]:
		for h in [1.1,1.6,2.23,2.87,3.48]:
			var tip:Vector3 = end+Vector3.UP*(h+rng.randf_range(-.16,.16))
			_strand(hub,tip,.014,SILK)
			tips.append(tip)
		if end==a: tips.reverse()
	for ring in [.22,.43,.64,.83]:
		for j in tips.size():
			if ring>.5 and rng.randf()<.23: continue
			var u := hub.lerp(tips[j-1],ring)
			var v := hub.lerp(tips[j],ring)
			var bend := u.lerp(v,.5).lerp(hub,.1)+Vector3.DOWN*.025
			_strand(u,bend,.012,SILK)
			_strand(bend,v,.012,SILK)
	frame = Transform3D(Basis(right,Vector3.UP,front),hub+front*.045)
	_box(Vector3(0,.07,0),Vector3(.154,.184,.14),Color("24181e"))
	_box(Vector3(0,.09,.071),Vector3(.067,.08,.012),Color("ba5824"))
	_box(Vector3(0,-.064,.01),Vector3(.123,.105,.122),HOLLOW)
	for side in [-1,1]:
		_box(Vector3(side*.031,-.066,.078),Vector3(.027,.025,.02),Color("ffc164"))
		for leg in 4:
			var y := .065-.042*leg
			var knee := Vector3(side*(.15+.035*sin(leg)),y*2.3,.042)
			_strand(Vector3(0,y,0),knee,.034,Color("783f29"))
			_box(knee,Vector3.ONE*.039,Color("d1844e"))
			_strand(knee,Vector3(side*(.24-.013*leg),y*3.6-.053,-.042),.028,Color("4f302b"))
	frame = Transform3D.IDENTITY

func _skull(at:Vector3,yaw:float) -> void:
	frame = Transform3D(Basis(Vector3.UP,yaw),at)
	_box(Vector3(0,.224,.015),Vector3(.33,.248,.293),BONE)
	_box(Vector3(0,.353,.01),Vector3(.254,.062,.23),IVORY)
	_box(Vector3(0,.287,-.133),Vector3(.333,.079,.085),IVORY)
	_box(Vector3(0,.18,-.14),Vector3(.295,.153,.034),HOLLOW)
	_box(Vector3(0,.211,-.16),Vector3(.044,.093,.057),IVORY)
	for s in [-1,1]:
		_box(Vector3(.15*s,.21,-.148),Vector3(.038,.11,.066),BONE)
		_box(Vector3(.098*s,.134,-.16),Vector3(.126,.052,.062),IVORY)
	_box(Vector3(0,.065,-.085),Vector3(.217,.092,.154),HOLLOW)
	_box(Vector3(0,.025,-.086),Vector3(.236,.05,.19),BONE)
	for j in 5:
		_box(Vector3((j-2)*.041,.09,-.175),Vector3(.033,.061 if j!=3 else .035,.034),IVORY)
	frame = Transform3D.IDENTITY
