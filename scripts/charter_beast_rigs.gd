extends RefCounted
## +Z faces the player; 32 units per block. Bake each moving joint once per
## species. Fixed colors share a vertex-painted surface; the monster factory
## still supplies per-instance dyes, crest visibility and luminous eyes.
static var meshes:={}
var parts:={}
var stock:Dictionary
var faces:PackedVector3Array

func joint(parent:Node3D,label:String,x:float,y:float,z:float) -> MeshInstance3D:
	var part:=MeshInstance3D.new()
	part.name=label
	part.position=Vector3(x,y,z)/32
	parent.add_child(part)
	if stock.has(label): part.mesh=stock[label]
	else: parts[part]={}
	return part

func block(part:MeshInstance3D,color:String,x:float,y:float,z:float,w:float,h:float,d:float,tilt:=0.0):
	if part.mesh: return
	var dye:=color if color in ['Hide','Glow','Mantle'] else 'Paint'
	if not parts[part].has(dye):
		var mat:=StandardMaterial3D.new()
		mat.resource_name=dye
		mat.vertex_color_use_as_albedo=dye=='Paint'
		mat.roughness=.83
		var surface:=SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.set_material(mat)
		parts[part][dye]=surface
	var tool:SurfaceTool=parts[part][dye]
	if dye=='Paint': tool.set_color(Color(color).srgb_to_linear())
	var pose:=Transform3D(Basis(Vector3.BACK,tilt).scaled_local(Vector3(w,h,d)/32),Vector3(x,y,z)/32)
	for i in range(0,faces.size(),3):
		tool.set_normal(Plane(pose*faces[i],pose*faces[i+1],pose*faces[i+2]).normal)
		for j in 3: tool.add_vertex(pose*faces[i+j])

func build_beast(kind:String,colors:Dictionary,rng:RandomNumberGenerator) -> Node3D:
	if not meshes.has(kind):
		meshes[kind]={}
		faces=BoxMesh.new().get_faces()
	stock=meshes[kind]
	var rig:=Node3D.new()
	if kind=='wicker_wisp':
		colors.Hide=['b67136','b05828','c28b49'][rng.randi_range(0,2)]
		colors.Glow=['75ffcc','68efff','c4fc67'][rng.randi_range(0,2)]
		colors.Mantle=['238584','387068','547839'][rng.randi_range(0,2)]
		wisp(joint(rig,'Body',0,36,0))
	else:
		colors.Hide=['365363','414061','346060'][rng.randi_range(0,2)]
		colors.Glow=['ff6428','ff8931','ff4433'][rng.randi_range(0,2)]
		colors.Mantle=['a02533','712148','863433'][rng.randi_range(0,2)]
		revenant(joint(rig,'Body',0,34,0))
	for part in parts:
		var mesh:=ArrayMesh.new()
		for surface:SurfaceTool in parts[part].values():
			surface.index()
			surface.commit(mesh)
		part.mesh=mesh
		stock[String(part.name)]=mesh
	return rig

