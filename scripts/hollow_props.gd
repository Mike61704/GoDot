extends RefCounted
const P=preload('res://scripts/writ_props.gd')
const S=preload('res://scripts/writ_sites.gd')
const Family=preload('res://scripts/writ_family.gd')
const IRON='393640'
const COPPER='af662e'
const SKY='59e6ef'
const HONEY='ffc456'

static func group(parent:Node3D,at:Vector3) -> Node3D:
	var n:=Node3D.new()
	parent.add_child(n)
	n.position=at
	return n

static func shine(n:Node3D,p:Vector3,size:Vector3,color:String) -> MeshInstance3D:
	var box:=P.block(n,p,size,color)
	box.mesh.material.emission_enabled=true
	box.mesh.material.emission=Color(color)
	box.mesh.material.emission_energy_multiplier=1.75
	return box

static func light(n:Node3D,height:float,color:String,radius:float) -> void:
	var lamp:=OmniLight3D.new()
	n.add_child(lamp)
	lamp.position.y=height
	lamp.light_color=Color(color)
	lamp.omni_range=radius
	lamp.light_energy=1.6
	lamp.distance_fade_enabled=true
	lamp.distance_fade_begin=16
	lamp.distance_fade_length=6

# A yoke, split oak uprights on iron feet, flared bronze bell and pull rope.
static func bell(parent:Node3D,at:Vector3) -> Node3D:
	var n:=group(parent,at)
	for s in [-1,1]:
		var x:float=s*.39
		P.block(n,Vector3(x,.12,0),Vector3(.21,.24,.66),IRON)
		P.block(n,Vector3(x,1,0),Vector3(.14,1.96,.15),P.OAK)
		P.block(n,Vector3(x*.79,1.65,0),Vector3(.085,.42,.09),COPPER).rotation.z=-s*.52
		for y in [.35,1.77]: P.block(n,Vector3(x,y,0),Vector3(.17,.095,.17),IRON)
		shine(n,Vector3(x,1.9,0),Vector3(.16,.085,.17),SKY)
	P.block(n,Vector3(0,1.82,0),Vector3(.99,.14,.18),P.OAK)
	for x in [-.39,0,.39]: P.block(n,Vector3(x,1.82,0),Vector3(.062,.064,.197),P.BRASS)
	P.block(n,Vector3(0,1.69,0),Vector3(.11,.24,.11),IRON)
	for i in 5:
		var width:float=[.27,.395,.43,.49,.61][i]
		P.block(n,Vector3(0,1.55-i*.11,0),Vector3(width,.115,width),'dc9c48' if i in [0,2,4] else COPPER)
	P.block(n,Vector3(0,1,0),Vector3(.15,.21,.15),IRON)
	for i in 4:
		var inset:=group(n,Vector3.ZERO)
		inset.rotation.y=PI*.5*i
		for s in [-1,1]:
			P.block(inset,Vector3(.051*s,1.37,.231),Vector3(.035,.163,.032),IRON).rotation.z=.66*s
		P.block(inset,Vector3(0,1.28,.253),Vector3(.058,.058,.028),P.LINEN).rotation.z=.785
	P.block(n,Vector3(0,.71,0),Vector3(.037,.39,.037),P.LINEN)
	P.block(n,Vector3(0,.49,0),Vector3(.21,.076,.082),P.BRASS)
	for i in 8:
		var angle:=TAU*i/8
		shine(n,Vector3(.4*sin(angle),.04,.4*cos(angle)),Vector3(.19,.045,.067),SKY).rotation.y=angle
	light(n,1.26,SKY,5)
	return n

