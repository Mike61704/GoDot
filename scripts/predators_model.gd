extends RefCounted
## +X forward. Dimensions below in pelt units (20 per metre on the wolf).
## Bake one coloured surface per joint, shared by every instance of a species.
const KINDS = ['wolf','bear','coyote','alligator']
const INK='201c24'
const IVORY='fff0c9'
static var meshes:={}
var parts:={}
var current:MeshInstance3D
var unit:=.05
var fur:='818895'
var ridge:='464959'
var bib:='e5d9bd'
var shade:='616674'
var kind:String

func joint(parent:Node3D,label:String,x:float,y:float,z:=0.0) -> MeshInstance3D:
	current=MeshInstance3D.new()
	current.name=label
	current.position=Vector3(x,y,z)*unit
	parent.add_child(current)
	if meshes.has(kind): current.mesh=meshes[kind][label]
	else: parts[current]=[]
	return current

func block(x:float,y:float,z:float,w:float,h:float,d:float,tint:String):
	if not meshes.has(kind): parts[current].append([Vector3(x,y,z)*unit,Vector3(w,h,d)*unit*.5,Color(tint).srgb_to_linear()])

func bake():
	if meshes.has(kind): return
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.roughness=.93
	meshes[kind]={}
	for part in parts:
		var st:=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_material(mat)
		for b in parts[part]:
			st.set_color(b[2])
			for n:Vector3 in [Vector3.UP,Vector3.DOWN,Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
				var u:=Vector3.RIGHT if n.y else Vector3.UP
				var v:=u.cross(n)
				st.set_normal(n)
				for corner in [n-u-v,n+u-v,n+u+v,n+u+v,n-u+v,n-u-v]: st.add_vertex(b[0]+b[1]*corner)
		st.index()
		part.mesh=st.commit()
		meshes[kind][part.name]=part.mesh

func build(species:String) -> Node3D:
	kind=species
	var root:=Node3D.new()
	root.name=kind.capitalize()
	root.set_meta('predator',kind)
	if species=='alligator':
		reptile(root)
		bake()
		return root
	var bear:=kind=='bear'
	var lean:=kind=='coyote'
	if bear:
		unit=.061
		fur='865338'
		ridge='442e25'
		shade='623927'
		bib='c49264'
	elif lean:
		unit=.04
		fur='d29053'
		ridge='614434'
		shade='a35b34'
		bib='ffdfa4'
	var body:=joint(root,'Body',0,14)
	if bear:
		block(-2,-.4,0,20,12,12,fur)
		block(4,4,0,13,9,13,shade)
		block(5,8,0,9,3,10,fur)
		block(9,2,0,6,10,11,shade)
		for s in [-1,1]:
			for j in 4: block(10+j*.44,3-j,s*(4-j),2,2,2,bib)
			for j in 5: block(-9+j*2,4+j*.4,s*5.6,2.2,2,1.2,shade)
	elif lean:
		body.scale.z=.79
		block(-6,3,0,10,2,5,shade)
	block(0,0,0,19,8,8,fur)
	block(0,3.5,0,18,3,6,ridge)
	block(1,-3,0,14,3,7,bib)
	block(7,1,0,7,11,9,shade)
	block(10,0,0,3,9,7,bib)
	block(8,6,0,6,3,7,fur)
	for s in [-1,1]:
		for i in 4: block(-6+i*3,3.2-.55*(i%2),s*3.7,3,2.3,1,ridge if i%2 else shade)
		block(9,1,s*4.21,4,7,1.4,fur)
		block(10.1,0,s*4.4,2.1,5,1.6,bib)
	joint(body,'Tail',-9,2)
	if bear: block(-3,0,0,4,4,4,shade)
	else:
		for i in 5:
			block(-1-i*(2.4 if lean else 2),-i*(2.25 if lean else 1.45),0,3,4 if i<4 else 3,4 if i in [1,2,3] else 3,[shade,fur,fur,bib,ridge][i])
	var neck:=Node3D.new()
	neck.name='Neck'
	body.add_child(neck)
	neck.position=Vector3(8,3,0)*unit
	var head:=joint(neck,'Head',5,2)
	if bear: head.scale=Vector3(1.03,1.22,1.32)
	if lean: head.scale=Vector3(1.22,1,1)
	block(0,0,0,7,7,8,fur)
	block(-1,3,0,6,2,7,shade)
	block(5,-1,0,5,2.5,4.5,bib)
	block(5,.15,0,4,1,3,fur)
	block(7.3,-.4,0,1.6,1.8,3,INK)
	for s in [-1,1]:
		block(0,-1.4,s*3.7,6,3.3,2,bib)
		block(-2,.1,s*4,3,3,2,fur)
		if lean:
			block(-2.8,-1,s*4.8,3.4,2.4,1.8,bib)
			block(-3.6,-2,s*5.35,2.4,1.5,1.4,shade)
			block(1.5,0,s*4.2,2.6,1.1,.9,ridge)
		block(3,.6,s*3,1.5,2,2.4,ridge)
		block(3.6,.45,s*3.2,.6,1,1.5,'ffbd45')
		block(3.8,.45,s*3,.45,1,.55,INK)
		block(3,1.8,s*3.1,2,1,2.2,bib)
		if bear:
			block(-1,4,s*3.25,2.4,3,3,ridge)
			block(-1,5.6,s*3.25,2,.6,1.9,ridge)
			block(.3,4.4,s*3.25,.5,1.7,1.6,fur)
		else:
			for i in 3: block(-1,4+i*(2.1 if lean else 1.32),s*(2.6+i*.25),2,2.3,3.3-i,ridge)
			block(.1,5.6 if lean else 4.8,s*2.8,.4,4 if lean else 2,1.4,'c58677')
		block(6,-2.5,s*1.9,1,1.5,.8,IVORY)
	joint(head,'Jaw',2,-2)
	block(2.3,-.8,0,5.2,1.5,3.6,bib)
	block(2.5,-.1,0,4.7,.6,3.7,INK)
	block(2.6,.1,0,4,.5,2.5,'b85554')
	for s in [-1,1]:
		for f in [-1,1]:
			var label:String=('Front' if f>0 else 'Rear')+('Left' if s<0 else 'Right')
			var leg:=joint(body,label,f*6,0,s*(4.3 if bear else 3.2))
			if bear: leg.scale=Vector3(1.48,1,1.7)
			if lean: leg.scale.x=.76
			block(0,-2,0,5,8,3.5,shade)
			block(0,-6,0,3,4,2.7,fur)
			joint(leg,label+'Lower',0,-7)
			block(0,-3,0,2.4,6,2.5,shade if bear else bib)
			block(.65,-6,0,3.8,2,3,ridge if bear else bib)
			for toe in [-1,0,1]: block(2.5,-6.4,toe,1 if bear else .6,1,.6,IVORY if bear else ridge)
	bake()
	return root

func reptile(root:Node3D):
	unit=.043
	fur='526448'
	ridge='2d4235'
	shade='85904f'
	bib='d7c586'
	var body:=joint(root,'Body',0,6)
	block(0,0,0,24,7,13,fur)
	block(1,-2,0,23,5,12,bib)
	block(0,3,0,21,3,10,shade)
	for i in 7:
		for row in [-4,0,4]: block(-9+i*3,4.6,row,2,2,2,ridge if row else fur)
		for s in [-1,1]: block(-9+i*3,1,s*6.35,2,3,1,shade if i%2 else ridge)
	joint(body,'Tail',-11,0)
	for i in 8:
		block(-2-i*3,-i*.39,0,4,7-i*.64,11-i*1.3,fur if i%2 else shade)
		block(-2-i*3,3.5-i*.72,0,2,1.8,2,ridge)
	var neck:=Node3D.new()
	neck.name='Neck'
	body.add_child(neck)
	neck.position.x=unit*9
	var head:=joint(neck,'Head',4,0)
	block(0,1,0,9,6,12,fur)
	block(9,1,0,13,3,9,shade)
	block(10,.5,0,11,2,9.3,fur)
	for s in [-1,1]:
		block(1,4,s*4,5,3,3,ridge)
		block(2,4,s*4.6,4,1.5,2.3,'ffb72e')
		block(2.9,4,s*4.8,1,1.7,2.2,INK)
		block(14,2.6,s*2.8,2,1,1.6,ridge)
		for i in 6: block(4.7+i*2,-.9,s*4.4,1,1.6 if i%2 else 2.4,.8,IVORY)
	joint(head,'Jaw',2,-.8)
	block(6,-1.5,0,14,2.5,8.6,bib)
	block(6,-.3,0,13.8,.9,8,'a54d43')
	for s in [-1,1]:
		for f in [-1,1]:
			var label:String=('Front' if f>0 else 'Rear')+('Left' if s<0 else 'Right')
			var leg:=joint(body,label,f*7,0,s*5)
			block(0,-1,s*2,5,4,6,fur)
			joint(leg,label+'Lower',0,-2,s*4)
			block(0,-1,0,3,4,3,shade)
			block(1,-3,0,5,2,4,fur)
			for toe in [-1,0,1]: block(3.5,-3.4,toe*1.4,2,1,.8,IVORY)

static func attack(root:Node3D):
	var body:=root.get_node('Body') as Node3D
	var neck:=body.get_node('Neck') as Node3D
	var snarl:float=root.get_meta('snarl',0.0)
	var snap:float=root.get_meta('snap',0.0)
	neck.get_node('Head/Jaw').rotation.z=-.61*snarl
	if root.get_meta('predator')=='alligator':
		neck.rotation.z=.46*snarl+.04*snap
		body.get_node('Tail').rotation.y*=1.6
	elif root.get_meta('predator')=='bear':
		body.get_node('FrontRight').rotation.z+=.98*snarl+.4*snap
		neck.rotation.z+=.19*snarl-.22*snap
	else: neck.rotation.z+=.16*snarl-.18*snap
	body.position.x=-.1*snarl+.22*snap
	body.rotation.z+=.085*snarl-.08*snap