func wisp(body:Node3D):
	# A votive lantern: open basket, moving heart and a skirt of loose roots.
	var flame:=joint(body,'Flame',0,-3,0)
	block(flame,'Glow',0,0,0,8,10,8)
	block(flame,'f3ffcb',0,0,4,4,6,1)
	block(flame,'Glow',-2,6,0,3,4,4)
	for i in 8:
		var stave:=joint(body,'Reed%d'%i,0,-3,0)
		stave.rotation.y=(i+.5)*PI/4
		block(stave,'Hide',0,0,7,2,14,2,.14)
	for y in [-10,4]:
		block(body,'543323',0,y,0,14,3,14)
		block(body,'e4aa55',0,y,0,15,1,15)
	var root:=joint(body,'Roots',0,-11,0)
	block(root,'Hide',0,-2,0,8,4,8)
	block(root,'694027',1,-6,0,4,6,4,-.31)
	block(root,'Hide',4,-10,0,3,5,3,-.64)
	block(root,'Glow',6,-13,0,2,3,2)
	var head:=joint(body,'Head',0,6,1)
	block(head,'48271f',0,5,0,16,12,13)
	block(head,'Hide',0,11,0,18,3,15)
	block(head,'f3bf6c',0,6,7,3,10,3)
	block(head,'c48036',0,1,8,2,5,2)
	block(joint(head,'Crest',0,12,0),'Mantle',0,3,0,4,8,4,.3)
	for s in [-1,1]:
		# Split willow horns frame a carved owl mask.
		block(head,'Hide',s*8,14,0,4,10,4,-s*.5)
		block(head,'ebbc72',s*11,20,0,2,6,2,-s*.16)
		block(head,'ab6834',s*14,17,0,6,2,2,s*.31)
		block(head,'261e25',s*5,5,7,7,7,2)
		block(head,'Glow',s*5,5,8,4,3,1,s*.2)
		block(head,'f6cf82',s*6,9,8,10,2,2,s*.38)
		block(head,'Hide',s*8,2,6,3,8,3,-s*.32)
		var wing:=joint(body,'Wing%d'%s,s*6,2,-2)
		block(wing,'64402a',s*8,5,0,21,3,3,s*.65)
		block(wing,'e3ad59',s*17,12,0,9,2,2,s*.5)
		for j in 3:
			var x:int=s*(6+j*5)
			block(wing,'Mantle',x,j*3-2,0,5,12-j,2,-s*.19)
			block(wing,'163c42',x,j*3-8,0,4,5,2,-s*.19)
			block(wing,'94d17c',x,j*3-4,1,3,2,1)
		block(wing,'edb25e',s*9,-9,0,12,2,2,-s*.54)
		block(wing,'Mantle',s*11,-13,0,5,9,2,s*.52)
		block(root,'694027',s*6,-3,0,2,10,2,s*.25)


const IRON='252337'
const EDGE='978062'
const BRASS='d49a48'
const GILT='ffd889'

