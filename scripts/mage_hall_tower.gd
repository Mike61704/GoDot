extends RefCounted
# The stacks and range are jettied out over the drill court. Local origin is
# the Archmage's shop floor; the cross street runs along z=-2.5 below us.
const Builder = preload('res://scripts/bastion.gd')
const WOOD := '583129'
const OAK := '905232'
const INK := '202341'
const GOLD := 'f1c76c'
const BRASS := 'b67239'
const BLUE := '354c86'
const JADE := '55d2c2'
const LEVEL := 3.4
const WEST := -4.1
const EAST := 3.1
const FRONT := -4.7
const BACK := 2.5
const FIRST := -1.68
const SECOND := -3.18
const WIDTH := 1.16
const RUN := 3.70
const CENTER := Vector3(-.5,0,-1.1)
const STONE := ['aca198','9a9191','b1a29a','90888a','baaea1']
const SLATE := ['20345d','284a78','315987','203d6b','365382']
static var shell: Mesh
static var solids: Array[AABB] = []
var m := Builder.new()

func install(room) -> void:
	if not shell:
		m.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		_floor(LEVEL,FIRST,-2.87)
		_floor(2*LEVEL,SECOND,-2.85)
		_stairs(FIRST,0,.83,-1)
		_stairs(SECOND,LEVEL,-2.85,1)
		_facades()
		_crown()
		_study()
		_circle()
		_orrery()
		var finish := StandardMaterial3D.new()
		finish.vertex_color_use_as_albedo = true
		finish.roughness = .84
		m.surface.set_material(finish)
		m.surface.index()
		shell = m.surface.commit()
	var frame := MeshInstance3D.new()
	frame.mesh = shell
	room.add_child(frame)
	for box in solids: room.collider(room,box.get_center(),box.size)
	_library(room)
	_range(room)

func _solid(p:Vector3,size:Vector3):
	solids.append(AABB(p-size*.5,size))

func _deck(x0:float,x1:float,z0:float,z1:float,h:float):
	var middle := Vector3((x0+x1)*.5,h-.1,(z0+z1)*.5)
	var size := Vector3(x1-x0,.2,z1-z0)
	_solid(middle,size)
	m.box(middle-Vector3.UP*.024,size-Vector3.UP*.048,WOOD)
	var n := ceili(size.x/.34)
	for i in n:
		m.box(Vector3(x0+size.x*(i+.5)/n,h-.023,middle.z),Vector3(size.x/n-.008,.048,size.z),'935836' if i%2 else '995e3b')

func _floor(h:float,x:float,z:float):
	_deck(WEST,x-WIDTH*.5,FRONT,BACK,h)
	_deck(x+WIDTH*.5,EAST,FRONT,BACK,h)
	_deck(x-WIDTH*.5,x+WIDTH*.5,FRONT,z,h)
	_deck(x-WIDTH*.5,x+WIDTH*.5,z+RUN,BACK,h)

