extends 'res://scripts/village_homes.gd'

const Timber = preload('res://scripts/bastion.gd')
const OAK := '563025'
const BRONZE := 'af7438'
const GOLD := 'f1c76c'
const INK := '212242'
const LAPIS := '364377'
const STONE := ['998e86','aa9e93','a39891','b4a696','9d928d']
const SLATE := ['28385c','31456a','38577b','2e4f71','314163']
const Tower = preload('res://scripts/mage_hall_tower.gd')
static var shells := {}
var expanded := true
var displaced := {}

func restore_yard() -> void:
	for piece in displaced:
		if is_instance_valid(piece): piece.transform = displaced[piece]
	displaced.clear()

func _drill(home) -> void:
	# Keep the existing practice pell and its collider as the spell target.
	# Move the polearm rail as a unit under the two archery banners.
	for item in home.get_children():
		if not item is MeshInstance3D: continue
		if item.name=='PracticePell':
			displaced[item] = item.transform
			item.position = position+Vector3(1.48,.025,1.12)
			item.rotation.y = PI+.12
			item.scale = Vector3.ONE*.85
		elif item.position.distance_to(Vector3(30.55,0,17.55))<1.0 and item.mesh in [Gear.model(624),Gear.model(563),Gear.model(568)]:
			displaced[item] = item.transform
			item.position += Vector3(3,0,3.35)

func furnish(home) -> void:
	_drill(home)
	if not shells.has(expanded): shells[expanded] = _build()
	var frame := MeshInstance3D.new()
	frame.mesh = shells[expanded]
	add_child(frame)
	collider(self,Vector3(0,1.7,1.86),Vector3(4.9,3.4,.23))
	collider(self,Vector3(0,2.93,-1.83),Vector3(1.78,.92,.22))
	for side in [-1,1]:
		collider(self,Vector3(side*2.34,1.7,0),Vector3(.22,3.4,3.72))
		var height := 2.03 if expanded and side<0 else 3.4
		collider(self,Vector3(side*1.66,height*.5,-1.81),Vector3(1.57,height,.25))
		var window_frame := prop(596,Vector3(side*1.72,.61,-1.81),PI)
		if expanded and side<0: window_frame.scale.y = .78
		prop(524,Vector3(side*1.04,1.65,-2.105))
		lamp(Vector3(side*1.04,1.96,-2.33),.84,2.65)
	if expanded:
		Tower.new().install(self)
	else:
		for i in 8:
			collider(self,Vector3(0,3.41+i*.296,0),Vector3(5.14-i*.635,.338,3.97))
		prop(597,Vector3(0,3.53,-2.093),PI).scale = Vector3.ONE*1.17
	var board := Label3D.new()
	board.text = 'MAGES GUILD'
	board.font_size = 58
	board.pixel_size = .0054
	board.outline_size = 5
	board.position = Vector3(0,2.986,-4.95 if expanded else -2.094)
	board.rotation.y = PI
	board.modulate = Color('ffe197')
	board.visibility_range_end = 36
	add_child(board)
	if expanded:
		var inner := board.duplicate() as Label3D
		inner.text = 'ARCHMAGE'
		inner.position = Vector3(0,2.98,-2.05)
		inner.pixel_size = .0046
		add_child(inner)
	var blade := board.duplicate() as Label3D
	blade.text = 'MAGES\nGUILD'
	blade.position = Vector3(_blade_x()-.096,2.74,-2.76)
	blade.pixel_size = .0049
	blade.rotation.y = -PI/2
	add_child(blade)
	_shop()

func _blade_x() -> float:
	return -3.8 if expanded else -2.32

func _shop() -> void:
	if not expanded:
		for z in [-1.14,-.13,.88]: prop(520,Vector3(-2.03,.025,z),PI/2,true)
		prop(520,Vector3(-1.22,.025,1.55),PI,true)
		prop(531,Vector3(-1.14,1.975,1.5),PI)
	prop(520,Vector3(2.03,.025,-1.13),-PI/2,true)
	prop(525,Vector3(1.96,1.97,-1.25))
	prop(597,Vector3(0,2.07,1.69),PI).scale = Vector3.ONE*1.2
	for s in [-1,1]:
		if expanded and s<0: continue
		prop(575 if s>0 else 574,Vector3(s*.62,.028,1.52),PI)
		prop(524,Vector3(s*1.6,2.23,1.38))
	lamp(Vector3(-.83,2.35,.14),2.1,4.4)
	lamp(Vector3(1.23,2.1,.02),1.35,3.8)
	lamps.back()[0].light_color = Color('79caff')

