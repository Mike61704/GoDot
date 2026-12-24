extends RefCounted
## Passive dressing only. One cullable batch per chamber or link, sharing a unit cube.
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
	mat.roughness = 1.0
	mat.metallic_specular = 0.0
	if parent.is_inside_tree() and plan.has("boss") and parent.get_parent():
		var world = parent.get_parent().get("world")
		if is_instance_valid(world) and "_cols" in world:
			preload("res://scripts/vault_candles.gd").mount(parent,plan)
			preload("res://scripts/vault_atmosphere.gd").new().mount(parent,plan,world)
	cube.material = mat
	for i in plan.rooms.size():
		var batch := new()
		batch._room(plan,i)
		batch._mount(parent,cube,"VaultDecay%d"%i,Vector3(plan.rooms[i]))
	# Only level links. The breach and slalom shortcuts have their own cues.
	for i in plan.get("links",[]).size():
		var edge:Array = plan.links[i]
		var dir := Vector3(edge[1]-edge[0]).normalized()
		var batch := new()
		batch._passage(plan,i)
		batch._mount(parent,cube,"VaultPassage%d"%i,Vector3(edge[0]+edge[1])*.5,atan2(dir.x,dir.z))
	if plan.has("boss"):
		var batch := new()
		batch._crown(plan)
		batch._mount(parent,cube,"VaultCrown",Vector3(plan.boss))

func _mount(parent:Node3D,cube:BoxMesh,label:String,center:Vector3,yaw:=0.0) -> void:
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.use_colors = true
	mesh.mesh = cube
	mesh.instance_count = transforms.size()
	for j in mesh.instance_count:
		mesh.set_instance_transform(j,transforms[j])
		mesh.set_instance_color(j,colors[j])
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.multimesh = mesh
	node.position = center+Vector3(.5,0,.5)
	node.rotation.y = yaw
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 30
	parent.add_child(node)

enum { STORES, OSSUARY, ARMORY, SCRIPTORIUM, CELLAR, SHRINE }
var theme := STORES
var focal_point := Vector3.ZERO
var placement := Transform3D.IDENTITY

func _room(plan:Dictionary,i:int) -> void:
	var room:Vector3i = plan.rooms[i]
	var seal:bool = plan.get("switches",[]).has(room)
	rng.seed = hash([room,i,plan.get("style",0)])
	var turn := 1 if i==0 else rng.randi_range(1,3)
	placement.basis = Basis(Vector3.UP,-PI*.5*turn)
	var wide := i%4==0 or seal
	# Shuffle the sequence per vault; seals keep their votive niche.
	var shift := posmod(hash([plan.rooms[0],plan.style]),5)
	theme = SHRINE if seal else (0 if i==0 else (i+shift)%5)
	_chamber(i,wide)
	# The hanging lamps own the south-east quadrant. Leave both three-cell
	# axes untouched, even when a new apse joins a room on all four sides.
	placement.basis = Basis(Vector3.UP,-PI*.5*(1+turn%3))
	# The staircase walls occupy x=±2 from z=-3 northward.
	_furnish(wide and i!=0)
	placement.basis = Basis(Vector3.UP,-PI*.5*(1+(turn+1)%3))
	_soil(Vector3(2,0,2.06),.19)
	_remnants(wide,i%2==1)