static func ward(root:Node3D,p:Vector3,blue:bool,lit:bool) -> void:
	var n:=group(root,p)
	var color:=SKY if blue else HONEY
	P.block(n,Vector3.UP*.12,Vector3(.68,.24,.68),'535362')
	P.block(n,Vector3.UP*.48,Vector3(.42,.54,.42),'77727b')
	P.block(n,Vector3.UP*.79,Vector3(.63,.13,.63),COPPER)
	for s in [-1,1]:
		P.block(n,Vector3(.26*s,.94,0),Vector3(.073,.29,.54),IRON)
		P.block(n,Vector3(0,.94,.26*s),Vector3(.48,.29,.073),IRON)
	if not lit: return
	for i in (2 if blue else 1):
		shine(n,Vector3.UP*(.42+i*.14),Vector3(.435,.056,.435),color)
		var core:=group(n,Vector3(.215*i-(.1075 if blue else 0.0),1.12,0))
		core.rotation.z=-.14 if i else .14
		var width:=.129 if blue else .27
		shine(core,Vector3.ZERO,Vector3(width,.29,width),color)
		shine(core,Vector3(.019,.207,0),Vector3(width*.69,.17,width*.65),'2aa6d5' if blue else 'ff741a')
		shine(core,Vector3(.045,.339,0),Vector3(width*.37,.115,width*.37),'437aaa' if blue else 'eb4519')
		for y in [.24,.34]: shine(core,Vector3(-.109,y,.081),Vector3.ONE*.036,color)
	light(n,1.56,color,5.5)

static func press(root:Node3D,p:Vector3,full:bool) -> void:
	var n:=group(root,p)
	P.block(n,Vector3.UP*.38,Vector3(.64,.76,.61),P.OAK)
	for h in [.13,.73]: P.block(n,Vector3.UP*h,Vector3(.72,.12,.68),IRON)
	for s in [-1,1]: P.block(n,Vector3(s*.33,1,0),Vector3(.11,1.11,.16),P.OAK)
	P.block(n,Vector3.UP*1.49,Vector3(.87,.16,.22),COPPER)
	P.block(n,Vector3.UP*1.46,Vector3(.14,.7,.14),IRON)
	P.block(n,Vector3.UP*1.78,Vector3(.75,.057,.066),P.BRASS).rotation.y=-.39
	P.block(n,Vector3.UP*1.14,Vector3(.39,.13,.41),IRON)
	P.block(n,Vector3.UP*.81,Vector3(.54,.033,.61),P.LINEN).rotation.y=.24
	if full:
		shine(n,Vector3.UP*.9,Vector3(.29,.13,.29),HONEY)
		for s in [-1,0,1]: shine(n,Vector3(s*.108,.99,0),Vector3(.07,.099,.21),HONEY)
	light(n,1.9,HONEY,6)

static func lamp(actor:Node3D) -> void:
	var cage:=group(actor,Vector3(-.32,.88,.36))
	for y in [-.13,.13]: P.block(cage,Vector3.UP*y,Vector3(.19,.047,.17),COPPER)
	for x in [-.075,.075]: P.block(cage,Vector3.RIGHT*x,Vector3(.027,.26,.032),IRON)
	shine(cage,Vector3.ZERO,Vector3(.098,.18,.086),HONEY)
	light(group(cage,Vector3(0,0,.32)),.26,HONEY,3.6)

