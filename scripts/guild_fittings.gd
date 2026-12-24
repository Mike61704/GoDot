extends RefCounted

const Street = preload("res://scripts/guild_street.gd")
const Animals = preload("res://scripts/fauna.gd")
var host
var offset:Vector3
var yaw:float
var stock := []
var brazier:OmniLight3D

func point(x:float,y:float,z:float) -> Vector3:
	return offset+Vector3(x,y,z).rotated(Vector3.UP,yaw)

func add(id:int,x:float,z:float,y:=0.0,turn:=0.0,solid:=true) -> MeshInstance3D:
	return host.prop(id,point(x,y,z),yaw+turn,solid)

func light(x:float,y:float,z:float,color:String) -> void:
	host.lamp(point(x,y,z),3.4,6)
	var lamp:OmniLight3D = host.lamps.back()[0]
	lamp.light_color = Color(color)
	if color=="ff893d": brazier = lamp

func build(village) -> void:
	host = village
	for i in 8:
		offset = Street.center(i)
		yaw = 0 if i<4 else PI
		match i:
			0: smith()
			1: inn()
			2: market()
			3: kitchen()
			4: chapel()
			5: paddock()
			6: watch()
			7: apothecary()
		add(617,-3.8,6)
		host.lamp(point(-3.8,2.15,6),2.3,6)
		if i==2: continue # The sealed notices are the market sign.
		var plaque := Label3D.new()
		plaque.text = Street.TITLES[i]
		plaque.font_size = 44
		plaque.pixel_size = .006
		plaque.modulate = Color("ffe5ae")
		plaque.outline_size = 12
		host.add_child(plaque)
		plaque.position = point(0,3.47,4.56)
		plaque.rotation.y = yaw
	host = null

func smith() -> void:
	add(628,-2,-2.74)
	add(532,-.5,-2.8,0,PI/2)
	add(630,1.4,-3.28,1)
	add(506,-1.45,.2)
	add(629,-2.85,1.6)
	add(533,2.7,.8)
	add(522,2.6,-2.7)
	add(530,2.9,3)
	light(-2,1.4,-1.6,"ff893d")

func inn() -> void:
	for x in [-2.4,2.4]:
		add(516,x,-2.35)
		add(518,x,1.45)
		add(519,x,2.4,0,PI)
		add(529,x,1.48,.84)
		add(557,x+.55,1.46,.84)
	add(518,0,-1.65)
	add(527,0,1,.01,0,false)
	add(525,-.6,-1.65,.84)
	add(529,.48,-1.62,.84)
	add(521,-1,-2.94)
	add(521,1,-2.94)
	add(526,0,-3.4,1.55)
	add(524,0,-1.7,.84)
	add(526,2.95,4.6,2.3)
	light(0,2,0,"ffb465")

func market() -> void:
	for side in [-1,1]:
		add(610 if side<0 else 611,side*2,1.7)
		add(612 if side<0 else 613,side*2,2.7)
		add(561 if side<0 else 547,side*2,2.03,.86)
		add(522,side*3,-1)
		add(540,side*2,-1)
	add(518,0,-1.8)
	add(614,0,-1.8,.84)
	add(538,4,3.8)
	add(619,-2.4,4.6)
	light(0,2.3,0,"ffd095")

func kitchen() -> void:
	for x in [-2.55,-1.45]: add(549,x,-2.8)
	add(550,2.8,-2.7)
	add(548,2.8,-1.3)
	add(540,2.8,.1)
	add(518,-1.75,.35)
	add(553,-1.45,.32,.84)
	add(558,-2.35,.32,.84)
	add(518,2.3,2)
	add(561,2,2,.84)
	add(558,2.68,2,.84)
	add(523,1.2,-3.29,1.3)
	add(524,1.2,-3.29,1.68)
	light(-1.5,1.5,-1.4,"ffab58")

func chapel() -> void:
	for x in [-2,2]:
		for z in [0,1.6,3]: add(519,x,z,0,PI)
		add(525,x,-2.6)
	add(518,0,-2.7)
	add(580,0,-2.7,.84)
	add(525,-.7,-2.7,.84)
	add(525,.7,-2.7,.84)
	add(597,0,4.66,4,0,false).scale = Vector3.ONE*2
	add(526,0,-3.38,1.85)
	for z in [-1,1,3]: add(527,0,z,.012,0,false)
	light(0,2,-1.7,"ffe695")

func paddock() -> void:
	add(623,-2,-1.6)
	add(623,2,-1.6)
	add(627,2.74,2.6)
	add(539,-2.7,2.4)
	add(626,2.1,1.25)
	add(625,2.5,5.1)
	for side in [-1,1]:
		for z in range(5,8):
			add(512,side*4,z,0,PI/2)
		for x in range(2,5): add(512,x*side,7)
	for spec in [["horse",-2,-1],["cow",2,-1],["sheep",-2,5.4]]:
		var body := Animals.create(spec[0])
		host.add_child(body)
		body.position = point(spec[1],0,spec[2])
		body.rotation.y = yaw-PI/2
		stock.append(body)
	light(0,2.6,1,"ffd296")

func watch() -> void:
	add(609,0,4.7,5.9,0,false).scale = Vector3.ONE*1.8
	add(570,-2.25,4.64,1.38)
	add(526,2.25,4.64,1.25)
	add(518,1.9,1.6)
	add(524,2.4,1.6,.84)
	add(507,-2,2)
	add(530,2.4,2.4,9)
	add(530,-2.4,2.4,9)
	add(619,2.7,5.35)
	light(0,2,1,"ffb664")
	light(0,10,1,"ff8d52")

func apothecary() -> void:
	for z in [0,1.25,2.5]: add(520,-2.9,z,0,PI/2)
	add(518,1.65,1.2)
	add(531,1.5,1.2,.84)
	add(577,2.28,1.2,.84)
	add(548,-1.7,-.45)
	add(518,-1.75,2.55)
	add(578,-2,2.55,.84)
	add(551,-1.15,2.55,.84)
	add(602,0,0,19,0,false)
	add(520,2.8,1,12,-PI/2)
	add(518,1,1.5,12)
	add(581,1,1.5,12.84)
	add(525,1.65,1.5,12.84)
	var mage := preload("res://scripts/townsfolk.gd").create("sorcerer",int(host.position.x),int(host.position.z))
	host.add_child(mage)
	mage.position = point(1,12,.42)
	mage.rotation.y = yaw
	mage.set("task",7)
	light(1,13.6,1,"b69cff")
	add(581,1.95,4.68,1.45,0,false).scale = Vector3.ONE*1.55
	light(-1.7,1.15,-.45,"79f6d0")
	light(0,2,1,"bd91ff")

func animate(t:float) -> void:
	brazier.light_energy *= .97+.09*sin(t*9.3)
	for i in stock.size():
		Animals.pose(stock[i],t+i,0,.48+.43*sin(t*.75+i))