func _box(at:Vector3,size:Vector3,color:Color,rot:=Basis.IDENTITY) -> void:
	transforms.append(placement*frame*Transform3D(rot.scaled_local(size),at))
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
	var story := 0 if i==0 else rng.randi_range(1,5)
	if i==0:
		_soil(Vector3(2,0,3.61))
		_crate(Vector3(2,0,3.91),.82)
		_crate(Vector3(2,.82,3.93),.58)
		_barrel(Vector3(2,0,3.05))
	if story in [0,1,4]: _web(a,b)
	if story in [0,2,4]:
		_skull(Vector3(2.14,0,2.15),rng.randf_range(.42,1.04))
		_bone(Vector3(1.94,0,1.73),.31,.51)
		_bone(Vector3(1.74,0,2.17),1.35,.39)
		if wide:
			_bone(Vector3(2.76,0,1.99),-.6,.53)
			_bone(Vector3(2.57,0,1.72),.08,.36)
	if story in [1,3,5]:
		_rubble(Vector3(2.05,0,2.93 if wide else 2.06))
	if story in [0,5]:
		_timbers(Vector3(3.19,0,1.94) if wide else Vector3(2.04,0,1.79))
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
		var length := rng.randf_range(.36,.57)
		var end := Vector3(.29,.026,j*.064-.06)
		_box(end-Vector3.RIGHT*length*.5,Vector3(length,.052,.061),Color("986342").darkened(j*.12))
		_box(end-Vector3.RIGHT*(length+.04),Vector3(.084,.036,.027),Color("bf9360"))
	_box(Vector3(.17,.055,0),Vector3(.055,.018,.205),Color("543831"))
	for s in [-1,1]: _box(Vector3(.17,.07,.064*s),Vector3.ONE*.024,Color("a4794d"))
	frame = Transform3D.IDENTITY

enum { SWAG, FAN, SHEET }
var weave := -1
var occupied := false

# a and b are the feet of the two supports. Even the loose ends belong to
# the room MultiMesh; never add a physics object or a simulated creature.
func _web(a:Vector3,b:Vector3,top:=3.96,drop:=2.22,form:=-1) -> void:
	weave = rng.randi_range(0,2) if form<0 else form
	occupied = rng.randf()<.38
	if rng.randf()<.5:
		var tmp:=a
		a=b
		b=tmp
	a+=Vector3.UP*top
	b+=Vector3.UP*top
	var hub:Vector3
	match weave:
		SWAG: hub=_swag(a,b,drop)
		FAN: hub=_fan(a,b,drop)
		SHEET: hub=_sheet(a,b,drop)
	if occupied: _spider(hub,(b-a).normalized())

func _swag(a:Vector3,b:Vector3,drop:float) -> Vector3:
	var count:=rng.randi_range(7,10)
	var sag:=drop*rng.randf_range(.28,.47)
	var previous:=a
	var hub:=a
	var knot:=rng.randi_range(3,count-2)
	for j in range(1,count+1):
		var t:=float(j)/count
		var at:=a.lerp(b,t)
		var p:=at+Vector3.DOWN*(4*t*(1-t)*sag)
		_strand(previous,p,.027,SILK)
		if j<count:
			_strand(at,p,.014,SILK)
			_strand(previous,at.lerp(p,.43),.012,SILK)
			var length:=drop*.53 if j==knot else rng.randf_range(.04,minf(.63,drop*.52))
			var tip:=p+Vector3.DOWN*length
			_strand(p,tip,.016,SILK)
			if j==knot: hub=tip
			elif j%2: _box(tip,Vector3(.042,.074,.042),SILK)
		previous=p
	return hub

func _fan(a:Vector3,b:Vector3,drop:float) -> Vector3:
	var hub:=a.lerp(b,.32)+Vector3.DOWN*(drop*.24)
	var tips:Array[Vector3]=[a,a.lerp(b,.65),b]
	for t in [.27,.59,.84]: tips.append(b+Vector3.DOWN*(drop*t))
	for t in [1.0,.61,.36]: tips.append(a+Vector3.DOWN*(drop*t))
	for j in tips.size():
		_strand(hub,tips[j],.019,SILK)
		for r in [.29,.54,.81]:
			var u:=hub.lerp(tips[j-1],r)
			var v:=hub.lerp(tips[j],r)
			var bend:=u.lerp(v,.5).lerp(hub,.1)+Vector3.DOWN*.045
			if r>.4 and (j==6 or rng.randf()<.21):
				_strand(u,u.lerp(bend,.36)+Vector3.DOWN*.19,.013,SILK)
				continue
			_strand(u,bend,.014,SILK)
			_strand(bend,v,.014,SILK)
	return hub

