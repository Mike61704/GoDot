extends RefCounted
## Forge once. The portrait, inventory renders, hand and dropped object share a mesh.
## Units are 1/32 m. Armor origins are at the hero's brow and breastbone.
const Forge = preload('res://scripts/bastion.gd')
const BLUE='253854'
const STEEL='405d79'
const RIM='7995a6'
const GOLD='df9937'
const EDGE='ffdb80'
const RED='a12c30'
const FIRE='fa5c32'
var forge:=Forge.new()

static func build(id:int) -> Mesh:
	var kit:=new()
	kit.forge.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	match id:
		660: kit.helm()
		661: kit.thornfall()
		662: kit.plate()
		663: kit.bellward()
		664: kit.starveil()
		665: kit.glyphwake()
		666: kit.redress()
		667: kit.ashwall()
		_: return null
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.metallic=.26
	mat.roughness=.53
	kit.forge.surface.set_material(mat)
	kit.forge.surface.index()
	return kit.forge.surface.commit()

func piece(x,y,z,w,h,d,tone:String) -> void:
	forge.box(Vector3(x,y,z)/32.0,Vector3(w,h,d)/32.0,tone)

func helm() -> void:
	# Open visor, flared cheek guards and a red horsehair comb trailing down the nape.
	piece(0,3,0,25,6,24,BLUE)
	piece(0,6,0,21,3,21,STEEL)
	piece(0,7,0,5,2,22,GOLD)
	piece(0,0,0,27,2,26,GOLD)
	piece(0,1,0,27.1,.55,26.1,EDGE)
	piece(0,-5,-10.8,24,9,3,BLUE)
	piece(0,-9,-11,25,1,4,RIM)
	for s in [-1,1]:
		piece(s*11.7,-5,0,2,9,22,STEEL)
		piece(s*12.8,-5.5,6,1,10,7,BLUE)
		piece(s*12,-6,11,3,10,1,GOLD)
		piece(s*13.4,-3,6,1,3,3,EDGE)
		piece(s*7,0,13,1,1,1,EDGE)
		piece(s*6,4.5,12,7,.6,.6,RIM)
	piece(0,1,13,4,4,2,EDGE)
	piece(0,1,14,2,2,1,FIRE)
	piece(0,3,11,2,6,4,GOLD)
	piece(0,10,-2,3,5,22,RED)
	piece(0,12,0,3.2,2,17,FIRE)
	piece(0,8,-13,3,6,5,RED)
	piece(0,4,-16,2.5,7,4,'742438')

func plate() -> void:
	# Scalloped lames, brass shoulder cops and the crowned wax seal.
	piece(0,1,0,22,16,14,BLUE)
	piece(0,8,0,23,3,15,STEEL)
	piece(0,9,0,24,1,15.5,GOLD)
	for row in 3:
		piece(0,-7+row*2.5,0,23-row,2,15.5,STEEL)
		piece(0,-8+row*2.5,0,23.5-row,.7,16,GOLD if row==0 else RIM)
	for s in [-1,1]:
		piece(16*s,5,0,11,8,15,BLUE)
		piece(16*s,9,0,10,3,14,STEEL)
		piece(16*s,10.5,0,8,1,13,RIM)
		piece(16*s,7.5,0,12,1.5,16,GOLD)
		piece(16*s,1.5,0,11.5,1,15.5,GOLD)
		piece(16*s,5,7.5,2,2,1,EDGE)
		for row in 3:
			piece(s*(9-row*2),6-row*1.5,7,3,1.4,1.5,GOLD)
		piece(0,3,8*s,8,9,1.5,RED)
		piece(0,-2,8*s,5,1.5,1.5,RED)
		piece(0,2,9*s,5,2,.75,EDGE)
		for x in [-2,0,2]: piece(x,4,9*s,1,2.5 if x==0 else 1.5,.75,EDGE)

func hilt(y:int,wrap:String) -> void:
	piece(0,y,0,2.7,y*2-2,2.7,wrap)
	for i in range(3,2*y-2,2): piece(0,i,0,2.9,.48,2.9,'462333')
	piece(0,1,0,4,2,3.5,GOLD)
	piece(0,2,0,3.2,.5,3.2,EDGE)
	piece(0,y*2-1,0,3.5,1.4,3.5,GOLD)

