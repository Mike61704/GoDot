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
	stair()

static func model(id:int) -> Mesh:
	if cache.has(id): return cache[id]
	var m:=new()
	m.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	match id:
		730: m.turret()
		731: m.stair()
		732:
			m.box(Vector3(0,.14,0),Vector3(.98,.28,.38),'864a30')
			m.box(Vector3(0,.27,0),Vector3(1,.06,.42),'bb8454')
			for i in 7:
				var pos:=Vector3((i-3)*.13,.37+.035*(i%3),.06 if i%2 else -.06)
				m.box(pos,Vector3(.17,.2,.19),'527441')
				m.box(pos+Vector3.UP*.13,Vector3(.12,.11,.12),['ffcf59','eb6451','f5eaca'][i%3])
		733:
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
				m.box(Vector3(.14*(i-3),.2+h*.5,.14),Vector3(.145,h,.19),'ff8831' if i%2 else 'ffd45c')
		735:
			m.box(Vector3(0,1.85,0),Vector3(.8,.1,.12),'68432d')
			m.box(Vector3(0,1.59,0),Vector3(.045,.5,.045),'3a3330')
			m.box(Vector3(0,1.15,0),Vector3(.29,.41,.29),'ffd685')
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
	return cache[id]
