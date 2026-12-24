extends RefCounted
## Local -Z is seaward. All timberwork shares one surface and the planks
## share two continuous walking shapes, including the join to the causeway.
const Homes=preload('res://scripts/village_homes.gd')
const Infill=preload('res://scripts/crown_infill.gd')
const Signs=preload('res://scripts/city_market518.gd')
const Builder=preload('res://scripts/bastion.gd')
const PLANKS=['ad7747','b6804e','a67044','99633f','b87d4a']
const OAK='633a27'
const WALKWAY=AABB(Vector3(-1.5,-.28,-5.5),Vector3(3,.28,5))
const MARKET=AABB(Vector3(-11.5,-.28,-19.5),Vector3(23,.28,14))

static func build(live,port:Dictionary) -> void:
	var v:=Homes.new()
	port.houses=v
	v.name=port.title
	v.transform=Transform3D(Basis(port.heading,Vector3.UP,-port.out),port.base+Vector3.UP*.32)
	var b:=Builder.new()
	b.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 38:
		var z:=-.75-i*.5
		var spans:=1 if i<10 else 5
		var width:=3.0 if i<10 else 4.6
		for n in spans:
			var x:float=(n-(spans-1)*.5)*width
			b.box(Vector3(x,-.14,z),Vector3(width-.015,.28,.49),PLANKS[(i*3+n*2+i/4)%5])
	for deck:AABB in [WALKWAY,MARKET]: v.collider(v,deck.get_center(),deck.size)
	for s in [-1,1]:
		for z in [-1,-5]: _pile(v,b,1.37*s,z,1.0)
		b.box(Vector3(s*1.37,.84,-3),Vector3(.16,.16,4),OAK)
		for z in [-6,-10,-14,-19]: _pile(v,b,s*11.18,z,.77)
		for x in [2,6,9]: _pile(v,b,s*x,-19.1,.62)
		b.box(Vector3(s*1.37,1.75,-5),Vector3(.24,3.5,.24),OAK)
		v.prop(617,Vector3(s*1.37,3.5,-5))
		Infill.dress(v,Vector3(s*7.65,0,-10),1,'Harbour office' if s<0 else 'The Net Loft', 'Dockmaster' if s<0 else 'Net makers')
		_stall(live,v,b,port,s)
	b.box(Vector3(0,3.32,-5),Vector3(3.9,.26,.32),OAK)
	Signs._sign(v,Vector3(0,2.94,-4.81),0,port.title,'Quayside market')
	v.lamp(Vector3(0,2.6,-5),2.5,6)
	v.prop(1173,Vector3(-8,0,-17.7),PI,true)
	v.prop(1178,Vector3(7,0,-14.4),0,true)
	v.prop(1179,Vector3(9,0,-17.5),0,true).scale=Vector3.ONE*1.75
	v.lamp(Vector3(9,4.6,-17.5),3.2,9)
	for pos in [Vector3(-6,0,-16),Vector3(-7,0,-15),Vector3(7,0,-17)]:
		v.prop(521,pos,0,true)
		v.prop(522,pos+Vector3.RIGHT,0,true)
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	b.surface.set_material(mat)
	b.surface.index()
	var timbers:=MeshInstance3D.new()
	timbers.mesh=b.surface.commit()
	v.add_child(timbers)

static func _pile(v,b,x:float,z:float,h:float) -> void:
	var at:=Vector3(x,h,z)
	b.box(at-Vector3.UP*(h+3)*.5,Vector3(.31,h+3,.31),OAK)
	v.collider(v,at-Vector3.UP*h*.5,Vector3(.31,h,.31))
	for i in 3: b.box(at-Vector3.UP*(.12+.07*i),Vector3(.38,.055,.38),'d2a265')

static func _stall(live,v,b,port:Dictionary,s:int) -> void:
	var c:=Vector3(s*3.14,0,-13.8)
	var kind:='merchant' if s<0 else 'innkeeper'
	var key:String=port.key+'/'+kind
	var node:Node3D=live.People.create(kind,live.gen._seed,key.hash())
	v.add_child(node)
	node.position=c
	node.set('task',2)
	var title:='Trade goods' if s<0 else 'Provisions'
	port.vendors.append({node=node,kind=kind,key=key})
	for x in [-1.35,1.35]:
		for z in [-.8,1.0]: b.box(c+Vector3(x,1.34,z),Vector3(.14,2.68,.14),OAK)
	for i in 9:
		var shade:String='ffedb4' if i%2 else ('19827f' if s<0 else 'bb4030')
		for j in 6:
			b.box(c+Vector3((i-4)*.34,2.86-.12*absf(j-2.5),j*.4-.94),Vector3(.34,.16,.41),shade)
		b.box(c+Vector3((i-4)*.34,2.42,1.21),Vector3(.34,.3,.1),shade)
	b.box(c+Vector3(0,.42,.91),Vector3(2.8,.84,.55),OAK)
	b.box(c+Vector3(0,.85,.91),Vector3(2.92,.1,.66),'c68247')
	v.collider(v,c+Vector3(0,.45,.91),Vector3(2.8,.9,.55))
	v.prop(613 if s<0 else 612,c+Vector3(-.78,.9,.91))
	v.prop(617,c+Vector3(1,.9,.91))
	v.lamp(c+Vector3(1,1.45,.91),1.45,4)
	Signs._sign(v,c+Vector3(0,2.63,1.31),0,title,'Buy & sell')