func thornfall() -> void:
	# A blackthorn haft. The bearded edge hooks down past a strip of green enamel.
	hilt(8,'83412d')
	piece(0,27,0,2.7,24,2.7,'703119')
	piece(.75,24,1.35,.75,17,.3,'bc6531')
	piece(0,31,0,3.2,9,3.2,BLUE)
	for y in [18,26,29,39]: piece(0,y,0,3.6,1,3.6,GOLD)
	piece(0,35,0,5,7,4.5,STEEL)
	piece(4,35,0,4,4,3,GOLD)
	piece(6,35,0,3,2,2,EDGE)
	piece(-5,35,0,6,6,3.6,BLUE)
	piece(-8,35,0,4,10,3,'14766d')
	piece(-10,34,0,3,15,2.5,STEEL)
	piece(-9,28,0,3,4,2.8,'2dbaa2')
	piece(-10.5,26,0,2,3,2,'bcdedd')
	piece(-12,34,0,2,13,1.9,'c7e5df')
	piece(-13.3,34,0,1,9,1.4,'f3ffeb')
	for s in [-1,1]:
		piece(0,35,2.4*s,3.5,3.5,.6,GOLD)
		piece(0,35,2.8*s,2,2,.5,'49eeaa')
		piece(-6,35,1.9*s,1,7,.5,EDGE)
		for i in 3: piece(-8+i*.75,37-i*2,1.85*s,1,1,.5,'56e8a0')

func bellward() -> void:
	# A bell pommel, upturned quillons, pale double edge and sunken blue fuller.
	hilt(7,RED)
	piece(0,0,0,5,1,4,EDGE)
	piece(0,-1,0,2,1,2,GOLD)
	piece(0,15,0,16,2,3.6,GOLD)
	piece(0,16,0,14,.7,3.8,EDGE)
	piece(0,17,0,6,5,3,BLUE)
	piece(0,31,0,4.5,25,2,STEEL)
	piece(0,43,0,4,4,2,'93c1cf')
	piece(0,46,0,2.5,3,1.5,'d8faff')
	piece(0,48,0,1,2,1,'f2fffa')
	for s in [-1,1]:
		piece(7*s,17,0,2.5,3,3,GOLD)
		piece(8*s,19,0,2,3,2.5,EDGE)
		piece(2.55*s,30,0,1.3,23,1.65,'dbf6fb')
		piece(2.1*s,42,0,1,4,1.55,'efffff')
		piece(0,16,2*s,4,4,1,GOLD)
		piece(0,16,2.6*s,2,2,.5,FIRE)
		piece(0,30,1.05*s,2,21,.35,BLUE)
		piece(0,32,1.28*s,.75,15,.25,'64cee9')
		for y in [21,23]: piece(0,y,1.3*s,1.25,1,.4,EDGE)

const INDIGO='34234e'
const IRIS='8656be'
const OPAL='61ffeb'
const SILVER='d6f2ff'

func glyphwake() -> void:
	# Winged guard, suspended opal and a high central rib cut with three runes.
	hilt(7,INDIGO)
	piece(0,0,0,3,3,3,IRIS)
	piece(0,-1,0,1.8,2,1.8,OPAL)
	piece(0,15,0,10,2.4,3.4,GOLD)
	piece(0,18,0,7,5,3,IRIS)
	piece(0,32,0,5,25,2,INDIGO)
	piece(0,45,0,4,4,1.9,IRIS)
	piece(0,47,0,2.6,3,1.6,SILVER)
	piece(0,49,0,1.3,2,1,OPAL)
	for s in [-1,1]:
		piece(5*s,16,0,4,3,3,IRIS)
		piece(7*s,17,0,3,3,2.8,GOLD)
		piece(8.5*s,19,0,2,4,2.4,EDGE)
		piece(9*s,22,0,1,3,1.5,OPAL)
		piece(6*s,14,0,1.5,3,1.5,GOLD)
		piece(3*s,30,0,1.5,22,1.6,SILVER)
		piece(2.5*s,42,0,1.25,5,1.4,'92d5fa')
		piece(0,16,1.9*s,5.2,5,.7,INDIGO)
		piece(0,16,2.4*s,3,5.8,.6,OPAL)
		piece(0,16,2.5*s,4.2,2.5,.6,'d5fff6')
		piece(0,32,s,3.8,23,.35,'212449')
		# Three different cuts: fork, crooked staff and open diamond.
		piece(0,24,1.25*s,.8,5,.28,OPAL)
		piece(0,31,1.25*s,.8,5,.28,OPAL)
		for side in [-1,1]:
			piece(side,25,1.25*s,1.3,1,.28,OPAL)
			piece(side,31-side,1.25*s,1.3,1,.28,OPAL)
			piece(1.1*side,38,1.25*s,.85,2.6,.28,OPAL)
			piece(0,38+1.6*side,1.25*s,1.8,1,.28,OPAL)

