extends RefCounted
## Shared roll, separate passes. Only the generator writes blocks, only Homes
## instantiates the trim. Local Y=0 is the paving block in the first pass.
const B=Blocks.Id
const Timber=preload('res://scripts/bastion.gd')
enum { MALT, KILN, BELLS }
const OAK='583125'
const GOLD='e3a447'
const LINEN='fff0c1'
static var models:={}
const BADGES=['Sheaf','Anvil','Chime']
const GLYPHS=[
	['000010000','010111010','011010110','001111100','010111010','001111100','000010000','000010000','000111000'],
	['000000000','000011110','111111111','011111110','000111100','000011000','000111100','001111110','000000000'],
	['000010000','000111000','001111100','001101100','001101100','011101110','111111111','000000000','000111000']]

static func _badge(m,kind:int):
	var dye:String=['24654f','9f2831','344888'][kind]
	m.box(Vector3(0,1.32,0),Vector3(1.98,.105,.16),OAK)
	for x in range(-5,6):
		var depth:=.028*cos(x*1.5)
		var cut:=.12*absi(x)
		m.box(Vector3(x*.145,cut*.5-.16,depth),Vector3(.148,2.92-cut,.055),GOLD if absi(x)==5 else dye)
		m.box(Vector3(x*.145,cut-1.56,depth+.01),Vector3(.147,.12,.062),GOLD)
		if absi(x)==5: continue
		for y in 9:
			if GLYPHS[kind][y][x+4]=='1': m.box(Vector3(x*.145,.72-.16*y,depth+.045),Vector3(.146,.161,.043),LINEN if y<2 else GOLD)

static func yard(site,village,kind:int):
	# Keep the miller's meeting place and the crofter's path along x=-3.
	if kind==BELLS:
		for x in range(3,11):
			for z in range(3,10):
				var walk:=x in [6,7] or z==6
				if site: site.put(x,0,z,B.ASHLAR if walk else B.GRASS)
				elif not walk and z not in [3,9] and (x+z)%2: village.prop(1002+posmod(x*z,8),Vector3(x,0,z))
		if village:
			village.prop(620,Vector3(6.5,0,6))
			for x in [4,9]: village.prop(519,Vector3(x,0,6),PI*.5)
		else:
			for x in range(3,11):
				for z in [3,9]:
					if x not in [6,7]: site.put(x,1,z,B.ASHLAR)
		return
	for x in range(-10,-3):
		for z in range(3,10):
			var court:=kind==KILN and z<=6
			var drain:=x==-8 and z!=6
			if site:
				site.put(x,0,z,B.WATER if drain else (B.COBBLESTONE if court else (B.PLANKS if z==6 else B.DIRT)))
			elif not drain and not court and z!=6:
				village.prop(1055 if kind==MALT else 1060,Vector3(x,0,z))
	if kind!=KILN: return
	if village:
		village.prop(538,Vector3(-5,0,5))
		village.prop(522,Vector3(-9,0,4))
		return
	for x in range(-10,-3):
		for z in range(3,6):
			if x in [-10,-4] and z!=4:
				for y in range(1,4): site.put(x,y,z,B.HEWN_OAK)
			site.put(x,4 if z!=4 else 5,z,B.OAK_SHINGLES)

static func lanes(site,village,kind:int):
	# Thread the gaps BETWEEN resident lots. Connect the rear stalls back
	# to the west workshop; do not narrow the horse road or guild entrances.
	var east:=kind==BELLS
	var lane:=11 if east else -11
	if village:
		for z in [-4,-9]:
			village.prop([539,522,528][kind],Vector3(lane+1,0,z))
		return
	for z in range(-13,-1):
		for x in range(lane-1,lane+2):
			site.put(x,0,z,B.GRAVEL if x==lane else [B.PLANKS,B.BRICK,B.ASHLAR][kind])
	for x in range(-23,lane+1): site.put(x,0,-12,B.GRAVEL)
	for z in range(-12,-9): site.put(-23,0,z,B.GRAVEL)
	if kind==MALT:
		for z in range(-12,-1): site.put(-20,0,z,B.GRAVEL)
	elif kind==KILN:
		for x in range(-24,-10):
			for z in [-2,-3]: site.put(x,0,z,B.COBBLESTONE)
	else:
		for x in range(2,20): site.put(x,0,-2,B.ASHLAR)