func _sheet(a:Vector3,b:Vector3,drop:float) -> Vector3:
	# Scalloped courses, with ragged lower hems and a missing panel.
	var last:Array[Vector3]=[]
	var hole:=rng.randi_range(2,5)
	var hub:=a
	for j in 8:
		var t:=j/7.0
		var at:=a.lerp(b,t+.045*sin(6*PI*t))
		var row:Array[Vector3]=[at]
		var sag:=sin(t*PI)*(.17+.09*sin(3*PI*t))
		for k in range(1,5):
			var drift:=(b-a)*(.069*sin(t*PI)*sin(k*.9+j))
			var v:=at+drift+Vector3.DOWN*(drop*(k*.17+sag+rng.randf_range(-.05,.05)))
			if k>=3 and j==hole: break
			_strand(row.back(),v,.017,SILK)
			if j and last.size()>k:
				_strand(last[k],v,.017,SILK)
				if (j+k)%2: _strand(last[k-1],v,.012,SILK)
				elif k==4: _strand(v,v+Vector3.DOWN*(drop*.14),.014,SILK)
			row.append(v)
			if j==4 and k==2: hub=v
		last=row
	return hub

func _spider(hub:Vector3,right:Vector3) -> void:
	var front:=right.cross(Vector3.UP)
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
const OAK := Color("a36b43")
const EDGE := Color("ca965e")
const IRON := Color("54494a")
const DUST := Color("bcab91")

func _crate(at:Vector3,width:float) -> void:
	frame = Transform3D(Basis(Vector3.UP,rng.randf_range(-.08,.08)).scaled(Vector3.ONE*width),at)
	for j in 5:
		_box(Vector3(j*.18-.36,.5,0),Vector3(.174,.94,.88),OAK.darkened(rng.randf()*.26))
	for turn in 4:
		for y in [.065,.935]:
			_box(Vector3(0,y,-.463),Vector3(.93,.13,.074),EDGE.darkened(.16))
		_box(Vector3(-.413,.5,-.45),Vector3(.1,.75,.08),EDGE)
		_strand(Vector3(-.37,.16,-.47),Vector3(.36,.84,-.47),.086,EDGE)
		frame.basis = frame.basis.rotated(Vector3.UP,PI*.5)
	for j in 4:
		_box(Vector3(j*.18-.27,.98,rng.randf_range(-.15,.15)),Vector3(.18,.023,rng.randf_range(.2,.57)),DUST)
	frame = Transform3D.IDENTITY

func _barrel(at:Vector3) -> void:
	frame = Transform3D(Basis.IDENTITY,at)
	# Interleaved rectangular staves make a stepped, bulging cask.
	for j in 4:
		var turn := Basis(Vector3.UP,j*PI/4)
		_box(Vector3.UP*.47,Vector3(.27,.91,.64),OAK.darkened(j*.07),turn)
		_box(Vector3.UP*.47,Vector3(.29,.52,.7),OAK.darkened(j*.07),turn)
		for y in [.18,.76]:
			_box(Vector3.UP*y,Vector3(.31,.092,.73),IRON.lightened(.19),turn)
	_box(Vector3.UP*.93,Vector3(.42,.02,.43),DUST)
	_box(Vector3(.1,.95,.09),Vector3(.08,.04,.08),IRON)
	frame = Transform3D.IDENTITY
func _soil(at:Vector3,spread:=.42) -> void:
	for j in 13:
		var damp := j>4
		var width := rng.randf_range(.08,.26) if damp else rng.randf_range(.22,.34)
		var tint := Color("869446") if damp else Color("865c45")
		var pos := at+Vector3(rng.randf_range(-.073,.073),.003+j*.001,rng.randf_range(-spread,spread))
		_box(pos,Vector3(width,pos.y*2,width*1.3),tint.darkened(rng.randf()*.38))

