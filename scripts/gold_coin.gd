extends Node3D

static var mesh_cache:Mesh
static var sound:AudioStreamWAV
var age := 0.0

static func ingot(st:SurfaceTool,at:Vector3,scale_by:Vector3,color:Color) -> void:
	var box := BoxMesh.new()
	box.size = scale_by
	var arrays := box.get_mesh_arrays()
	for index in arrays[Mesh.ARRAY_INDEX]:
		st.set_normal(arrays[Mesh.ARRAY_NORMAL][index])
		st.set_color(color)
		st.add_vertex(at+arrays[Mesh.ARRAY_VERTEX][index])

static func model() -> Mesh:
	if mesh_cache: return mesh_cache
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1,1]:
		for row in range(-5,6):
			var width := 11 if abs(row)<3 else (9 if abs(row)<5 else 5)
			ingot(st,Vector3(0,row,.45*side),Vector3(width,1,.9),Color("eda12e"))
			if width>5:
				ingot(st,Vector3(0,row,.96*side),Vector3(width-2,1,.16),Color("bd6819"))
		for x in [-2,0,2]:
			ingot(st,Vector3(x,.5,1.1*side),Vector3(1,4 if x==0 else 3,.3),Color("ffeb79"))
		ingot(st,Vector3(0,-1.5,1.1*side),Vector3(5,1,.3),Color("ffeb79"))
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.metallic = .45
	mat.roughness = .32
	mat.emission_enabled = true
	mat.emission = Color("773d08")
	st.set_material(mat)
	mesh_cache = st.commit()
	return mesh_cache

func setup(amount:int) -> void:
	for i in (3 if amount>=40 else 1):
		var disc := MeshInstance3D.new()
		disc.mesh = model()
		add_child(disc)
		disc.scale = Vector3.ONE*.027
		disc.position = Vector3(i*.07,i*.055,-i*.09)

func _process(dt:float) -> void:
	age += dt
	rotation.y += dt*3
	position.y = .44+.09*sin(age*4)+.36*sin(PI*minf(age*2,1))

static func jingle(parent:Node) -> void:
	if DisplayServer.get_name()=="headless": return
	if not sound:
		sound = AudioStreamWAV.new()
		sound.format = AudioStreamWAV.FORMAT_16_BITS
		sound.mix_rate = 22050
		var raw := PackedByteArray()
		raw.resize(13230)
		for i in 6615:
			var t := i/22050.0
			var u := maxf(t-.058,0)
			var v := sin(t*TAU*1180)*exp(-26*t)+sin(u*TAU*1760)*exp(-19*u)
			raw.encode_s16(i*2,int(v*3900))
		sound.data = raw
	var player := AudioStreamPlayer.new()
	player.bus = 'Effects'
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	player.stream = sound
	parent.add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