static func dress(live,q:Dictionary) -> Node3D:
	var root:=group(live,Vector3.ZERO)
	root.name='BellHollow'
	var len_path:int=q.trail.size()
	var last:=S.pos(q.trail.back())
	var approach:=S.pos(q.trail[-2])-last
	var face:=atan2(approach.x,approach.z)
	var rescue:bool=q.kind=='collier'
	for i in range(3,len_path-2,3):
		var at:=S.pos(q.trail[i])
		var back:bool=q.stage==3 or (q.get('latch')==1 and i>=len_path/3)
		var direction:=S.pos(q.trail[i-1 if back else i+1])-at
		var mark:=group(root,at)
		mark.rotation.y=atan2(direction.x,direction.z)
		for s in [-1,1]:
			shine(mark,Vector3(s*.105,.04,0),Vector3(.068,.036,.36),SKY if back else HONEY).rotation.y=-s*.69
		if i%12==3:
			var post:=group(mark,Vector3(.34,0,0))
			P.block(post,Vector3.UP*.19,Vector3(.088,.38,.088),P.OAK)
			P.block(post,Vector3.UP*.36,Vector3(.16,.092,.16),IRON)
			shine(post,Vector3.UP*.51,Vector3(.105,.24,.105),HONEY)
			light(post,.69,HONEY,4.8)
	if q.kind=='witness':
		for i in 2:
			var index:=len_path/3+i*6
			var stand:=group(root,S.pos(q.trail[index]))
			var open:bool=q.latch>=2-i
			P.block(stand,Vector3.UP*.39,Vector3(.34,.78,.38),P.OAK)
			P.block(stand,Vector3.UP*.79,Vector3(.41,.11,.44),IRON)
			var lever:=group(stand,Vector3.UP*.8)
			lever.rotation.z=1.03 if open else -.43
			P.block(lever,Vector3.UP*.3,Vector3(.09,.61,.09),COPPER)
			shine(lever,Vector3.UP*.59,Vector3(.16,.18,.16),SKY if open else HONEY)
			light(stand,1.62,SKY if open else HONEY,4)
		if q.stage<3:
			var gate:=group(root,last+approach*.5)
			gate.rotation.y=face
			for x in [-.44,-.2,.2,.44]: P.block(gate,Vector3(x,1.06,0),Vector3(.065,2.12,.085),IRON)
			for y in [.18,.83,2.02]: P.block(gate,Vector3.UP*y,Vector3(.98,.097,.12),COPPER)
			shine(gate,Vector3(0,.87,.09),Vector3(.19,.24,.087),SKY if q.stage==2 else HONEY)
		var clerk:=Family.person(live,root,q,'Kin0','merchant',S.pos(q.trail[len_path-1-int(q.cursor)]))
		clerk.rotation.y=face
		lamp(clerk)
		light(group(root,last+approach),1.85,HONEY,5)
	elif rescue:
		var jack:=group(root,S.pos(q.trail[len_path/3]))
		P.block(jack,Vector3.UP*.23,Vector3(.61,.46,.52),P.OAK)
		for x in [-.21,.21]: P.block(jack,Vector3(x,.24,0),Vector3(.072,.49,.54),IRON)
		if q.stage<2:
			P.block(jack,Vector3.UP*.91,Vector3(.093,1,.09),'af9475').rotation.z=.38
			shine(jack,Vector3(-.18,1.37,0),Vector3(.32,.13,.13),HONEY)
		light(jack,1.6,HONEY,4.5)
		if q.stage<3:
			var wreck:=group(root,last)
			wreck.rotation.y=face
			for i in 3:
				var beam:=group(wreck,Vector3(0,.14+.19*i,.26))
				beam.rotation.z=.15*i
				P.block(beam,Vector3.ZERO,Vector3(.94,.21,.29),P.OAK)
				P.block(beam,Vector3(.29-.22*i,0,0),Vector3(.062,.23,.305),IRON)
				P.block(beam,Vector3(-.16,.04,.152),Vector3(.29,.024,.018),'965832')
		var miner:=Family.person(live,root,q,'Kin0','blacksmith',S.pos(q.trail[len_path-1-int(q.cursor)]))
		miner.rotation.y=face
		lamp(miner)
		light(group(root,last),1.85,HONEY,5)
	else:
		for i in 2:
			var index:=len_path/3+i*6
			var at:=S.pos(q.trail[index])
			var pedestal:=group(root,at)
			var front:=S.pos(q.trail[index-1])-at
			pedestal.rotation.y=atan2(front.x,front.z)
			ward(pedestal,Vector3.ZERO,i==1,q.stage==1 or q.ward==i+1)
		var forge:=group(root,last)
		forge.rotation.y=face
		press(forge,Vector3.ZERO,q.stage<3)
	return root
