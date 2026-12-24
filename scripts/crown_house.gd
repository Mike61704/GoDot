extends RefCounted
const Kit = preload('res://scripts/house_kit.gd')
const Terraces = preload('res://scripts/crown_terraces.gd')
const Builder = preload('res://scripts/bastion.gd')
static var plaques := {}
const TRADES = {'Dyer':971,'Weaver':960,'Scrivener':980,'Chandler':977,
	'Mercer':961,'Goldsmith':967,'Binder':987,'Ropemaker':950}

static func dress(v,lot:Dictionary) -> MeshInstance3D:
	var bed:MeshInstance3D
	var c:Vector3=lot.c
	var f:int=lot.front
	var r:int=lot.r
	var yaw:=0.0 if f>0 else PI
	var rich:bool=lot.x>0
	if lot.tenant==Terraces.RUIN:
		v.prop(1125,c+Vector3(-2,0,-1*f),yaw,true)
		v.prop(1121,c+Vector3(1.7,0,-1*f),yaw,true)
		v.prop(1010,c+Vector3(-1.6,0,1.7*f))
		v.prop(1152,c+Vector3(1.66,0,1.55*f),yaw)
		for i in 4: v.prop(1003+i%2,c+Vector3(1.5+i*.4,0,(r+.63)*f))
		return null
	var height:=4*(r-2)
	var cover := (839 if r==5 else 834) if rich else (824 if lot.style==0 else 829)
	Kit.roof(v,c,r+1,height,cover,878 if rich else 876)
	v.prop(894,c+Vector3(-2,height+r-2,-1*f)).scale=Vector3(1,2,1)
	_door(v,lot.door,f,yaw)
	var step:Vector3 = lot.door+Vector3(0,0,.65*f)
	v.prop(524,step+Vector3(-1.05,1.63,0),yaw)
	_sign(v,step+Vector3(0,2.67,0),yaw,lot,rich)
	for i in lot.size+1:
		var floor_at:Vector3=c+Vector3.UP*4*i
		for s in [-1,1]:
			v.prop([869,868,874][lot.style] if rich else 872,floor_at+Vector3(s*(r-1),1,(r+.48)*f),yaw)
			v.prop(868 if rich else 872,floor_at+Vector3(s*(r+.48),1,1),s*PI/2)
		if rich and i>0:
			v.prop(873,floor_at+Vector3(0,1,(r+.48)*f),yaw)
		if i<lot.size:
			for n in 4:
				for x in [r-2,r-1]: Kit.half_step(v,floor_at+Vector3(x,n,(1+i-n)*f),yaw,true)
		if i>0:
			for z in range(i-3,i+1): v.prop(884,floor_at+Vector3(r-2.64,0,z*f),PI/2,true)
			v.prop((980 if rich else 960) if i==1 else 934,floor_at+Vector3(-r+1.9,0,0),yaw,true)
			v.prop(932,floor_at+Vector3(-r+1.9,0,1.2*f),yaw,true)
			v.prop(942 if i==1 else 900,floor_at+Vector3(-r+2,0,(-r+1)*f),yaw,true)
			v.prop(527,floor_at+Vector3(0,.01,0))
			v.prop([989,929,944][lot.style],floor_at+Vector3(-r+1.5,0,(r-1.45)*f),yaw+PI,true)
			if i==2:
				v.prop(931,floor_at+Vector3(0,0,3.95*f),yaw+PI,true)
				v.prop(994,floor_at+Vector3(-1.2,1.2,(r-.6)*f),yaw+PI)
		else:
			bed=v.prop(940 if rich else 516,c+Vector3(-r+1.3,0,-1.14*f),yaw,true)
			v.prop(901 if rich else 952,c+Vector3(-r+1.45,0,(r-1.18)*f),yaw+PI,true)
			if r==3:
				v.prop(TRADES.get(lot.tenant,518),c+Vector3(1.51,0,-1.28*f),yaw,true)
			else:
				v.prop(527,c+Vector3(0,.01,1.5*f))
				v.prop(TRADES.get(lot.tenant,900 if rich else 946),c+Vector3(-r+1.6,0,(-r+1.1)*f),yaw,true)
				v.prop(932,c+Vector3(-r+2.6,0,(r-1.4)*f),yaw,true)
				if r==5: v.prop(942,c+Vector3(1.65,0,-3.95*f),yaw,true)
			v.prop(979 if rich else 916,step+Vector3(-r+1,0,.29*f),yaw,true)
			v.prop([996,1085,1086][lot.style] if rich else 949,step+Vector3(r-1,0,.36*f),yaw,true)
		v.prop(524,floor_at+Vector3(-.77,1.7,(-r+.68)*f),yaw)
		v.lamp(floor_at+Vector3(0,2.33,-1*f),3.5,6)

	return bed

static func _door(v,point:Vector3,f:int,yaw:float):
	var leaf = v.prop(500,point+Vector3(-.5*f,0,.32*f),yaw)
	v.collider(leaf,Vector3(.5,1,0),Vector3(.98,2,.12))
	v.doors.append({node=leaf,point=point,yaw=yaw,manual=false,timer=0.0,open=false})

static func _sign(v,p:Vector3,yaw:float,lot:Dictionary,rich:bool):
	if not plaques.has(rich):
		var b := Builder.new()
		b.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		b.box(Vector3.ZERO,Vector3(2.42,.77,.15),'643b24')
		b.box(Vector3(0,0,.067),Vector3(2.28,.64,.07),'20454f' if rich else '43281f')
		for s in [-1,1]:
			b.box(Vector3(1.12*s,0,.105),Vector3(.055,.67,.03),'e5b54f' if rich else 'a07143')
			b.box(Vector3(0,.32*s,.1),Vector3(2.26,.04,.03),'e5b54f' if rich else 'a07143')
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		b.surface.set_material(mat)
		b.surface.index()
		plaques[rich] = b.surface.commit()
	var board:=MeshInstance3D.new()
	board.mesh=plaques[rich]
	board.position=p-Vector3.BACK*.08*lot.front
	board.rotation.y=yaw
	v.add_child(board)
	var text:=Label3D.new()
	board.add_child(text)
	text.position.z=.12
	text.text=lot.title+'\n'+('Charter • '+['Cottage','House','Manor'][lot.size] if lot.tenant=='' else lot.tenant)
	text.pixel_size=.0054
	text.font_size=38
	text.outline_size=4
	text.modulate=Color('ffe6ae')
	text.visibility_range_end=21
