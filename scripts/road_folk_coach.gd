extends MeshInstance3D
## +Z is the pole end. Bake fixed joinery once; only hubs, traces and reins move.
const Builder = preload('res://scripts/bastion.gd')
const Tack = preload('res://scripts/horse_ride_tack.gd')
const IRON = '33313a'
const BRASS = 'e1ab53'
const WALNUT = '533222'
const PAINT = '24545a'
const RADIUS = .46
const AXLE = .78
static var cabin:Mesh
static var wheel:Mesh
var wheels:Array[Node3D] = []
var poles:Array[Node3D] = []
var reins:Array[Node3D] = []
var halter:Node3D
var driver

static func _finish(b) -> Mesh:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = .8
	b.surface.set_material(mat)
	b.surface.index()
	return b.surface.commit()

static func _wheel() -> Mesh:
	var b := Builder.new()
	b.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 16:
		var a := TAU*i/16
		var ray := Vector3(sin(a),0,cos(a))
		b.box(ray*.398,Vector3(.165,.115,.081),'9b552b' if i%2 else '854823',a)
		b.box(ray*.445,Vector3(.18,.128,.03),IRON,a)
		if i%2==0:
			b.box(ray*.213,Vector3(.051,.073,.32),'c88444',a)
			b.box(ray*.4,Vector3(.03,.123,.038),BRASS,a)
	b.box(Vector3.ZERO,Vector3(.177,.19,.177),WALNUT)
	b.box(Vector3.ZERO,Vector3(.126,.23,.126),BRASS)
	b.box(Vector3.ZERO,Vector3(.075,.25,.075),IRON)
	return _finish(b)

static func _cabin() -> Mesh:
	var b := Builder.new()
	b.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	b.box(Vector3(0,.7,0),Vector3(1.3,.145,2.53),WALNUT)
	# Facing upholstered seats inside the coach.
	for z in [-.929,.137]:
		b.box(Vector3(0,.873,z),Vector3(1.13,.195,.436),WALNUT)
		b.box(Vector3(0,1.016,z),Vector3(1.13,.108,.439),'762434')
	# Coachman's raised box, leather bolster and footboard.
	b.box(Vector3(0,.927,.785),Vector3(1.25,.32,.51),PAINT)
	b.box(Vector3(0,1.09,.785),Vector3(1.32,.055,.56),BRASS)
	b.box(Vector3(0,1.16,.785),Vector3(1.25,.105,.5),'612d23')
	b.box(Vector3(0,.79,1.24),Vector3(1.26,.07,.37),'a36438')
	b.box(Vector3(0,.85,1.405),Vector3(1.29,.12,.046),IRON)
	for s in [-1,1]:
		b.box(Vector3(0,RADIUS,s*AXLE),Vector3(1.53,.118,.12),IRON)
		b.box(Vector3(s*.45,.57,0),Vector3(.115,.147,2.4),'815031')
		# Framed panels, door, brass latch and step below an open window.
		for i in 4:
			b.box(Vector3(.609*s,.844+i*.156,-.39),Vector3(.09,.152,1.65),['8a4d2b','a86539','965731','995832'][i])
		b.box(Vector3(.66*s,1.09,-.39),Vector3(.048,.63,.56),PAINT)
		b.box(Vector3(.69*s,1.118,-.39),Vector3(.022,.44,.444),'367579')
		b.box(Vector3(.72*s,1.265,-.229),Vector3(.06,.048,.098),BRASS)
		b.box(Vector3(.72*s,.574,-.052),Vector3(.32,.065,.45),IRON)
		for z in [-1.19,-.696,-.085,.41]:
			b.box(Vector3(s*.623,1.505,z),Vector3(.12,1.66,.095),WALNUT)
			b.box(Vector3(s*.623,1.408,z),Vector3(.14,.16,.122),BRASS)
			b.box(Vector3(s*.688,1.408,z),Vector3(.025,.055,.055),IRON)
		b.box(Vector3(s*.643,1.446,-.39),Vector3(.13,.087,1.78),'bf854d')
		for z in [-1.07,.286]:
			for i in 3:
				b.box(Vector3((.61+.03*(i%2))*s,1.84,z+.082*(i-1)),Vector3(.082,.76,.083),'923541' if i%2 else '762434')
			b.box(Vector3(.626*s,1.831,z),Vector3(.134,.07,.252),BRASS)
		# Caged coach lamps, not light sources.
		var lamp := Vector3(.615*s,1.59,.6)
		b.box(lamp,Vector3(.147,.251,.156),'ffcd70')
		for end in [-1,1]:
			b.box(lamp+Vector3.UP*.145*end,Vector3(.194,.045,.195),IRON)
			b.box(lamp+Vector3(.071*end,0,.074),Vector3(.018,.25,.018),WALNUT)
		b.box(lamp+Vector3(0,.18,-.09),Vector3(.056,.079,.261),BRASS)
		b.box(Vector3(0,1.093,-.39+s*.8),Vector3(1.18,.65,.085),PAINT)
		b.box(Vector3(0,1.447,-.39+s*.81),Vector3(1.26,.067,.11),WALNUT)
		# Woven valance under a stepped, cambered roof.
		for i in 11:
			var drop := .148 if i%2 else .197
			var edge := Vector3(s*.704,2.316-drop*.5,-1.24+i*.17)
			b.box(edge,Vector3(.048,drop,.169),PAINT)
			b.box(edge-Vector3.UP*(drop*.5),Vector3(.055,.036,.167),BRASS)
	b.box(Vector3(0,2.321,-.39),Vector3(1.555,.104,1.97),WALNUT)
	for i in 3:
		b.box(Vector3(0,2.411+.072*i,-.39),Vector3(1.49-i*.31,.076,1.91),['c59662','dfba84','eed4a1'][i])
		for z in [-1.18,-.39,.4]:
			b.box(Vector3(0,2.42+.072*i,z),Vector3(1.51-i*.31,.084,.063),'84492c')
	return _finish(b)

