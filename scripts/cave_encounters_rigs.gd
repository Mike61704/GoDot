extends RefCounted
## Articulated voxel models, 32 units per block. +Z is the biting edge.
static var shapes := {}

static func joint(parent:Node,label:String,x:float,y:float,z:float)->Node3D:
	var n:=Node3D.new()
	n.name=label
	n.position=Vector3(x,y,z)/32
	parent.add_child(n)
	return n

static func block(parent:Node,color:String,x:float,y:float,z:float,w:float,h:float,d:float,tilt:=0.0):
	var size:=Vector3(w,h,d)/32
	var key:=[color,size]
	if not shapes.has(key):
		var box:=BoxMesh.new()
		box.size=size
		var mat:=StandardMaterial3D.new()
		mat.resource_name=color
		mat.roughness=.83
		if color not in ['Hide','Glow','Mantle']: mat.albedo_color=Color(color)
		box.material=mat
		shapes[key]=box
	var part:=MeshInstance3D.new()
	part.mesh=shapes[key]
	part.position=Vector3(x,y,z)/32
	part.rotation.z=tilt
	parent.add_child(part)

static func build(kind:String)->Node3D:
	var rig:=Node3D.new()
	var mite:=kind=='silex_mite'
	var body:=joint(rig,'Body',0,9 if mite else 26,0)
	if mite: beetle(body)
	else: bell(body)
	return rig

static func beetle(body:Node3D):
	# Three overlapping flint plates, a copper seam and ivory shears.
	block(body,'312232',0,0,-1,16,8,20)
	for j in 3:
		block(body,'Hide',0,3-j,-9+j*6,15+j,7,6)
		block(body,'af6137',0,6-j,-7+j*6,14+j,2,2)
		block(body,'eac488',0,7-j,-9+j*6,3,2,4)
	block(joint(body,'Crest',0,7,-8),'eac488',0,2,0,2,6,3)
	var head:=joint(body,'Head',0,0,8)
	block(head,'Hide',0,0,1,15,10,7)
	block(head,'211a29',0,0,4,14,6,3)
	for s in [-1,1]:
		for j in 3:
			var leg:=joint(body,'Leg%d_%d'%[s,j],s*6,0,j*7-8)
			block(leg,'b46739',4*s,1,0,9,3,3,s*.31)
			block(leg,'443140',7*s,-3,0,3,12,3,s*.18)
			block(leg,'d6a46d',8*s,-8,1,3,2,4)
		block(head,'Glow',3*s,0,6,3,3,2)
		block(head,'Glow',6*s,2,5,2,2,2)
		block(head,'aa603e',5*s,4,4,7,2,3,s*.3)
		block(head,'ca8954',7*s,-3,6,4,5,6)
		block(head,'efd9af',6*s,-3,9,3,4,4)
		block(head,'fff0ce',4*s,-2,11,3,3,2)

static func bell(body:Node3D):
	# Hollow limestone bell on stilt legs; split jaws frame a single resonator.
	block(body,'293340',0,-2,0,13,17,10)
	for j in 3:
		block(body,'Hide',0,-7+4*j,1,16-j*2,3,12)
		block(body,'88bdae',0,-7+4*j,7,3+j*2,1,1)
	var head:=joint(body,'Head',0,8,2)
	block(head,'192539',0,3,1,14,14,10)
	block(head,'Hide',0,9,0,17,5,12)
	block(head,'5d877f',0,6,6,13,2,3)
	block(head,'Glow',0,2,6,6,6,2)
	block(head,'182838',0,2,7,2,5,1)
	block(joint(head,'Crest',0,11,0),'86c9bf',0,2,0,4,7,4)
	for s in [-1,1]:
		block(head,'ccd6bb',7*s,0,5,3,14,4,-s*.17)
		block(head,'98a78f',5*s,-7,6,3,6,3,-s*.32)
		block(head,'4c7a79',8*s,13,0,5,11,6,-s*.24)
		block(head,'91d5c8',10*s,19,0,3,6,4)
		block(head,'ceefe0',10*s,23,0,2,3,2)
		var leg:=joint(body,'Leg%d'%s,s*4,-9,0)
		block(leg,'293340',s, -7,0,4,15,5)
		block(leg,'Hide',s,-8,2,5,6,4)
		block(leg,'8ba297',s,-15,1,6,4,9)
		var arm:=joint(body,'Hammer%d'%s,s*9,2,0)
		block(arm,'455566',s,-6,0,4,14,5,s*.14)
		block(arm,'Hide',s,0,0,7,7,9)
		block(arm,'728d86',2*s,-14,1,7,11,8)
		block(arm,'bdd0b8',2*s,-18,2,8,4,10)
		block(arm,'Glow',2*s,-12,5,4,1,1)

static func strike(body:Node3D,mite:bool,t:float):
	var lift:=smoothstep(0,.7,t)
	var snap:=smoothstep(.7,1.06,t)
	var weight:=1.0-smoothstep(1.06,1.8,t)
	if mite:
		body.position.z=(-.12*lift+.39*snap)*weight
		body.get_node('Head').rotation.x=(-.5*lift+.74*snap)*weight
	else:
		body.get_node('Hammer1').rotation.x=(-2.4*lift+1.35*snap)*weight

static func pose(body:Node3D,mite:bool,t:float,gait:Vector2):
	body.position.z=0
	body.get_node('Head').rotation.x=.11*sin(t*1.7)
	var step:=gait.y*sin(gait.x)
	for s in [-1,1]:
		if mite:
			for j in 3:
				var leg:=body.get_node('Leg%d_%d'%[s,j]) as Node3D
				leg.rotation.y=.38*step*(1 if j==1 else -1)
				leg.position.y=.065*maxf(0,s*gait.y*cos(gait.x+j*PI))
		else:
			body.get_node('Leg%d'%s).rotation.x=s*.41*step
			body.get_node('Hammer%d'%s).rotation.x=-s*.28*step-.15+.08*sin(t)