func _stairs(x:float,h:float,z:float,dir:int):
	# Both landings meet the top face of the tenth tread exactly.
	for i in 10:
		var at := Vector3(x,h+LEVEL*(i+.5)/10,z+dir*RUN*(i+.5)/10)
		var size := Vector3(WIDTH,LEVEL/10,RUN/10)
		_solid(at,size)
		m.box(at-Vector3.UP*.03,size-Vector3.UP*.06,WOOD)
		m.box(at+Vector3.UP*.14,Vector3(WIDTH,.06,.374),OAK)
		m.box(at+Vector3(0,.17,-dir*.01),Vector3(.76,.009,.36),BLUE)
		for s in [-1,1]:
			m.box(at+Vector3(.347*s,.174,0),Vector3(.031,.008,.37),GOLD)
	# Full-height closed stringer by the shop; keep the escape from the
	# bottom tread and the cross-landings at both ends clear.
	var mid := Vector3(x,h+LEVEL,z+dir*RUN*.5)
	for side in [-1,1]:
		var edge:Vector3 = mid+Vector3.RIGHT*side*.59
		_solid(edge+Vector3.UP*.46,Vector3(.09,.92,RUN))
		for y in [.11,.84,.91]:
			m.box(edge+Vector3.UP*y,Vector3(.12,.075,RUN),BRASS if y==.84 else WOOD)
		for i in 13:
			var foot:Vector3 = edge+Vector3.BACK*(i-6)*.3
			var w := .11 if i%3==0 else .05
			m.box(foot+Vector3.UP*.48,Vector3(w,.95,w),WOOD)
			m.box(foot+Vector3.UP*.52,Vector3(w+.03,.14,w+.03),BRASS,PI/4)
		# Above the street start the enclosure at the underside of the
		# projecting treads instead of continuing down through the lane.
		if side<0 and h>0: continue
		for i in 10:
			var low := LEVEL*i/10 if h==0 and i>=7 else 0.0
			if side<0 and low==0: continue
			var top := LEVEL*(i+1)/10
			var post := Vector3(edge.x,h+(top+low)*.5,z+dir*RUN*(i+.5)/10)
			m.box(post,Vector3(.09,top-low,.37),WOOD if i%2 else '69402f')
			m.box(post+Vector3.UP*(top-low)*.5,Vector3(.15,.07,.39),BRASS)
			var height := minf(LEVEL,top+.84)-low
			_solid(Vector3(edge.x,h+low+height*.5,post.z),Vector3(.08,height,.37))
			if i<8:
				m.box(Vector3(edge.x,h+top+.4,post.z),Vector3(.07,.8,.07),WOOD)
				m.box(Vector3(edge.x,h+top+.8,post.z),Vector3(.1,.08,.38),BRASS)
	# Guard the drop straight ahead when approaching from the side.
	var end := Vector3(x,h+LEVEL+.46,z)
	_solid(end,Vector3(WIDTH,.92,.08))
	for i in 5: m.box(end+Vector3.RIGHT*(i-2)*.26,Vector3(.07,.9,.07),WOOD)
	m.box(end+Vector3.UP*.42,Vector3(1.22,.11,.12),BRASS)