static func shop(site,village,cx:int,kind:int):
	if village:
		var p:=Vector3(cx,0,-7)
		var lantern=village.prop(524,p+Vector3(0,2.1,-1.37))
		var glow:=OmniLight3D.new()
		lantern.add_child(glow)
		glow.light_color=Color('ffb665')
		glow.light_energy=2.7
		glow.omni_range=4.2
		glow.position=Vector3(0,.16,.55)
		village.prop(527,p+Vector3.BACK).scale=Vector3(.61,1,.52)
		if kind==KILN:
			village.prop(532,p+Vector3(-1,0,.4),PI*.5)
			village.prop(533,p+Vector3(1,0,-.7),-PI*.5)
			village.prop(522,p+Vector3(-1,0,-1))
			village.prop(538,p+Vector3(2.75,0,3.7),PI*.5)
			return
		if kind==BELLS:
			detail(village,'Vesper',p+Vector3.UP*7.04)
			for side in [-1,1]:
				village.prop(519,p+Vector3(side,0,.41),PI*.5)
				village.prop(528,p+Vector3(side,0,-1))
			village.prop(520,p+Vector3(0,0,-1.14))
			return
		village.prop(536,p+Vector3(-1,0,0))
		village.prop(540,p+Vector3(1,0,-1))
		village.prop(539,p+Vector3(1,0,1))
		var sails:=detail(village,'Sails',p+Vector3(0,7.6,3.78))
		sails.rotation.z=.62
		village.prop(521,p+Vector3(-1,0,-1))
		village.prop(540,p+Vector3(.76,0,-.08))
		village.prop(540,p+Vector3(1.28,0,-.47))
		return
	for z in range(-4,-1):
		for x in range(-1,2): site.put(cx+x,0,z,B.COBBLESTONE if x else B.GRAVEL)
	if kind==KILN: return _forge(site,cx)
	if kind==BELLS: return _abbey(site,cx)
	# Projecting timber courses frame the sail axle and the loading door.
	for x in range(-2,3):
		for face in [-3,3]:
			site.put(cx+x,10,-7+face,B.OAK_SHINGLES)
			if absi(x)==2: site.put(cx+x,9,-7+face,B.HEWN_OAK)
			if cx+face>=-25: site.put(cx+face,10,-7+x,B.OAK_SHINGLES)
	for x in range(-2,3):
		for z in range(-2,3):
			var edge:=maxi(absi(x),absi(z))==2
			var corner:=absi(x)+absi(z)==4
			site.put(cx+x,0,z-7,B.PLANKS)
			if edge:
				for y in range(1,10):
					if x==0 and z==2 and y<=2: continue
					var id:=B.STONE_BRICKS if y<4 else B.LIMEWASH
					if y in [4,6,9]: id=B.TIMBER_FRAME
					if corner: id=B.HEWN_OAK
					if y in [2,5,8] and (z==0 or (abs(x)==1 and abs(z)==2)): id=B.GLASS
					site.put(cx+x,y,z-7,id)
			site.put(cx+x,4,z-7,B.HEWN_OAK)
			site.put(cx+x,10,z-7,B.HEWN_OAK)
			for y in range(11,13-absi(x)):
				if absi(z)==2: site.put(cx+x,y,z-7,B.TIMBER_FRAME)
			site.put(cx+x,13-absi(x),z-7,B.OAK_SHINGLES)

