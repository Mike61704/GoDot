extends RefCounted
## Reuse the furnishings lathe (5 cm units) and the catalog flame shader.
const Furniture = preload("res://scripts/interiors47.gd")
const IRON := "49444a"
const EDGE := "81716a"
const BRASS := "bd8240"
static var meshes := {}

static func mount(parent:Node3D, plan:Dictionary) -> void:
	var group := Node3D.new()
	group.name = "VaultCandles"
	parent.add_child(group)
	# The other three corners contain decay props. Stay in the unoccupied
	# southeast bay of unlit rooms, or beyond the chain in wide chambers.
	for i:int in plan.rooms.size():
		if group.get_child_count()>=12: break
		var room:Vector3i = plan.rooms[i]
		if plan.switches.has(room) or i%4==2: continue
		if i%4==3 and plan.rooms.size()>16: continue
		var roll := posmod(hash([room,plan.style,i]),1000)
		var wide := i%4==0
		var stand := wide or (group.get_child_count()>1 and roll%3==0)
		var reach := 3.06+.02*(roll%9) if wide else 1.98+.01*(roll%5)
		var offset := Vector3(2,0,reach)
		var yaw := .18 if wide else PI*.25
		if i!=0 and roll%2:
			offset = Vector3(reach,0,2)
			yaw = PI*.5-yaw
		_place(group,i,Vector3(room)+Vector3(.5,0,.5)+offset,stand,yaw)

static func _place(group:Node3D, index:int, pos:Vector3, stand:bool, yaw:float) -> void:
	var item := MeshInstance3D.new()
	item.name = ("Stand" if stand else "Wax")+str(index)
	item.position = pos
	item.rotation.y = yaw
	if not meshes.has(stand): meshes[stand] = _build(stand)
	item.mesh = meshes[stand]
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	item.visibility_range_end = 23
	group.add_child(item)
	var glow := OmniLight3D.new()
	glow.position = Vector3(0,1.52,0) if stand else Vector3(0,.59,-.26)
	glow.light_color = Color("ffad62")
	glow.light_energy = .83
	glow.omni_range = 3.1
	glow.omni_attenuation = .72
	glow.distance_fade_enabled = true
	glow.distance_fade_begin = 12
	glow.distance_fade_length = 6
	item.add_child(glow)

static func _build(stand:bool) -> Mesh:
	var m := Furniture.new()
	m.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	m.lathe.radial_segments = 8
	m.lathe.rings = 0
	var wicks := PackedVector3Array()
	if stand:
		m.turn(0,0,0,4,1,IRON)
		m.turn(0,1,0,3.6,2.5,EDGE,1)
		m.turn(0,3,0,.78,22,IRON)
		for y in [4,12,17,23]:
			m.turn(0,y,0,1.55,1.3,IRON,.92)
			m.turn(0,y,0,1.57,.4,BRASS)
		for side in [-1,1]:
			# Forged arms and the returning scroll beneath each cup.
			m.box(3.5*side,15,0,8.4,.95,1,IRON,side*.56)
			m.turn(7*side,17,0,.58,4,EDGE)
			m.box(5.2*side,19,0,4,.7,.85,IRON,side*.52)
			m.turn(3.5*side,18,0,.72,.72,BRASS)
			_wax(m,wicks,7*side,21,0,5)
		_wax(m,wicks,0,25,0,6)
	else:
		# A puddle with overlapping lobes, not a row of regular holders.
		m.turn(0,0,0,4,.35,"be9967")
		_wax(m,wicks,-3,0,-1,6)
		_wax(m,wicks,.6,0,-2,9)
		_wax(m,wicks,3,0,1,4)
		_wax(m,wicks,-1,0,2.5,3)
	m.surface.index()
	var arrays := m.surface.commit_to_arrays()
	var points:PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in points.size(): points[i] /= 20.0
	arrays[Mesh.ARRAY_VERTEX] = points
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var flame := ShaderMaterial.new()
	flame.shader = preload("res://scripts/candle.gdshader")
	flame.set_shader_parameter("count",wicks.size())
	wicks.resize(20)
	flame.set_shader_parameter("centres",wicks)
	mesh.surface_set_material(0,flame)
	return mesh

static func _wax(m:Furniture,wicks:PackedVector3Array,x:float,y:float,z:float,h:float) -> void:
	if y>0:
		m.turn(x,y,z,1,1,IRON,2.1)
		m.turn(x,y+1,z,2.1,.4,BRASS)
	else:
		m.turn(x,0,z,2.28,.5,"e8c48c",1.8)
		m.turn(x,.5,z,1.8,1,"e8c48c",1.28)
	var rim := y+1.4+h
	m.turn(x,y+1.4,z,1.28,h,"e8c48c")
	m.turn(x,rim-.65,z,1.39,.65,"ffdf9f",1.24)
	for j in 5:
		var angle := j*TAU/5+x
		var drop := h*(.23+.18*(j%3))
		m.turn(x+cos(angle)*1.25,rim-drop,z+sin(angle)*1.25,.22,drop,"ffe8b7",.32)
	m.turn(x,rim,z,.16,.56,"21191b")
	m.turn(x,rim+.4,z,.56,1.5,"ffac36",.08)
	wicks.append(Vector3(x,rim+1.15,z)/20.0)