func starveil() -> void:
	# Indigo coif falling down the nape, capped by a folded peak and an opal diadem.
	piece(0,3,0,25,7,24,INDIGO)
	piece(0,-6,-11,25,12,4,INDIGO)
	piece(0,-12,-12,23,1.5,3,IRIS)
	piece(0,7,-1,21,3,19,'503479')
	piece(0,9.5,-4,16,3,15,'62408b')
	piece(0,12,-8,11,3,12,IRIS)
	piece(0,13,-14,7,3,8,'62408b')
	piece(0,12,-19,5,3,4,INDIGO)
	piece(0,10,-21,3,3,3,GOLD)
	piece(0,7,-21,2,3,2,OPAL)
	piece(0,.6,0,26,2.5,25,GOLD)
	piece(0,1.8,0,26.2,.6,25.2,EDGE)
	for s in [-1,1]:
		piece(12*s,-5,0,2.4,11,22,INDIGO)
		piece(12.7*s,-4.5,8.5,2.5,10,6,'62408b')
		piece(13*s,-9,8.6,3,2,6.4,GOLD)
		piece(13*s,-11,8,1,3,2,OPAL)
		# Raised gold prongs sweep outwards from the temples.
		piece(13*s,3,7,2.5,6,4,GOLD)
		piece(14.5*s,6,7,2,5,3,EDGE)
		piece(15.5*s,9,7,1.5,3,2,OPAL)
		piece(8*s,1,12.6,2,1.6,.8,IRIS)
		piece(4*s,2,12.6,3,1.7,1,EDGE)
	piece(0,2,13,6,5,2,GOLD)
	piece(0,3,13,2,8,2.2,EDGE)
	piece(0,2,14.2,3,4,1,OPAL)
	piece(0,2,14.7,1.5,2,.5,'ecfffe')

const IRON='343545'
const FORGED='65667a'
const COPPER='bb5830'
const BRASS='ffb967'

func redress() -> void:
	# A single-edged falchion. A brass knuckle bow returns to the pommel;
	# the heavy clipped point flares away from the copper-backed spine.
	hilt(7,'762923')
	piece(0,0,0,5,2,4.2,COPPER)
	piece(-3,1,0,5,1.7,2.3,BRASS)
	piece(-6,3,0,3,4,2.5,COPPER)
	piece(-8,8,0,2,8,2,BRASS)
	piece(-7.5,13,0,3,4,3,COPPER)
	piece(0,15,0,15,2.8,3.6,COPPER)
	piece(0,14,0,15.5,1,3.9,BRASS)
	piece(7,13,0,3,4,3,COPPER)
	piece(8,11,0,2,2,2,BRASS)
	piece(0,18,0,7,4,3,IRON)
	piece(0,30,0,6,22,2.4,FORGED)
	piece(-1,40,0,8,6,2.2,FORGED)
	piece(-2,44,0,6,3,2,FORGED)
	piece(-3,46.5,0,4,3,1.8,SILVER)
	piece(-4,49,0,2,2,1.6,SILVER)
	piece(-3.5,28,0,2,18,1.9,SILVER)
	piece(-4.5,37,0,2,4,1.8,'f6f3d7')
	piece(-5.5,42,0,2,9,1.6,SILVER)
	piece(2.5,30,0,1.3,25,2.55,COPPER)
	for s in [-1,1]:
		piece(0,15,2*s,5.5,5,1,IRON)
		piece(0,15,2.5*s,3.5,3.5,.6,FIRE)
		piece(0,15,2.85*s,2,2,.4,EDGE)
		piece(0,30,1.25*s,3.6,20,.4,IRON)
		piece(-1,41,1.15*s,4,4,.45,IRON)
		piece(-2,43,1.05*s,3,3,.5,IRON)
		piece(0,30,1.5*s,1.5,17,.32,'ed4322')
		piece(-1,39,1.45*s,1.5,3,.4,FIRE)
		piece(-2,42,1.35*s,1.5,3,.4,BRASS)
		for y in [21,23,25]: piece(.75,y,1.72*s,2.2,.8,.25,BRASS)

func ashwall() -> void:
	# A blackened cuirass with articulated skirt, stepped pauldrons and
	# a hammered copper portcullis over a red field.
	piece(0,1,0,22,17,14,IRON)
	piece(0,7,0,23,5,15,FORGED)
	piece(0,9.5,0,23.5,1,15.6,COPPER)
	for i in 3:
		piece(0,-3-i*2.5,0,22+i,2.6,15+i*.5,FORGED if i==1 else IRON)
		piece(0,-4-i*2.5,0,22.5+i,.75,15.4+i*.5,COPPER)
	for s in [-1,1]:
		for i in 3:
			var x:float=s*(15.5+i*1.5)
			var y:float=9-i*4.2
			piece(x,y,0,11,5,16-i,IRON if i!=1 else FORGED)
			piece(x,y-1.8,0,11.6,1.3,16.6-i,COPPER)
			piece(x,y-2.4,0,11.8,.45,16.8-i,BRASS)
			piece(x+3*s,y+.75,8-i*.5,1.5,1.5,1,BRASS)
		piece(16*s,12,0,8,2,13,FORGED)
		piece(17*s,13,0,4,1,12,COPPER)
		piece(8*s,2,7,2,9,2,COPPER)
		piece(8*s,4,8,1.4,1.4,.8,BRASS)
		piece(0,3,7.8*s,10,10,1.5,RED)
		piece(0,-2,7.8*s,6,2,1.7,RED)
		for x in [-3,0,3]: piece(x,3,8.8*s,1.4,7 if x else 9,.8,BRASS)
		for y in [2,5]: piece(0,y,9.2*s,9,1,.5,EDGE)