static func _forge(site,cx:int):
	# Low through-shed, stepped firebacks and paired unequal flues.
	for x in range(-2,3):
		for z in range(-2,3):
			site.put(cx+x,0,z-7,B.COBBLESTONE)
			if z==-2 or (absi(x)==2 and z<=0):
				for y in range(1,7-absi(z)):
					site.put(cx+x,y,z-7,B.STONE_BRICKS if y==1 else B.BRICK)
			if absi(x)==2 and z==2:
				for y in range(1,5): site.put(cx+x,y,z-7,B.HEWN_OAK)
			if z==2: site.put(cx+x,4,z-7,B.TIMBER_FRAME)
			site.put(cx+x,7-absi(z),z-7,B.OAK_SHINGLES)
	for s in [-1,1]:
		var h:int=10+2*s
		for y in range(4,h+1):
			for z in [-9,-8]:
				site.put(cx+2*s,y,z,B.STONE_BRICKS if y in [7,h-1] else B.BRICK)
				if y<=6: site.put(cx+s,y,z,B.BRICK)
		for z in range(-6,-3): site.put(cx+s*2,0,z,B.BRICK)

static func _abbey(site,cx:int):
	# Four open arches, a hanging bronze bell and a steep slate needle.
	for x in range(-2,3):
		for z in range(-2,3):
			var r:=maxi(absi(x),absi(z))
			site.put(cx+x,0,z-7,B.ASHLAR)
			if r==2:
				for y in range(1,11):
					var corner:=absi(x)+absi(z)==4
					if not corner and z!=-2 and y<4: continue
					if not corner and y in [6,7,8,9]: continue
					if not corner and y==4 and x*z==0 and z!=-2: continue
					site.put(cx+x,y,z-7,B.ASHLAR if y in [1,4,5,10] else B.STONE_BRICKS)
			site.put(cx+x,5,z-7,B.ASHLAR)
			if z==0: site.put(cx+x,10,z-7,B.HEWN_OAK)
			for y in range(15-2*r,17-2*r): site.put(cx+x,y,z-7,B.STONE_BRICKS)
	for y in [17,18]: site.put(cx,y,-7,B.HEWN_OAK)
	site.put(cx,19,-7,B.ASHLAR)

static func _bell(m):
	m.box(Vector3(0,1.61,0),Vector3(.27,1.22,.27),OAK)
	m.box(Vector3(0,1.02,0),Vector3(1.65,.27,.39),OAK)
	for j in 7:
		var r:=.62+pow(j/6.0,3)*.49
		for i in 16:
			var a:=TAU*i/16
			m.box(Vector3(sin(a)*r,.78-j*.23,cos(a)*r),Vector3(.425*r,.235,.14),GOLD if j in [1,5] else 'a7672b',a)
	m.box(Vector3(0,.69,0),Vector3(1,.26,1),GOLD)
	m.box(Vector3.ZERO,Vector3(.15,1.7,.15),OAK)
	m.box(Vector3(0,-.86,0),Vector3.ONE*.39,GOLD)

static func detail(village,label:String,p:Vector3) -> MeshInstance3D:
	if not models.has(label):
		var m:=Timber.new()
		m.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		match label:
			'Sails': _sails(m)
			'Vesper': _bell(m)
			_: _badge(m,BADGES.find(label))
		var mat:=StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo=true
		mat.roughness=.91
		m.surface.set_material(mat)
		m.surface.index()
		models[label]=m.surface.commit()
	var item:=MeshInstance3D.new()
	item.name=label
	item.mesh=models[label]
	item.position=p
	village.add_child(item)
	return item

static func _sails(m):
	m.box(Vector3(0,0,-.64),Vector3(.62,.62,1.58),OAK)
	m.box(Vector3(0,0,.22),Vector3(.46,.46,.16),GOLD)
	for i in 4:
		var axis:=Vector3.UP.rotated(Vector3.BACK,i*PI*.5)
		var side:=Vector3.RIGHT.rotated(Vector3.BACK,i*PI*.5)
		m.box(axis*2.3,axis.abs()*4.64+side.abs()*.16+Vector3.BACK*.2,OAK)
		for j in 7:
			var c:=axis*(1.29+.48*j)
			var width:=.72+j*.061
			m.box(c+side*(width*.5),axis.abs()*.47+side.abs()*width+Vector3.BACK*.064,LINEN if j!=5 else 'ad3830')
			m.box(c+axis*.23+side*(width*.48),axis.abs()*.055+side.abs()*(width+.25)+Vector3.BACK*.12,'995633')