func build(person,horse:Node3D):
	if not cabin:
		cabin = _cabin()
		wheel = _wheel()
	mesh = cabin
	driver = person
	add_child(driver)
	driver.position = Vector3(0,1.252-.6875*driver.scale.y,.869)
	halter = Tack.halter(horse)
	var body := horse.get_node('Body')
	Tack._block(body,Vector3(.29,0,0),Vector3(.127,.768,.69),Tack.EDGE)
	for s in [-1,1]:
		Tack._block(body,Vector3(.29,0,s*.385),Vector3(.113,.146,.16),Tack.BRASS)
		poles.append(Tack._block(self,Vector3.ZERO,Vector3(.077,.085,1),Tack.HIDE))
		reins.append(Tack.lead(self))
		for end in [-1,1]:
			var hub := Node3D.new()
			add_child(hub)
			hub.position = Vector3(s*.757,RADIUS,AXLE*end)
			wheels.append(hub)
			var rim := MeshInstance3D.new()
			hub.add_child(rim)
			rim.rotation.z = PI/2
			rim.mesh = wheel

func pose(distance:float,phase:float,weight:float):
	for hub in wheels: hub.rotate_x(distance/RADIUS)
	driver.torso.rotation.x = .09+.026*sin(phase*2)*weight
	for i in 2:
		var s := i*2-1
		var side := 'Left' if i else 'Right'
		var hip:Node3D = driver.torso.get_node(side+'Leg')
		hip.rotation.x = -1.52
		hip.get_node(side+'Shin').rotation.x = 1.49
		var arm:Node3D = driver.torso.get_node(side+'Arm')
		arm.rotation.x = -1.12+.044*sin(phase)*weight
		var grip:Vector3 = arm.get_node(side+'Hand').to_global(Vector3(0,-.224,0))
		Tack.stretch(reins[i],grip,halter.to_global(Vector3(0,0,-s*.297)))
		var start := to_global(Vector3(s*.51,.84,1.21))
		var end:Vector3 = halter.get_node('../..').to_global(Vector3(.29,0,-s*.43))
		var pole := poles[i]
		pole.global_position = (start+end)*.5
		pole.look_at(end)
		pole.scale.z = start.distance_to(end)
