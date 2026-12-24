extends RefCounted
## Field dressing belongs to the job, not to the furnishing inventory. The
## broken courier pennant, saltire and wax on the box share a dyer's red.
const RED='bc3525'
const OAK='68422b'
const BRASS='e4ae55'
const LINEN='f3d494'

static func block(root:Node3D,p:Vector3,size:Vector3,color:String) -> MeshInstance3D:
	var piece:=MeshInstance3D.new()
	var mesh:=BoxMesh.new()
	mesh.size=size
	var material:=StandardMaterial3D.new()
	material.albedo_color=Color(color)
	material.roughness=.88
	mesh.material=material
	piece.mesh=mesh
	root.add_child(piece)
	piece.position=p
	return piece

static func pennant(root:Node3D) -> void:
	var mast:=Node3D.new()
	root.add_child(mast)
	mast.rotation.z=.13
	block(mast,Vector3(0,.94,0),Vector3(.092,1.98,.092),OAK)
	block(mast,Vector3(0,1.93,0),Vector3(.14,.12,.14),BRASS)
	block(mast,Vector3(.28,1.76,0),Vector3(.91,.07,.075),OAK)
	for i in 6:
		var length:float=[.81,.69,.63,.52,.58,.71][i]
		var z:=.035*sin(i*1.52)
		var x:=.105+.105*i
		block(mast,Vector3(x,1.8-length*.5,z),Vector3(.112,length,.044),RED if i%3 else '933120')
		block(mast,Vector3(x,1.59-.05*absf(2.5-i),z),Vector3(.106,.083,.056),LINEN)
	for y in [.79,.47]: block(mast,Vector3(0,y,0),Vector3(.138,.055,.138),'ab783c')
	block(mast,Vector3(0,.62,.07),Vector3(.36,.32,.05),LINEN).rotation.z=-.22
	for i in 3:
		block(mast,Vector3(-.022,.7-i*.043,.098),Vector3(.21-.023*i,.013,.01),OAK).rotation.z=-.22
	block(mast,Vector3(.06,.54,.11),Vector3(.09,.09,.035),RED)
	for s in [-1,1]:
		block(root,Vector3(.15*s,.09,0),Vector3(.26,.18,.29),'69625b').rotation.y=s*.5

static func cross_mark(root:Node3D) -> void:
	for s in [-1,1]:
		block(root,Vector3(0,.05+s*.02,0),Vector3(.93,.039,.13),RED).rotation.y=s*PI*.25
		var p:=Vector3(s*.365,0,-.36)
		block(root,p+Vector3.UP*.21,Vector3(.07,.45,.07),OAK)
		block(root,p+Vector3.UP*.37,Vector3(.09,.12,.09),LINEN)
		block(root,p+Vector3.UP*.38,Vector3(.1,.04,.1),RED)

static func coffer(root:Node3D) -> void:
	for i in 4:
		block(root,Vector3(0,.08+i*.136,0),Vector3(.8,.129,.59),'84512f' if i%2 else '623620')
	for s in [-1,1]:
		block(root,Vector3(s*.29,.29,0),Vector3(.075,.57,.61),'323438')
		block(root,Vector3(0,.4,.303*s),Vector3(.8,.047,.04),BRASS)
	block(root,Vector3(0,.58,0),Vector3(.81,.07,.63),OAK)
	for s in [-1,1]:
		block(root,Vector3(s*.29,.59,0),Vector3(.075,.079,.65),'323438')
		for z in [-.22,.22]: block(root,Vector3(s*.29,.632,z),Vector3(.036,.015,.036),BRASS)
	block(root,Vector3(0,.53,0),Vector3(.108,.21,.644),RED)
	block(root,Vector3(0,.425,.34),Vector3(.15,.16,.05),BRASS)
	block(root,Vector3(0,.635,0),Vector3(.2,.04,.2),BRASS).rotation.y=PI*.25

static func silk(root:Node3D,a:Vector3,b:Vector3) -> void:
	var strand:=block(root,(a+b)*.5,Vector3(.018,.018,a.distance_to(b)),'c8c2ac')
	strand.basis=Basis.looking_at(b-a,Vector3.UP)

static func nest(root:Node3D) -> void:
	# A low clutch of pale stepped eggs under a taut web. Keep the centre
	# open between the threads so the eggs read against a patterned rug.
	for i in 8:
		var turn:=TAU*i/8
		var side:=Vector3(cos(turn),0,sin(turn))
		var foot:=side*.35
		var h:=.3+.085*sin(i*4.3)
		block(root,foot+Vector3.UP*h*.46,Vector3(.245,h*.8,.264),'bab4a0' if i%2 else 'e3d5a6').rotation.y=turn
		block(root,foot+Vector3.UP*h*.91,Vector3(.15,.085,.16),'f6edcf').rotation.y=turn
		var rim:=side*.9+Vector3.UP*.04
		var wrap:=side*.51+Vector3.UP*.24
		silk(root,rim,wrap)
		silk(root,wrap,Vector3.UP*.55)
		for strand:Vector3 in [rim,wrap]: silk(root,strand,strand.rotated(Vector3.UP,TAU/8))
	block(root,Vector3.UP*.24,Vector3(.37,.4,.35),'b49d70').rotation.y=.35
	block(root,Vector3.UP*.47,Vector3(.28,.1,.24),'ede0c4').rotation.y=.35