func _facades():
	# Local X follows each wall. Negative Z is out towards the street.
	for side in 4:
		var yaw := side*PI*.5
		var axis := Basis(Vector3.UP,yaw)
		var origin := CENTER+axis*Vector3(0,LEVEL,-3.49)
		var along := axis*Vector3.RIGHT
		var across := axis*Vector3.BACK
		var size := (axis*Vector3(7.2,LEVEL,.22)).abs()
		_solid(origin+Vector3.UP*1.7,size)
		_solid(origin+Vector3.UP*3.86,(axis*Vector3(7.2,.92,.24)).abs())
		for h in [0,3.4,7]:
			m.box(origin+Vector3.UP*(h-.06),Vector3(7.55,.23,.57),WOOD,yaw)
			m.box(origin+Vector3.UP*(h+.07),Vector3(7.59,.055,.61),BRASS,yaw)
			for j in 12:
				m.box(origin+along*(j-5.5)*.6+Vector3.UP*(h-.24),Vector3(.19,.18,.56),OAK,yaw)
		# Three stone bays with tall lancets in the stacks and open arches
		# above. Bookshelves back onto the blind panels on two sides.
		for i in 4:
			var post := origin+along*(i-1.5)*2.31
			m.box(post+Vector3.UP*3.45,Vector3(.32,6.9,.42),WOOD,yaw)
			_solid(post+Vector3.UP*5.18,(axis*Vector3(.32,3.55,.42)).abs())
			for h in [.31,2.86,3.71,4.35,6.28,6.65]:
				m.box(post+Vector3.UP*h,Vector3(.41,.15,.5),BRASS,yaw)
			m.box(post+Vector3.UP*5.3-across*.215,Vector3(.09,1.67,.04),GOLD,yaw)
		for bay in range(-1,2):
			var at := origin+along*bay*2.31
			m.box(at+Vector3.UP*1.7,Vector3(2.03,3.32,.21),'d1ba96',yaw)
			for j in 4:
				for row in 3:
					m.box(at+along*(j-1.5)*.51+Vector3.UP*(3.58+row*.29),Vector3(.507,.285,.26),STONE[(row+j*2+side)%5],yaw)
			m.box(at+Vector3.UP*4.31,Vector3(2.12,.11,.37),WOOD,yaw)
			for s in [-1,1]:
				for i in 5:
					var h := .23+.078*i+.017*i*i
					var stone:Vector3 = at+along*s*(.112+i*.222)+Vector3.UP*(6.92-h*.5)
					m.box(stone,Vector3(.226,h,.31),STONE[(i+2)%5],yaw)
					m.box(stone-Vector3.UP*h*.5,Vector3(.23,.08,.36),BRASS,yaw)
			for face in [-1,1]:
				if face==1 and side in [2,3]: continue
				var pane:Vector3 = at+across*face*.125
				if bay==0 and side in [0,1]:
					m.box(pane+Vector3.UP*1.68,Vector3(1.99,2.97,.064),INK,yaw)
					for h in [.35,3.01]: m.box(pane+Vector3.UP*h,Vector3(2,.06,.098),BRASS,yaw)
					continue
				m.box(pane+Vector3.UP*.43,Vector3(1.65,.13,.18),WOOD,yaw)
				for j in range(-3,4):
					var height := 2.5-.10*absi(j)-.045*j*j
					var strip:Vector3 = pane+along*j*.192
					m.box(strip+Vector3.UP*(.46+height*.5),Vector3(.194,height,.08),INK,yaw)
					m.box(strip+Vector3.UP*(.46+height),Vector3(.193,.095,.12),BRASS,yaw)
					for k in 11:
						if .23*k+.22>height: break
						var r := absi(j)+absi(k-4)
						var color := GOLD if r in [0,3] else (JADE if r<3 else BLUE)
						m.box(strip+across*face*.048+Vector3.UP*(.605+.23*k),Vector3(.158,.202,.038),color,yaw)
	# Direction plaques face the doorway and library landing.
	for plaque in [Vector3(-1.57,2.15,1.714),Vector3(-3.15,5.82,2.23)]:
		m.box(plaque,Vector3(1.14,.32,.093),BRASS)
		m.box(plaque-Vector3.BACK*.05,Vector3(1.07,.265,.046),INK)
	# Outer fascia and paired trusses tie the arcade to the smaller shop.
	m.box(Vector3(0,3.03,-4.79),Vector3(2.82,.61,.22),WOOD)
	for z in [-1.3,1.46]:
		for i in 5:
			m.box(Vector3(-2.44-.143*i,2.48+i*.155,z),Vector3(.29+i*.286,.162,.21),WOOD)
	for z in [-3.28,-1.1,1.08]:
		m.box(Vector3(.94,6.52,z),Vector3(3.95,.17,.16),WOOD)
		m.box(Vector3(.94,6.442,z),Vector3(3.95,.05,.09),BRASS)
	# Stepped oak brackets support the projecting gallery over the lane.
	for x in [-2.36,2.36]:
		for i in 6:
			m.box(Vector3(x,2.38+i*.14,-1.97-i*.215),Vector3(.24,.15,.49+i*.43),WOOD)

