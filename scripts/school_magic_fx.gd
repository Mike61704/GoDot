extends MultiMeshInstance3D
## One depth-tested voxel batch per cast. A stopped LivingWorld clock freezes
## both the geometry and the healing rhythm, including under a paused sheet.
const GOLD := Color('ffbb49')
const IVORY := Color('fffbd4')
const MINT := Color('52ffbf')
const ICE := Color('74eaff')
var start:float
var key:String
var radius:float
var count:int
var power:float
var spread:float

func _init(spell:String, rank:int, now:float, reach:float, half_angle:float):
	start = now
	key = spell
	radius = reach
	spread = half_angle
	power = .8+.1*rank
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var cube := BoxMesh.new()
	cube.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = cube
	multimesh.custom_aabb = AABB(Vector3.ONE*-8,Vector3.ONE*16)
	multimesh.instance_count = {'heal':80,'ward':256,'fire':320,'frost':256}[key]
	update_cast(now)

func _voxel(p:Vector3, size:Vector3, tint:Color, alpha:float, basis:=Basis.IDENTITY):
	multimesh.set_instance_transform(count,Transform3D(basis.scaled_local(size),p))
	multimesh.set_instance_color(count,Color(tint.srgb_to_linear(),alpha))
	count += 1

func update_cast(now:float) -> bool:
	var age := now-start
	if age >= (8.0 if key=='ward' else .78): return false
	count = 0
	var t := age/.78
	match key:
		'heal': _wings(t)
		'ward': _sanctuary(age)
		'fire': _fan(t)
		'frost': _nova(t)
	multimesh.visible_instance_count = count
	return true

# A pair of gilt, feathered sunbursts lifts past the periphery. The reticle
# stays open even at the crest of the gesture.
func _wings(t:float):
	var fade := 1-smoothstep(.46,1,t)
	for side:int in [-1,1]:
		var c := Vector3(side*(.35+.16*t),-.27+.41*t,-.83)
		for i in 7:
			var wing := Basis(Vector3.BACK,side*(.8-i*.27-.38*t))
			var length := (.035+i*.017)*power
			var pos := c+wing.x*side*(.069+length*.5)
			_voxel(pos,Vector3(length,.014,.01),GOLD,fade*.8,wing)
			_voxel(pos+wing.x*side*length*.51,Vector3(.015,.014,.012),IVORY,fade,wing)
		_voxel(c,Vector3(.079,.079,.01),GOLD,fade*.46,Basis(Vector3.BACK,PI/4))
		for angle in [0,PI/2]:
			_voxel(c,Vector3(.018,.083,.012),IVORY,fade,Basis(Vector3.BACK,angle))
		for i in 18:
			var p := Vector3(side*(.25+.4*absf(sin(i*5.2+t))),-.36+.7*t+.23*cos(i*2.34),-.84)
			_voxel(p,Vector3.ONE*(.007+.006*sin(i+t*8)),MINT if i%3 else IVORY,fade,Basis(Vector3.BACK,PI/4))

func _sanctuary(age:float):
	var phase := fmod(age,2.0)*.5
	var glow := .54+.46*pow(cos(phase*PI),6)
	for i in 64:
		var b := Basis(Vector3.UP,TAU*i/64)
		var p := b.z*radius+Vector3.UP*.045
		_voxel(p,Vector3(.352,.025,.056),MINT,glow,b)
		_voxel(p-b.z*.32,Vector3(.23,.02,.03),IVORY,glow*.86,b)
		if i%8==0:
			# Eight pointed petals inside the boundary.
			for side:int in [-1,1]:
				var foot := b.z*1.68 + b.x*side*.68 + Vector3.UP*.036
				var head := b.z*2.94 + Vector3.UP*.036
				_voxel((foot+head)*.5,Vector3(.047,.02,1.43),GOLD,.82*glow,b.rotated(Vector3.UP,-side*.495))
			_voxel(b.z*2.52+Vector3.UP*.055,Vector3(.18,.025,.18),IVORY,glow,b.rotated(Vector3.UP,PI/4))
			var c := p-b.z*.16+Vector3.UP*(.33+.055*sin(age*PI))
			_voxel(c,Vector3(.25,.25,.04),MINT,.48,b.rotated(b.z,PI/4))
			_voxel(c,Vector3(.064,.26,.055),IVORY,glow,b)
			_voxel(c,Vector3(.22,.064,.055),IVORY,glow,b)
		elif i%2==0:
			var life := fmod(phase+i*.37,1.0)
			_voxel(p+Vector3.UP*life*1.4,Vector3(.034,.092,.034)*power,MINT,1-life,b)
		if i%2==1:
			var r := radius*(1-phase)
			_voxel(b.z*r+Vector3.UP*.06,Vector3(.19*r,.025,.06),MINT,.6*(1-phase),b)

