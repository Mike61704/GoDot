extends Node3D
## Small independent diorama. Two instanced draws, no save or world streaming.
var frozen := false
var elapsed := 0.0
var camera := Camera3D.new()
var clouds: MultiMeshInstance3D
var cubes: Array[Transform3D] = []
var colors: Array[Color] = []
var rng := RandomNumberGenerator.new()

func _box(pos: Vector3, extent: Vector3, color: Color) -> void:
	cubes.append(Transform3D(Basis.from_scale(extent), pos))
	colors.append(color)

func _batch() -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = BoxMesh.new()
	mm.instance_count = cubes.size()
	for i in cubes.size():
		mm.set_instance_transform(i, cubes[i])
		mm.set_instance_color(i, colors[i])
	cubes.clear()
	colors.clear()
	var model := MultiMeshInstance3D.new()
	model.multimesh = mm
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 1
	model.material_override = mat
	add_child(model)
	return model

func _ready() -> void:
	rng.seed = 456
	add_child(camera)
	camera.fov = 54
	camera.current = true
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sky := ShaderMaterial.new()
	sky.shader = preload("res://scripts/valley.gdshader")
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c7dafa")
	env.ambient_light_energy = 0.84
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 12
	env.fog_depth_end = 124
	env.fog_depth_curve = 1.35
	env.fog_density = 0.93
	env.fog_sky_affect = 0.0
	env.fog_light_color = Color("ffdfbe")
	camera.environment = env
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-32, -142, 0)
	light.light_color = Color("ffdf9a")
	light.light_energy = 2.2
	light.shadow_enabled = true
	light.directional_shadow_max_distance = 52
	add_child(light)
	for depth in range(-2, 90):
		var river := 5.0 + sin(depth * .14) * 5.0
		var span := 15 + depth
		for x in range(-span, span, 2):
			var bank := absf(x - river) - 5.0
			var ridge := sin(x*.22 + depth*.12) + cos(x*.13 - depth*.17)
			var h := floorf(bank * .46 + ridge * 1.6)
			if depth > 42:
				h += floorf((depth-42)*(.37 + .24*sin(x*.17)) + 4.0*sin(x*.35))
			var p := Vector3(x,maxf(0,h),-depth)
			if h < 1:
				_box(p - Vector3.UP,Vector3(2,2,1), Color("49baca").lerp(Color("236f9a"),rng.randf()*.48))
				if rng.randf() < .055:
					_box(p+Vector3.UP*.015, Vector3(1.6,.025,.11), Color("b0ece4"))
				continue
			var grass := Color("97c344").lerp(Color("559f58"),rng.randf()*.75)
			if h == 1: grass = Color("efca85")
			if h > 12: grass = Color("80919f") if h < 18 else Color("fff6e8")
			_box(p - Vector3.UP*4.1,Vector3(2,7,1),Color("876041") if h < 11 else Color("697893"))
			_box(p - Vector3.UP*.3,Vector3(2,.6,1),grass)
			if h <= 1 or h > 11: continue
			if rng.randf() < .088 and depth > 4:
				var s := rng.randf_range(.6,1.45)
				_box(p+Vector3.UP*s,Vector3(.6,2*s,.6),Color("634039"))
				for j in 4:
					var w := (3.6-j*.81)*s
					_box(p+Vector3.UP*(2+j*.95)*s,Vector3(w,1.3*s,w),Color("145252").lerp(Color("58aa59"),j*.22))
			elif depth < 23 and rng.randf() < .35:
				_box(p+Vector3.UP*.22,Vector3(.09,.44,.09),Color("507032"))
				_box(p+Vector3.UP*.48,Vector3(.28,.22,.28),Color("ff8055") if x%3 else Color("ffffad"))
	_batch()
	for i in 30:
		var p := Vector3(rng.randf_range(-96,96),rng.randf_range(17,31),rng.randf_range(-85,-42))
		_box(p,Vector3(rng.randf_range(6,25),1,4),Color("ffeaca"))
		_box(p+Vector3.UP,Vector3(6,2,3),Color("fff8ef"))
	clouds = _batch()
	_process(0)

func _process(dt: float) -> void:
	if not frozen: elapsed += dt
	camera.position = Vector3(1.0+sin(elapsed*.18)*4, 9+sin(elapsed*.23)*.6, 6+cos(elapsed*.2)*2)
	camera.look_at(Vector3(-6,5,-26))
	clouds.position.x = sin(elapsed*.075)*16
