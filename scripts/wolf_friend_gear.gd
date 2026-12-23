extends RefCounted
## Both fittings follow the breathing/lunging torso. Use the same pelt scale and
## surface builder as the wild wolf: one cached mesh apiece, not a node per stud.
const Model=preload('res://scripts/predators_model.gd')
const BRASS='e9b458'
const EDGE='a6bbca'
const LEATHER='572b27'

static func fit(node:Node3D,armor:bool):
	var body:=node.get_node('Body')
	var m:=Model.new()
	if not body.has_node('Collar'):
		m.kind='bond_collar'
		m.joint(body,'Collar',0,0)
		m.block(9,1,0,3,11.6,10.9,'af302b')
		for side in [-1,1]:
			m.block(9,1,side*5.5,1.5,1.5,.45,BRASS)
			m.block(10.5,.9,side*5.4,.45,11.4,.48,LEATHER)
		m.block(11.6,-2.1,0,1,2.6,2.6,BRASS)
		m.block(12.1,-2.1,0,.4,1.4,1.4,'923c2d')
		m.bake()
	if not armor or body.has_node('Barding'): return
	m=Model.new()
	m.kind='bond_barding'
	m.joint(body,'Barding',0,0)
	m.block(-1,4.4,0,16,2.2,9,LEATHER)
	for i in 5:
		var x:=float(i)*3-6.5
		m.block(x,5.4,0,2.82,1.2,9.7,'627d93' if i%2 else '52647a')
		m.block(x,6,0,2.84,.55,1.5,EDGE)
	for s in [-1,1]:
		m.block(-.8,1.2,5*s,16.5,8.6,1.1,'263446')
		m.block(-.8,-3,5*s,16.6,.8,1.5,'9f3229')
		for i in 5:
			var x:=float(i)*3-6.5
			m.block(x,1.4,5.55*s,2.8,7.5,.85,'52647a' if i%2 else '738ca2')
			m.block(x,5,5.6*s,2.8,.7,1,EDGE)
			m.block(x,-1.4,6*s,.7,.7,.45,BRASS)
		m.block(4.8,1.1,6*s,4.8,6.4,1.1,LEATHER)
		m.block(4.8,1.1,6.5*s,4,5.6,.5,'ac342c')
		m.block(4.8,1.1,6.9*s,1.2,4,.5,BRASS)
		m.block(4.8,1.1,6.9*s,2.9,1.7,.55,BRASS)
	m.bake()

static func rest(node:Node3D):
	var body:=node.get_node('Body')
	body.position.y=.35
	body.get_node('Neck').rotation.z=-.61
	for side in ['Left','Right']:
		for end in ['Front','Rear']:
			var joint:String=end+side
			var leg:=body.get_node(joint)
			leg.rotation.z=-1.16 if end=='Front' else .97
			leg.get_node(joint+'Lower').rotation.z=2.4 if end=='Front' else -2.22
