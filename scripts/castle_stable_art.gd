extends 'res://scripts/village_homes.gd'

const Timber = preload('res://scripts/bastion.gd')
const Fauna = preload('res://scripts/fauna.gd')
const Oak := '653a27'
const Brass := 'e4ad50'
const Iron := '39353a'
static var frame: Mesh
var horses: Array[Node3D] = []
var keeper

func furnish(seed_id:int) -> void:
	if not frame: frame = _frame()
	var shell := MeshInstance3D.new()
	shell.mesh = frame
	add_child(shell)
	shell.scale.x = .8
	collider(self,Vector3(0,1.3,-.48),Vector3(3.78,2.6,3.49))
	collider(self,Vector3(0,2.95,-.5),Vector3(3.98,.39,3.9))
	for x in [-1.35,-.27]:
		var mare := Fauna.create('horse')
		add_child(mare)
		mare.position = Vector3(x,.04,-.09)
		mare.rotation.y = -PI/2+.07*x
		horses.append(mare)
	keeper = preload('res://scripts/townsfolk.gd').create('farmer',seed_id,624)
	add_child(keeper)
	keeper.position = Vector3(1.24,.04,.29)
	for x in [.77,1.52]: prop(539,Vector3(x,.04,-1.68))
	prop(539,Vector3(1.12,.9,-1.68),.09)
	prop(626,Vector3(.66,.04,-.78))
	prop(627,Vector3(.62,.04,.54),-.37).scale = Vector3.ONE*.77
	prop(540,Vector3(1.59,.87,1.01)).scale = Vector3.ONE*.61
	for x in [-1.83,.31,1.83]:
		prop(524,Vector3(x,1.78,1.32))
		lamp(Vector3(x,2.1,1.62),.76,3.2)
	for i in 3:
		var display := prop(640+i,Vector3.ZERO)
		Gear.fit(display,.58,Vector3((i-.5)*.96,.54,1.54))
	for i in 4:
		var label := Label3D.new()
		label.text = ['Horse','Saddle','Lasso','Feed'][i]
		label.font_size = 43
		label.pixel_size = .005
		label.modulate = Color('ffdf94')
		label.position = Vector3(i*.96-1.44,1,1.406)
		label.visibility_range_end = 18
		add_child(label)

func animate(t:float) -> void:
	keeper.pose(t)
	for i in horses.size():
		var phase := t*(1.2+.24*i)+i*2.4
		Fauna.pose(horses[i],phase,0,.24*maxf(0,sin(phase*.54)))

func _frame() -> Mesh:
	var m := Timber.new()
	m.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 16:
		m.box(Vector3((i-7.5)*.297,.022,-.48),Vector3(.294,.044,3.62),'95613a' if i%3 else '805031')
	for row in 10:
		m.box(Vector3(0,.18+.29*row,-2.18),Vector3(4.72,.285,.13),'8e5432' if row%2 else '80472c')
	for x in [-2.31,-1.03,.39,2.31]:
		for z in [-2.16,1.17]:
			m.box(Vector3(x,1.43,z),Vector3(.166,2.86,.18),Oak)
			for y in [.17,1.23,2.47]: m.box(Vector3(x,y,z),Vector3(.19,.1,.205),Iron)
			m.box(Vector3(x,2.48,z+.11),Vector3(.057,.057,.03),Brass)
		for h in [.28,.66,1.07]: m.box(Vector3(x,h,-.48),Vector3(.09,.16,3.34),'995d37')
	for x in [-1.67,-.32]:
		for h in [.26,.62,1.02]: m.box(Vector3(x,h,1.18),Vector3(1.31,.15,.14),'ad7542')
		for i in 7:
			m.box(Vector3(x+(i-3)*.14,.27+.092*i,1.275),Vector3(.149,.13,.06),Oak)
	m.box(Vector3(1.37,.44,1.09),Vector3(1.91,.83,.46),Oak)
	m.box(Vector3(1.37,.82,1.06),Vector3(1.96,.1,.58),'bb8551')
	for i in 4:
		var x := (i-1.5)*1.2
		m.box(Vector3(x,1,1.32),Vector3(1.16,.39,.1),'ae7546')
		m.box(Vector3(x,1,1.38),Vector3(1.09,.32,.04),'532625')
		for s in [-1,1]: m.box(Vector3(x+s*.505,1,1.41),Vector3(.043,.043,.025),Brass)
	# A saddle peg, a brass hook through the coil, and a shelf for the feed.
	m.box(Vector3(-.6,.52,1.36),Vector3(.21,.13,.56),Oak)
	m.box(Vector3(.6,.77,1.47),Vector3(.08,.07,.35),Brass)
	m.box(Vector3(.6,.82,1.62),Vector3(.08,.13,.07),Brass)
	m.box(Vector3(1.8,.217,1.46),Vector3(.96,.08,.55),'aa7043')
	for x in [1.52,2.08]: m.box(Vector3(x,.14,1.45),Vector3(.11,.12,.42),Oak)
	# Pegged braces and twin gables above the stalls.
	for x in [-2.31,.39,2.31]:
		for i in 5:
			var width := .18+.094*i
			m.box(Vector3(x,2.34+i*.078,1.17),Vector3(width,.08,.14),Oak)
	for side in [-1,1]:
		m.box(Vector3(0,2.78,-.5+side*1.68),Vector3(4.94,.24,.28),Oak)
		for r in 8:
			var h := 2.96+r*.144
			var z: float = -.5+side*(1.82-r*.246)
			for col in 14:
				var shade: String = ['354655','43596a','526576','415365'][(col*3+r*5+col*r)%4]
				m.box(Vector3((col-6.5)*.354,h,z),Vector3(.352,.158,.314),shade)
			for end in [-1,1]:
				m.box(Vector3(end*2.33,h-.11,z),Vector3(.16,.19,.31),'9e6135')
				m.box(Vector3(end*2.29,2.83+.072*r,z),Vector3(.1,.15+.144*r,.25),'dbbf91')
	m.box(Vector3(0,4.1,-.5),Vector3(5,.18,.32),'794028')
	for end in [-1,1]:
		m.box(Vector3(end*2.31,3.58,-.5),Vector3(.18,1.62,.19),Oak)
		m.box(Vector3(end*2.31,4.4,-.5),Vector3(.21,.13,.22),Brass)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	m.surface.set_material(mat)
	m.surface.index()
	return m.surface.commit()