func _passage(plan:Dictionary,i:int) -> void:
	var edge:Array = plan.links[i]
	rng.seed = hash([edge,plan.style])
	var kind:int = plan.passages[i] if plan.has("passages") else 0
	if absi(kind)==1:
		# Around the dogleg the free lane shifts by 2.5 cells. Cling to the
		# outer wall rather than decorating the now-solid original axis.
		var side:int = kind if edge[0].x==edge[1].x else -kind
		placement = Transform3D(Basis(Vector3.UP,PI if side<0 else 0.0),Vector3.RIGHT*side*2.5)
		for j in 2:
			_soil(Vector3(.8,0,j*1.1-.55))
			_box(Vector3(.93,1.45,j*2-1),Vector3(.14,2.9,.19),OAK)
		_box(Vector3(.91,2.82,0),Vector3(.18,.17,2.32),EDGE)
		if rng.randf()<.5:
			_web(Vector3(.91,0,-1),Vector3(.91,0,1),2.8,1.86)
		else:
			_skull(Vector3(.78,0,.37),1.5)
			_bone(Vector3(.77,0,-.08),1.38,.55)
			_bone(Vector3(.72,0,-.46),1.74,.43)
		return
	placement.basis = Basis(Vector3.UP,PI if rng.randf()<.5 else 0.0)
	var width := 2.5 if kind==2 else 1.5
	if kind==2:
		# A sunken arcade down the far side, opposite the spilled load.
		for z in [-1.78,1.78]:
			_box(Vector3(-2.2,1.83,z),Vector3(.35,3.66,.36),Color("7c757b"))
			for y in [.18,3.68]:
				_box(Vector3(-2.2,y,z),Vector3(.56,.36,.62),BONE)
			_strand(Vector3(-2.19,2.46,z),Vector3(-2.19,3.68,z*.5),.21,BONE)
		_box(Vector3(-2.2,3.8,0),Vector3(.42,.32,3.7),Color("84747b"))
		_rubble(Vector3(-2.02,0,.42))
		placement.origin.x = placement.basis.x.x
	_soil(Vector3(1.12,0,.87))
	var mid:Vector3i = (edge[0]+edge[1])/2
	if plan.traps.has(mid):
		# Bones on either approach, never on the plate itself.
		_skull(Vector3(1.16,0,.78),1.2)
		_bone(Vector3(-1.12,0,-.77),1.1,.48)
		_bone(Vector3(1.03,0,1.12),-.89,.42)
	else:
		match rng.randi_range(0,3):
			0:
				_barrel(Vector3(1.1,0,.91))
				_timbers(Vector3(1.11,0,.23))
			1:
				_rubble(Vector3(1.09,0,.62))
				_timbers(Vector3(1.11,0,-.8))
			2:
				_crate(Vector3(1.11,0,.65),.68)
				_crate(Vector3(1.15,0,.09),.4)
			3:
				if kind==2 or edge.hash()%2==0:
					# Spread a shallow sheet across the lintel, not the player's
					# sightline. The gallery batch has a one-cell lateral offset.
					placement.origin=Vector3.ZERO
					_web(Vector3(-width,0,-.97),Vector3(width,0,-.97),2.91,.69,SHEET)
					placement.origin.x=placement.basis.x.x if kind==2 else 0.0
				else:
					_web(Vector3(1.46,0,-1.16),Vector3(1.46,0,1.16),2.97,1.98)
				_skull(Vector3(1.12,0,.44),1.4)
	placement.origin = Vector3.ZERO
	# Rotten shoring: one whole upright, a sheared stump and a high brace.
	for side in [-1,1]:
		var h := 2.93 if side<0 else rng.randf_range(.25,1.52)
		_box(Vector3(side*(width-.1),h*.5,-1.14),Vector3(.19,h,.22),OAK.darkened(.32))
		_box(Vector3(side*(width-.1),h-.14,-1.14),Vector3(.2,.082,.24),IRON)
	_strand(Vector3(.08-width,2.26,-1.14),Vector3(.89-width,2.87,-1.14),.13,EDGE)
	_box(Vector3(0,2.91,-1.14),Vector3(2*width,.18,.24),OAK)