func _crown():
	var cap := CENTER+Vector3.UP*10.42
	m.box(cap,Vector3(7.44,.23,7.44),INK)
	_solid(cap,Vector3(7.44,.23,7.44))
	# Eight stepped hips taper into a lantern, with four satellite pinnacles.
	for i in 14:
		var radius := 3.73-i*.235
		var center := cap+Vector3.UP*(.23+i*.269)
		m.box(center,Vector3(radius*1.54,.28,radius*1.54),INK)
		_solid(center,Vector3(radius*1.84,.27,radius*1.84))
		for j in 8:
			var a := j*PI/4
			var at := center+Basis(Vector3.UP,a)*Vector3(0,0,radius-.32)
			m.box(at,Vector3(radius*.84,.276,.64),SLATE[(j+i*2)%5],a)
			m.box(at+Basis(Vector3.UP,a)*Vector3(radius*.4,.05,.28),Vector3(.11,.29,.14),BRASS,a)
	for x in [-1,1]:
		for z in [-1,1]:
			var foot:Vector3 = cap+Vector3(x*3.17,0,z*3.17)
			m.box(foot,Vector3(.96,1.37,.96),WOOD)
			m.box(foot+Vector3.UP*.57,Vector3(1.11,.17,1.11),GOLD)
			for i in 7:
				var w := 1.22-.16*i
				m.box(foot+Vector3.UP*(.8+i*.26),Vector3(w,.27,w),SLATE[i%5])
			m.box(foot+Vector3.UP*2.64,Vector3(.11,.9,.11),BRASS)
			_gem(foot+Vector3.UP*3.04,.57)
	var peak := cap+Vector3.UP*3.97
	m.box(peak,Vector3(1.52,.24,1.52),BRASS)
	for s in [-1,1]:
		for t in [-1,1]: m.box(peak+Vector3(s*.51,.76,t*.51),Vector3(.14,1.56,.14),GOLD)
	_gem(peak+Vector3.UP*.79,1.36)
	for i in 6:
		var w := 1.68-.27*i
		m.box(peak+Vector3.UP*(1.53+i*.22),Vector3(w,.23,w),SLATE[i%5])
	m.box(peak+Vector3.UP*3,Vector3(.12,1.1,.12),GOLD)
	_gem(peak+Vector3.UP*3.61,1)

func _gem(p:Vector3,k:float):
	for i in range(-3,4):
		var w := .56-.134*absi(i)
		m.box(p+Vector3.UP*i*.132*k,Vector3(w,.134,w)*k,JADE if i<0 else '9bf6ee',PI/4)

func _study():
	var at := Vector3(1.35,LEVEL,-.8)
	_solid(at+Vector3.UP*.42,Vector3(1.12,.84,2.2))
	m.box(at+Vector3.UP*.78,Vector3(1.12,.12,2.2),WOOD)
	for side in [-1,1]:
		m.box(at+Vector3(0,.38,.83*side),Vector3(.19,.76,.19),OAK)
		m.box(at+Vector3(0,.08,.83*side),Vector3(.95,.16,.25),WOOD)
		m.box(at+Vector3(.55*side,.79,0),Vector3(.03,.04,2.22),BRASS)
		# Spread folio with illuminated initials and two columns of script.
		var page := at+Vector3(.06,.87,.17*side)
		m.box(page,Vector3(.48,.06,.34),INK)
		m.box(page+Vector3.UP*.04,Vector3(.45,.04,.32),'f5da9a')
		for line in 7:
			m.box(page+Vector3(-.17+line*.05,.062,0),Vector3(.016,.005,.23-.03*(line%3)),'ac4130' if not line else WOOD)
	for i in 4:
		var book := at+Vector3(-.19,.893+i*.109,-.67)
		m.box(book,Vector3(.44,.109,.32),[BLUE,'913c35','206d65',WOOD][i],i*.12)
		m.box(book,Vector3(.446,.066,.29),'e5c288',i*.12)

func _circle():
	var at := Vector3(.21,6.81,-.73)
	for ring in [1.12,1.39,1.55]:
		for i in 40:
			var a := TAU*i/40
			var p:Vector3 = at+Vector3(sin(a),0,cos(a))*ring
			m.box(p,Vector3(.147*ring,.018,.06),JADE if i%5 else GOLD,a)
	for i in 8:
		var a := i*PI/4
		m.box(at+Vector3.UP*.008+Vector3(sin(a),0,cos(a))*.66,Vector3(.08,.013,.79),GOLD,a)
		m.box(at+Vector3(sin(a),0,cos(a))*1.26,Vector3(.15,.016,.15),GOLD,a+PI/4)

