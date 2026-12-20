extends RefCounted
# Each brick is baked into one shared mesh. No per-brick scene nodes.
static var cache:={}
var surface:=SurfaceTool.new()
var cube:=BoxMesh.new()
func box(p:Vector3,size:Vector3,hex:String,yaw:=0.0) -> void:
	var rot:=Basis(Vector3.UP,yaw)
	var faces:=cube.get_faces()
	for i in range(0,faces.size(),3):
		var normal:=rot*Plane(faces[i],faces[i+1],faces[i+2]).normal
		for j in 3:
			surface.set_normal(normal)
			surface.set_color(Color(hex).srgb_to_linear())
			surface.add_vertex(p+rot*(faces[i+j]*size))

func stair() -> void:
	box(Vector3(0,2,0),Vector3(.42,4,.42),'696262')
	for i in 16:
		var angle:=TAU*i/16.0
		var step:=Basis(Vector3.UP,angle)*Vector3(0,.125+.25*i,.94)
		box(step,Vector3(.68,.25,1.56),'a49b86' if i%2 else '8e8576',angle)
		box(step+Vector3.UP*.126,Vector3(.68,.025,1.56),'b6ad99',angle)

func turret() -> void:
	var stone:=['767478','918b80','817d77','97938a','85868b']
	for row in 11:
		for i in 24:
			var angle:=TAU*(i+.5*(row%2))/24.0
			var sector:=mini(i,24-i)
			if row<5 and sector<=1: continue
			if row in [4,5,6] and i in [6,12,18]: continue
			if row==10 and i%2: continue
			var rim:=row in [0,8,10]
			var center:=Basis(Vector3.UP,angle)*Vector3(0,.2+row*.4,2.19)
			box(center,Vector3(.64,.4,.6 if rim else .48),'b4aa95' if rim else stone[(i*7+row*3)%5],angle)
	box(Vector3(0,2.02,2.22),Vector3(1.88,.3,.54),'bfb39c')
	for side in [-1,1]: box(Vector3(.86*side,.95,2.15),Vector3(.22,1.9,.56),'aea38e')
	# Sandstone arch stones and paired crimson pennants framing the doorway.
	for k in 7:
		box(Vector3((k-3)*.25,2.04,2.48),Vector3(.235,.38 if k==3 else .26,.11),'d1b992' if k==3 else 'a39785')
	for s in [-1,1]:
		var angle:float=s*.64
		var turn:=Basis(Vector3.UP,angle)
		box(turn*Vector3(0,3.38,2.54),Vector3(.81,.075,.09),'5a3824',angle)
		for k in 5:
			var h:=1.18-.12*absf(k-2)
			box(turn*Vector3(.118*(k-2),3.36-h*.5,2.53),Vector3(.119,h,.05),'9e2639' if k%2 else '792337',angle)
			box(turn*Vector3(.118*(k-2),3.41-h,2.56),Vector3(.118,.06,.024),'ecc56d',angle)
		for k in 3: box(turn*Vector3(0,2.93+.09*(k-1),2.57),Vector3(.31 if k==1 else .12,.09,.025),'edc46a',angle)
	stair()

static func model(id:int) -> Mesh:
	if cache.has(id): return cache[id]
	var flame:=new()
	if id in [734,735]: flame.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var m:=new()
	m.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	match id:
		730: m.turret()
		731: m.stair()
		732:
			m.box(Vector3(0,.14,0),Vector3(.98,.28,.38),'864a30')
			for i in 8: m.box(Vector3((i-3.5)*.12,.14,.186),Vector3(.112,.22,.028),'9c5b34' if i%2 else 'b87246')
			for x in [-.39,.39]: m.box(Vector3(x,.145,.2),Vector3(.045,.23,.02),'433631')
			m.box(Vector3(0,.27,0),Vector3(1,.06,.42),'bb8454')
			for i in 7:
				var pos:=Vector3((i-3)*.13,.37+.035*(i%3),.06 if i%2 else -.06)
				m.box(pos,Vector3(.17,.2,.19),'527441')
				m.box(pos+Vector3.UP*.13,Vector3(.12,.11,.12),['ffcf59','eb6451','f5eaca'][i%3])
		733:
			for side in [-1,1]:
				for j in 4:
					var x:float=side*(.43-.085*j)
					m.box(Vector3(x,.09,.04*(j%2)),Vector3(.094,.044,.079),'d6ac60')
					m.box(Vector3(x,1.855,0),Vector3(.033,.12,.09),'c99449')
			m.box(Vector3(0,1.88,0),Vector3(1,.06,.07),'ca9a56')
			for side in [-1,1]:
				for i in 4:
					var x:float=side*(.43-.085*i)
					m.box(Vector3(x,.93,.04*(i%2)),Vector3(.093,1.84,.07),'8c2536' if i%2 else 'ae4351')
					m.box(Vector3(x,.69,.075),Vector3(.1,.08,.048),'d4a858')
		734:
			m.box(Vector3(0,.55,-.28),Vector3(1.82,1.1,.22),'493e39')
			for side in [-1,1]:
				for i in 4: m.box(Vector3(side*.74,.15+.3*i,0),Vector3(.37,.29,.84),'82766a' if i%2 else '948777')
			m.box(Vector3(0,1.27,0),Vector3(1.98,.2,.94),'69402a')
			m.box(Vector3(0,.1,0),Vector3(1.9,.2,.9),'aa9881')
			for i in 7:
				var h:=.23+(i*5%4)*.12
				flame.box(Vector3(.14*(i-3),.2+h*.5,.14),Vector3(.145,h,.19),'ff8831' if i%2 else 'ffd45c')
				flame.box(Vector3(.14*(i-3),.27+h*.5,.14),Vector3(.072,h,.08),'ff7328')
				m.box(Vector3(.15*(i-3),.32,.36),Vector3(.035,.23,.045),'362e31')
			for y in [.24,.39]: m.box(Vector3(0,y,.37),Vector3(1,.047,.055),'403739')
			for s in [-1,1]:
				m.box(Vector3(.73*s,1.11,.015),Vector3(.48,.115,.89),'c4ab90')
				m.box(Vector3(.73*s,.285,.015),Vector3(.47,.135,.89),'c4ab90')
			m.box(Vector3(0,1.42,0),Vector3(1.99,.105,.97),'995b35')
		735:
			m.box(Vector3(0,1.85,0),Vector3(.8,.1,.12),'68432d')
			m.box(Vector3(0,1.59,0),Vector3(.045,.5,.045),'3a3330')
			flame.box(Vector3(0,1.15,0),Vector3(.29,.41,.29),'ffd685')
			for y in [1.03,1.26,1.44]: m.box(Vector3(0,y,0),Vector3(.345,.025,.345),'95612e')
			m.box(Vector3(0,1.475,0),Vector3(.22,.064,.22),'ae7840')
			for y in [.93,1.37]: m.box(Vector3(0,y,0),Vector3(.39,.09,.39),'483731')
			for x in [-.15,.15]:
				for z in [-.15,.15]: m.box(Vector3(x,1.15,z),Vector3(.045,.4,.045),'60412a')
		_: return null
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.roughness=.88
	m.surface.set_material(mat)
	m.surface.index()
	cache[id]=m.surface.commit()
	if id in [734,735]:
		var ember:=StandardMaterial3D.new()
		ember.vertex_color_use_as_albedo=true
		ember.emission_enabled=true
		ember.emission=Color('ff9b35') if id==734 else Color('ffe493')
		ember.emission_energy_multiplier=.78
		flame.surface.set_material(ember)
		flame.surface.index()
		flame.surface.commit(cache[id])
	return cache[id]