func revenant(body:Node3D):
	# A ruined shrine in plate: ribbed cuirass, torn stole, crossed chains,
	# a reliquary helm and an actual swinging chapel bell for a maul.
	block(body,IRON,0,5,0,24,24,16)
	block(body,'Hide',0,12,0,29,13,19)
	for i in 3:
		block(body,'Hide',0,3-i*4,0,25-i,4,18-i)
		block(body,EDGE,0,1-i*4,0,25-i,1,18-i)
	block(body,'492635',0,-8,0,26,4,18)
	block(body,BRASS,0,-8,10,7,5,2)
	block(body,'Mantle',0,-16,9,9,12,2)
	block(body,BRASS,0,-20,10,9,1,1)
	block(body,BRASS,0,10,11,7,7,3,PI/4)
	block(body,'Glow',0,10,13,4,4,2,PI/4)
	var head:=joint(body,'Head',0,19,2)
	block(head,IRON,0,7,1,17,15,15)
	block(head,'Hide',0,14,0,20,6,18)
	block(head,BRASS,0,12,1,21,2,18)
	block(head,'Hide',0,18,0,14,4,14)
	block(head,BRASS,0,15,10,4,4,2,PI/4)
	block(head,'dbbf90',0,5,9,12,10,3)
	block(head,IRON,0,6,11,4,4,1)
	for i in 3: block(head,IRON,(i-1)*3,1,11,1,4,1)
	var crest:=joint(head,'Crest',0,20,-1)
	block(crest,BRASS,0,3,0,3,9,4)
	block(crest,GILT,0,5,0,9,2,3)
	for s in [-1,1]:
		block(head,IRON,s*4,8,11,7,5,2)
		block(head,'Glow',s*4,8,12,4,2,1,s*.19)
		block(head,BRASS,s*5,11,11,10,2,3,s*.23)
		block(head,'Hide',s*9,4,6,4,15,7,-s*.12)
		block(head,BRASS,s*10,16,0,3,10,4,-s*.2)
		block(head,GILT,s*12,22,0,2,5,3)
		block(body,'Mantle',s*8,0,-11,15,39,3,-s*.1)
		block(body,BRASS,s*8,14,10,15,2,2,s*.47)
		block(body,'Mantle',s*9,7,10,5,11,1)
		block(body,GILT,s*9,3,11,5,1,1)
		block(body,BRASS,s*9,-8,10,2,3,2)
		for j in 3: block(body,GILT,s*(5+j*3),13+j*1.5,11,2,3,2)
		var side:='Right' if s==-1 else 'Left'
		var leg:=joint(body,side+'Leg',s*7,-8,0)
		block(leg,IRON,0,-7,0,10,15,12)
		block(leg,'Hide',0,-8,5,11,9,6)
		block(leg,EDGE,0,-8,8,6,6,2,PI/4)
		var shin:=joint(leg,side+'Shin',0,-12,0)
		block(shin,'Hide',0,-4,0,10,10,11)
		block(shin,BRASS,0,-2,0,11,2,12)
		block(shin,IRON,0,-11,2,12,6,17)
		block(shin,EDGE,0,-10,8,12,5,7)
		var arm:=joint(body,side+'Arm',s*18,13,0)
		block(arm,IRON,s*2,-10,0,9,23,10,s*.14)
		block(arm,'Hide',s,-1,0,16,12,18)
		block(arm,BRASS,s,-5,0,17,3,19)
		block(arm,IRON,s,0,9,12,4,2)
		for stud in [-1,0,1]: block(arm,BRASS,s+4*stud,0,10,2,2,1)
		block(arm,'Mantle',s*6,-7,5,4,8,4)
		block(arm,'Mantle',s*7,-12,5,2,5,4)
		block(arm,'Hide',s,6,0,12,5,14)
		block(arm,BRASS,s*4,10,0,4,8,5,-s*.3)
		block(arm,GILT,s*6,15,0,2,4,3)
		block(arm,'Hide',s*4,-15,2,12,11,13)
		block(arm,BRASS,s*4,-18,2,13,3,14)
		block(arm,IRON,s*5,-22,4,10,8,10)
		for finger in 3: block(arm,EDGE,s*5+3*(finger-1),-22,9,2,6,2)
	var weight:=joint(body.get_node('RightArm'),'Bell',-5,-22,5)
	block(weight,BRASS,0,-4,0,4,9,4)
	block(weight,'986038',0,-8,0,14,5,14)
	block(weight,BRASS,0,-13,0,17,9,17)
	block(weight,GILT,0,-10,0,18,1,18)
	block(weight,'a46430',0,-17,0,20,4,20)
	block(weight,GILT,0,-19,0,23,3,23)
	block(weight,IRON,0,-21,0,19,2,19)
	block(weight,'Glow',0,-23,0,6,4,6)
	for i in 4:
		var rune:=joint(weight,'Mark%d'%i,0,-14,0)
		rune.rotation.y=i*PI/2
		block(rune,'75412a',0,0,9,5,5,2,PI/4)
		block(rune,'Glow',0,0,10,3,3,1,PI/4)

static func idle(actor,body:Node3D,kind:String,t:float):
	var gait:Vector2=actor.get_meta('gait',Vector2.ZERO)
	if kind=='wicker_wisp':
		body.position.y=36.0/32+.086*sin(t*1.6)
		body.get_node('Flame').position.y=(-3+sin(t*3))/32
		body.get_node('Head').rotation.z=sin(t)*.14
		body.get_node('Roots').rotation.x=-.38*gait.y+cos(t*1.8)*.24
		for s in [-1,1]:
			body.get_node('Wing%d'%s).rotation.y=s*(.36+sin(t*4)*.43)
	else:
		body.get_node('Head').rotation.y=sin(t*.65)*.19
		body.get_node('RightArm').rotation.x=-.36+.04*sin(t)
		body.get_node('LeftArm').rotation.x=-.17-.06*sin(t)
		body.get_node('RightArm/Bell').rotation.x=.29+sin(t*1.7)*.12
		preload('res://scripts/stride.gd').apply(actor,body,t,false)