func _orrery():
	# A brass orrery repeats the inlaid rose below the casting range.
	var hub := Vector3(.21,9.74,-.73)
	m.box(hub+Vector3.UP*.4,Vector3(.08,.89,.08),BRASS)
	_gem(hub,1.17)
	for i in 40:
		var a := TAU*i/40
		var axis := Vector3(sin(a),0,cos(a))
		for r in [.71,1.4]:
			m.box(hub+axis*r,Vector3(.164*r,.063,.05),BRASS if i%5 else GOLD,a)
		if i%5: continue
		m.box(hub+axis*.76,Vector3(.048,.044,1.39),BRASS,a)
		m.box(hub+axis*1.4+Vector3.UP*.31,Vector3(.036,.62,.036),WOOD)
		m.box(hub+axis*1.4,Vector3(.17,.22,.17),GOLD if i%10 else JADE,a)
	# Each staff stands in its own brass-lined socket.
	_solid(Vector3(2.53,7.29,-.76),Vector3(.55,.98,1.72))
	for y in [6.89,7.7]:
		m.box(Vector3(2.58,y,-.76),Vector3(.54,.16,1.74),WOOD)
		m.box(Vector3(2.3,y,-.76),Vector3(.04,.058,1.73),BRASS)
	for z in [-1.56,.04]: m.box(Vector3(2.63,7.29,z),Vector3(.21,.96,.13),OAK)

func _sign(room,text:String,at:Vector3):
	var label := Label3D.new()
	label.text = text
	label.font_size = 54
	label.pixel_size = .0031
	label.modulate = Color('ffe197')
	label.outline_size = 8
	label.visibility_range_end = 12
	room.add_child(label)
	label.position = at
	label.rotation.y = PI

func _library(room):
	for side in 2:
		var axis := Basis(Vector3.UP,side*PI/2)
		for face in [-1,1]:
			var at := CENTER+axis*Vector3(0,5.08,-3.49+.182*face)
			var rose = room.prop(597,at,side*PI/2+(PI if face<0 else 0))
			rose.scale = Vector3.ONE*1.87
			rose.position.y -= rose.mesh.get_aabb().get_center().y*rose.scale.y
	_sign(room,'LIBRARY  >',Vector3(-1.57,2.15,1.632))
	_sign(room,'TRAINING',Vector3(-3.15,5.82,2.15))
	for i in 6:
		var shelf = room.prop(520,Vector3(-3.06+i*1.035,LEVEL,1.99),PI,true)
		if i in [2,4]: room.prop(531 if i==2 else 525,shelf.position+Vector3.UP*shelf.mesh.get_aabb().end.y)
	for i in 5: room.prop(520,Vector3(2.64,LEVEL,.97-i*1.04),-PI/2,true)
	room.prop(527,Vector3(.88,3.41,-.9)).scale = Vector3(1.6,1,2.3)
	for z in [-2.41,.85]: room.prop(517,Vector3(1.41,LEVEL,z),0 if z<0 else PI,true)
	room.prop(525,Vector3(1.45,4.24,-.08))
	room.lamp(Vector3(1.31,5.07,-.1),1.75,4.4)
	room.lamp(Vector3(-1.78,5.64,-3.38),1.34,4.1)
	room.lamps.back()[0].light_color = Color('89caff')

func _range(room):
	for lane in [-1,0,1]:
		room.prop(1157,Vector3(.21+lane*1.81,6.8,-3.86),0,true)
		room.prop(574 if lane<0 else 575,Vector3(2.55,6.8,-.76+lane*.53),-PI/2)
	room.prop(519,Vector3(.96,6.8,1.77),PI,true)
	room.lamp(Vector3(.24,9.25,-.97),1.95,5)
	room.lamps.back()[0].light_color = Color('85deff')