# Lobes roll outward, then the hot edge breaks into floating cinders.
func _fan(t:float):
	var fade := 1-smoothstep(.31,1,t)
	var front := radius*(1-.76*pow(1-t,4))
	for i in 21:
		var b := Basis(Vector3.UP,spread*(i*.1-1))
		var flicker := sin(i*4.2+t*12)
		var distance := front*(.94+.06*cos(i*3.75))
		var height := (.58+.29*flicker)*power
		for j in 4:
			var r := distance*(1-.176*j)
			var c := -b.z*r+Vector3.UP*(.13*sin(i*2+j*4+t*13)+t*t-.1)
			var tail := 1.0-j*.21
			var lean := b.rotated(b.x,.36+flicker*.21).rotated(b.z,sin(i*3+t*10)*.27)
			_voxel(c,Vector3(.087*r,height*tail,.23*r),Color('ff3307'),.5*fade*tail,lean)
			_voxel(c+Vector3.DOWN*.05,Vector3(.053*r,height*.58*tail,.19*r),Color('ffad17'),.78*fade*tail,lean)
			if j==0:
				_voxel(c+lean.y*height*.55,Vector3(.15,height*.62,.19),Color('ff6c0b'),fade,lean)
				_voxel(c,Vector3(.1,height*.48,.24),IVORY,fade,lean)
			var spark := c+Vector3.UP*(.25+t*(1.5+sin(i*5+j*2)))
			_voxel(spark,Vector3(.026,.063,.026),IVORY if j%2 else GOLD,fade,lean)

func _nova(t:float):
	var r := radius*(1-.79*pow(1-t,5))
	var fade := 1-smoothstep(.37,1,t)
	var gain := power*(.36+.64*sin(t*PI))
	for i in 48:
		var b := Basis(Vector3.UP,TAU*i/48)
		var p := b.z*r+Vector3.UP*.09
		_voxel(p,Vector3(.135*r,.05,.09),ICE,fade,b)
		var lean := b.rotated(b.x,.27+.25*sin(i*2.6))
		var height := gain*(1.24 if i%4==0 else .5+.22*cos(i*4))
		var tip := p+lean.y*height
		_voxel((p+tip)*.5,Vector3(.14,height,.16),Color('298bff'),fade*.84,lean)
		_voxel(tip,Vector3(.14,.16,.14),ICE,fade,lean.rotated(b.z,PI/4))
		_voxel(tip+Vector3.UP*(t*.85),Vector3.ONE*.068,Color.WHITE,fade,lean.rotated(b.z,t*4))
		if i%8==0:
			_voxel(b.z*r*.5+Vector3.UP*.05,Vector3(.09,.041,r),ICE,fade,b)
			for side:int in [-1,1]:
				for j in 2:
					var fork := b.rotated(Vector3.UP,side*PI/4)
					var base := b.z*r*(.4+.23*j)+Vector3.UP*.05
					_voxel(base+fork.z*r*.12,Vector3(.06,.04,.24*r),Color.WHITE,fade,fork)