func _crown(plan:Dictionary) -> void:
	# Relief against the far wall, well behind the reward and combat ring.
	rng.seed = hash([plan.boss,plan.style])
	var gold := Color("eab663")
	var cloth:Color = [Color("a53338"),Color("346d78"),Color("704e90"),Color("923443")][plan.style]
	_box(Vector3(0,.52,8.91),Vector3(3.1,1.04,1.14),IRON)
	_box(Vector3(0,1.08,8.85),Vector3(3.4,.16,1.24),gold)
	placement = Transform3D(Basis.IDENTITY.scaled(Vector3(7,5.7,3.4)),Vector3(0,1.16,8.83))
	_skull(Vector3.ZERO,0)
	placement = Transform3D.IDENTITY
	_box(Vector3(0,3.18,8.25),Vector3(2.5,.24,.42),gold)
	for j in range(-3,4):
		var h := .62 if j%2==0 else .32
		_box(Vector3(j*.38,3.29+h*.5,8.27),Vector3(.21,h,.33),gold)
		_box(Vector3(j*.38,3.18,8.02),Vector3(.12,.12,.08),cloth,Basis(Vector3.BACK,PI*.25))
	for side in [-1,1]:
		var x:float = side*2.76
		_box(Vector3(x,3.77,9.13),Vector3(2.25,.14,.74),gold)
		for j in range(-3,4):
			var h := 3.47-absf(j)*.24-rng.randf()*.44
			_box(Vector3(x+j*.26,3.75-h*.5,8.97),Vector3(.261,h,.13),cloth.darkened(.13*(j&1)))
		_box(Vector3(x,2.46,8.82),Vector3(.66,.66,.12),gold,Basis(Vector3.BACK,PI*.25))
		_box(Vector3(x,2.46,8.73),Vector3(.33,.33,.12),IRON,Basis(Vector3.BACK,PI*.25))
		for j in 5:
			var root := Vector3(side*(4.04+j*.28),.14,8.38-j*.48)
			var knuckle := root+Vector3(-side*.36,2.14-j*.15,0)
			var tip := root+Vector3(-side*1.12,3.2-j*.19,0)
			_strand(root,knuckle,.25,BONE)
			_strand(knuckle,tip,.205,IVORY)
			_strand(tip,tip+Vector3(-side*.84,.35,0),.14,IVORY)
		_rubble(Vector3(side*3.12,0,8.22))
func _furnish(wide:bool) -> void:
	var at := Vector3(2,0,2.0)
	if wide:
		at.z += 1.04
		_soil(at)
	focal_point = placement*at
	match theme:
		STORES:
			_crate(at,.81)
			_crate(at+Vector3.UP*.81,.55)
			if wide: _barrel(at+Vector3.BACK*.92)
		CELLAR:
			_barrel(at)
			if wide:
				_barrel(at+Vector3.BACK*.83)
				_timbers(at+Vector3.FORWARD*.72)
			# A broken stave and a discarded hoop against the wall.
			_strand(at+Vector3(.26,.075,-.37),at+Vector3(.41,1.38,.03),.11,EDGE)
			for j in 8:
				var a := j*PI/4
				_box(at+Vector3(.37,.42+.37*sin(a),.37*cos(a)),Vector3(.08,.32,.046),IRON.lightened(.2),Basis(Vector3.RIGHT,-a))
		ARMORY:
			for y in [.28,1.16]: _box(at+Vector3(.25,y,0),Vector3(.18,.14,.86),OAK)
			for j in 3:
				var foot := at+Vector3(.09,.035,j*.29-.29)
				var point := foot+Vector3(.04,rng.randf_range(1.53,2.11),.04)
				_strand(foot,point,.066,EDGE)
				_box(point,Vector3(.105,.21,.105),IRON)
				_box(point+Vector3.UP*.18,Vector3(.065,.22,.22),Color("acb4bf"),Basis(Vector3.RIGHT,PI*.25))
			for j in 7:
				_box(at+Vector3(-.13,.48,.11*(j-3)),Vector3(.11,.85-.045*(j-3)*(j-3),.105),Color("953c29").darkened(j%2*.2))
			_box(at+Vector3(-.23,.48,0),Vector3(.12,.22,.22),DUST,Basis(Vector3.RIGHT,.78))
		SCRIPTORIUM:
			# One trestle gone; the writing surface rests on a broken leg.
			for side in [-1,1]:
				_box(at+Vector3(side*.32,.34,.32),Vector3(.09,.68,.09),OAK)
			for j in 4:
				_box(at+Vector3(j*.21-.315,.42,0),Vector3(.2,.085,1.03),EDGE.darkened(.08*j),Basis(Vector3.RIGHT,-.83))
			for j in 5:
				var book := at+Vector3(-.18,.085*j+.051,.15)
				var yaw := Basis(Vector3.UP,rng.randf_range(-.32,.32))
				_box(book,Vector3(.35,.083,.26),Color("934133") if j%2 else Color("446b63"),yaw)
				_box(book+yaw.x*.015,Vector3(.34,.047,.27),IVORY,yaw)
			if wide: _timbers(at+Vector3.FORWARD*.78)
		OSSUARY, SHRINE:
			var stone := Color("8c8491")
			for side in [-1,1]:
				_box(at+Vector3(.28,1.1,side*.38),Vector3(.22,2.2,.16),stone)
			for j in 3:
				var shelf := at+Vector3(.035,.36+j*.7,0)
				_box(shelf,Vector3(.74,.14,.9),stone.darkened(.19))
				if theme==OSSUARY:
					_skull(shelf+Vector3(-.1,.07,.08),rng.randf_range(1.06,1.91))
				else:
					for k in 4:
						var h := rng.randf_range(.15,.41)
						var wax := shelf+Vector3(-.18,.07,k*.19-.29)
						_box(wax+Vector3.UP*h*.5,Vector3(.13,h,.13),IVORY)
						_box(wax+Vector3.UP*h,Vector3(.025,.07,.025),HOLLOW)
