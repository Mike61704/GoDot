extends RefCounted
const Builder=preload('res://scripts/bastion.gd')
const IDS=[700,701,702,703,704,705,706,707,708,709,710,711,712,713,714,715,716,717,718,719,720,721]
static var cache:={}

static func model(id:int)->Mesh:
	if cache.has(id): return cache[id]
	var m:=Builder.new()
	m.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stone:=id%2==1
	var base:='76737a' if stone else '794729'
	var trim:='aaa598' if stone else 'ba7941'
	if id<=705:
		m.box(Vector3(0,.75 if id>=704 else .25,0),Vector3(1,.5,1),base)
		if id<704:
			m.box(Vector3(-.25,.75,-.25 if id<702 else 0),Vector3(.5,.5,.5 if id<702 else 1),trim)
			if id>=702: m.box(Vector3(.25,.75,-.25),Vector3(.5,.5,.5),trim)
		for i in 4:
			m.box(Vector3(0,.75 if id>=704 else .25,-.375+i*.25),Vector3(1.001,.48,.235),trim if i%2 else base)
	elif id<=709:
		var vertical:=id>=708
		m.box(Vector3(0,.5,0),Vector3(.4,1,.4) if vertical else Vector3(1,.4,.4),base)
		for s in [-.42,.42]:
			m.box(Vector3(0,.5,0)+(Vector3.UP if vertical else Vector3.RIGHT)*s,Vector3(.56,.15,.56) if vertical else Vector3(.15,.56,.56),trim)
	elif id<=717:
		var palette:= ['be7e32','d59a45','e1b55e','ac672b'] if stone else ['3f4859','566278','6b7887','495669']
		for i in 8:
			for j in 8:
				var row:=i
				if id in [712,713]: row=maxi(i,j)
				if id in [714,715]: row=mini(i,j)
				if id in [716,717]: row=7-mini(i,7-i)
				var h:=(8-row)*.125
				var p:=Vector3(j*.125-.4375,h-.0625,i*.125-.4375)
				m.box(p,Vector3(.125,.125,.125),palette[(row*3+j/2)%4])
				if h>.125:
					var depth:=h-.125 if id in [716,717] else .0625
					m.box(Vector3(p.x,h-.125-depth*.5,p.z),Vector3(.125,depth,.125),'864d2c')
	elif id==721:
		preload('res://scripts/eave_mount.gd').slate(m,.5)
		for x in [-.3,.3]:
			for step in 4:
				var h := (step+.5)*.109375
				m.box(Vector3(x,h*.5,.375-step*.25),Vector3(.12,h,.25),'915633')
	elif id==718:
		for i in 8:
			m.box(Vector3(0,.88,.125*i-.4375),Vector3(1,.24,.125),'935332' if i%2 else 'ae6735')
		for x in [-.37,.37]: m.box(Vector3(x,.66,0),Vector3(.12,.2,1),'603821')
	elif id==719:
		for i in 4:
			m.box(Vector3(0,.125+.25*i,0),Vector3(1-.25*i,.25,.32),'bc7e43' if i%2 else '965832')
	else:
		for i in 4:
			for x in [-.31,.31]: m.box(Vector3(x,.125+.25*i,0),Vector3(.38,.25,.5),'878381' if i%2 else 'a8a096')
			if i in [0,3]: m.box(Vector3(0,.125+.25*i,0),Vector3(.24,.25,.5),'c4bba4')
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	m.surface.set_material(mat)
	m.surface.index()
	cache[id]=m.surface.commit()
	return cache[id]