func _build() -> Mesh:
	var m := Timber.new()
	m.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 12:
		var h := .14+.28*row
		for side in [-1,1]:
			for i in 6:
				var z := -.32*5+.64*i
				m.box(Vector3(side*2.34,h,z),Vector3(.22,.279,.639),STONE[(row*3+i*2)%5])
			if expanded and side<0 and row>=7: continue
			for i in 3:
				m.box(Vector3(side*(1.17+.5*i),h,-1.81),Vector3(.499,.279,.2),STONE[(row+i*3)%5])
		for i in 8:
			m.box(Vector3((i-3.5)*.6,h,1.86),Vector3(.599,.279,.21),STONE[(row*3+i)%5])
	for s in [-1,1]:
		for x in [.98,2.35]:
			for z in [-1.83,1.84]:
				m.box(Vector3(x*s,1.68,z),Vector3(.212,3.36,.27),OAK)
				for y in [.2,2.53,3.24]:
					m.box(Vector3(x*s,y,z),Vector3(.26,.14,.296),BRONZE)
		for i in 6:
			m.box(Vector3(s*(.83-i*.14),2.44+i*.068,-1.84),Vector3(.18,.38,.25),OAK)
		# Cobalt lancets inside the arched stone surrounds. Brass leadwork
		# repeats the diamond in the rose and the ridge finials.
		for j in range(-2,3):
			var pane_scale := .78 if expanded and s<0 else 1.0
			var height := (1.71-.077*absi(j))*pane_scale
			var x:float = s*1.72+j*.147
			m.box(Vector3(x,.63+height*.5,-1.966),Vector3(.145,height,.027),INK)
			for k in 9:
				var y := .63+(.1+.173*k)*pane_scale
				var ring := absi(j)+absi(k-4)
				var tint:String = GOLD if ring in [0,3] else ('4dbebe' if ring<3 else '4066a5')
				m.box(Vector3(x,y,-1.99),Vector3(.121,.15*pane_scale,.04),tint)
		if not expanded or s>0:
			m.box(Vector3(s*1.6,2.87,1.38),Vector3(.044,.82,.044),BRONZE)
			m.box(Vector3(s*1.06,3.14,0),Vector3(.135,.21,3.72),OAK)
		m.box(Vector3(.6 if expanded else 0,3.15,s*1.38),Vector3(3.33 if expanded else 4.53,.175,.16),OAK)
		m.box(Vector3(s*1.7,.56,-1.86),Vector3(1.26,.1,.37),OAK)
		m.box(Vector3(s*1.05,1.61,-2.01),Vector3(.35,.09,.49),BRONZE)
	if expanded:
		m.box(Vector3(0,2.98,-1.87),Vector3(2.14,.51,.34),OAK)
	else:
		m.box(Vector3(0,2.98,-1.87),Vector3(2.78,.51,.34),OAK)
	m.box(Vector3(0,2.98,-4.914 if expanded else -2.058),Vector3(2.67,.43,.05),INK)
	for y in [2.79,3.17]: m.box(Vector3(0,y,-4.943 if expanded else -2.087),Vector3(2.6,.022,.009),GOLD)
	# Hanging blade faces the gate road; nothing at walking height.
	m.box(Vector3(_blade_x(),3.36,-2.51),Vector3(.122,.13,2.12),OAK)
	m.box(Vector3(_blade_x(),3.36,-3.53),Vector3(.157,.17,.117),GOLD)
	for z in [-3.19,-2.33]: m.box(Vector3(_blade_x(),3.19,z),Vector3(.049,.37,.049),BRONZE)
	m.box(Vector3(_blade_x(),2.74,-2.76),Vector3(.144,.826,1.31),BRONZE)
	m.box(Vector3(_blade_x(),2.74,-2.76),Vector3(.17,.752,1.236),INK)
	for i in 4: m.box(Vector3(_blade_x(),2.315-i*.057,-2.76),Vector3(.14,.06,.94-i*.24),GOLD if i==3 else LAPIS)
	if not expanded: _roof(m)
	_floor(m)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = .87
	m.surface.set_material(mat)
	m.surface.index()
	return m.surface.commit()

func _roof(m) -> void:
	for i in 8:
		var h := 3.39+i*.296
		var w := 5.08-i*.635
		m.box(Vector3(0,h,0),Vector3(w,.305,3.96),INK)
		m.box(Vector3(0,h,-2.002),Vector3(w-.19,.296,.055),LAPIS)
		for s in [-1,1]:
			for j in 9:
				m.box(Vector3(s*(w*.5-.095),h+.064,(j-4)*.455),Vector3(.34,.291,.451),SLATE[(i*2+j*3)%5])
			m.box(Vector3(s*(w*.5-.07),h+.05,-2.053),Vector3(.32,.355,.1),BRONZE)
			m.box(Vector3(s*(w*.5-.07),h+.06,-2.115),Vector3(.14,.19,.05),GOLD)
	m.box(Vector3(0,5.69,0),Vector3(.32,.21,4.18),BRONZE)
	for z in [-1.9,1.8]:
		m.box(Vector3(0,6,z),Vector3(.12,1.1,.12),GOLD)
		for i in range(-3,4):
			var w := .53-.125*absi(i)
			m.box(Vector3(0,6.29+i*.116,z),Vector3(w,.12,w),'77e7ee',PI/4)

func _floor(m) -> void:
	for i in range(-5,6): m.box(Vector3(i*.408,.01,0),Vector3(.405,.02,3.79),'855135' if i%2 else '96613f')
	m.box(Vector3(0,.025,-.42),Vector3(1.55,.012,3.55),LAPIS)
	for s in [-1,1]:
		m.box(Vector3(s*.7,.034,-.42),Vector3(.04,.008,3.55),GOLD)
		for j in 15: m.box(Vector3(s*.61,.034,-2.04+j*.23),Vector3(.072,.01,.072),GOLD,PI/4)
	for radius in [.46,.59]:
		for j in 24:
			var a := TAU*j/24
			m.box(Vector3(1.43,.035,-.43)+Vector3(sin(a),0,cos(a))*radius,Vector3(.13,.014,.034),'a0f0e7' if j%3 else GOLD,a)