func _remnants(wide:bool,cut:bool) -> void:
	var at := Vector3(2,0,2)
	match theme:
		STORES:
			# Broken freight box, open top with two boards missing.
			for side in [-1,1]:
				_box(at+Vector3(.33*side,.29,0),Vector3(.08,.58,.73),OAK)
				for j in 3:
					if side<0 and j>0: continue
					_box(at+Vector3(0,.09+j*.19,.34*side),Vector3(.66,.18,.07),EDGE.darkened(j*.11))
			_timbers(at)
		OSSUARY:
			_box(at+Vector3.UP*.55,Vector3(.63,1.1,.64),Color("645f69"))
			_box(at+Vector3.UP*1.13,Vector3(.78,.13,.78),BONE)
			_skull(at+Vector3.UP*1.2,.74)
		ARMORY:
			# A snapped standard with frayed wool still hanging from the yard.
			_box(at+Vector3.UP*1.22,Vector3(.1,2.44,.1),EDGE)
			_box(at+Vector3.UP*2.19,Vector3(.89,.085,.1),EDGE)
			for j in 5:
				var h := rng.randf_range(.88,1.45)
				_box(at+Vector3(.15*(j-2),2.2-h*.5,-.075),Vector3(.151,h,.049),Color("993731").darkened(.19*(j%2)))
			_box(at+Vector3(0,1.72,-.12),Vector3(.33,.33,.04),EDGE,Basis(Vector3.BACK,PI*.25))
			_timbers(at)
		SCRIPTORIUM:
			for side in [-1,1]:
				_box(at+Vector3(.41*side,1.13,.19),Vector3(.075,2.26,.47),OAK)
			for j in 4:
				var shelf := at+Vector3(0,.27+j*.62,.17)
				_box(shelf,Vector3(.83,.086,.5),EDGE)
				if j==3: break
				for k in rng.randi_range(3,6):
					var h := rng.randf_range(.26,.48)
					var color := Color("396269").lerp(Color("b55534"),rng.randf())
					_box(shelf+Vector3(-.3+k*.12,.043+h*.5,0),Vector3(.11,h,.39),color)
		CELLAR:
			_rubble(at)
			# Streaks of damp and drooping moss down the wall return.
			var x := 4.47 if wide else (2.47 if cut else 3.47)
			for j in 7:
				var h := rng.randf_range(.41,1.92)
				var tint := Color("748745").darkened(rng.randf()*.33)
				_box(Vector3(x,h*.5,1.63+j*.125),Vector3(.1,h,.127),tint)
				_box(Vector3(x-.08,h*.4,1.63+j*.125),Vector3(.13,h*.21,.125),tint.lightened(.11))
		SHRINE:
			for j in 3:
				_box(at+Vector3.UP*(.14+j*.28),Vector3(.88-j*.12,.28,.88-j*.12),Color("736573"))
			_box(at+Vector3.UP*1.24,Vector3(.56,.56,.4),BONE,Basis(Vector3.BACK,PI*.25))
			_box(at+Vector3.UP*1.24,Vector3(.3,.3,.47),Color("347d78"),Basis(Vector3.BACK,PI*.25))