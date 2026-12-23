extends MultiMeshInstance3D
## Local to the placed furnace; the inventory and preview share its cold mesh.

const COLUMNS := 11
var _glow := OmniLight3D.new()
var _time := 0.0
var _next_frame := 0.0


static func set_burning(item: MeshInstance3D, burning: bool) -> void:
	var effect := item.get_node_or_null(^"FurnaceFX")
	if burning and not effect:
		var fire := new()
		fire.name = "FurnaceFX"
		fire._build(item.mesh.get_aabb().end.y)
		item.add_child(fire)
	elif not burning and effect:
		effect.free()


func _build(chimney_y: float) -> void:
	var hot := StandardMaterial3D.new()
	hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.vertex_color_use_as_albedo = true
	var cube := BoxMesh.new()
	cube.material = hot
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = cube
	multimesh.instance_count = COLUMNS * 3
	for i in COLUMNS:
		multimesh.set_instance_color(i, Color("ff5314"))
		multimesh.set_instance_color(i + COLUMNS, Color("ffad19"))
		multimesh.set_instance_color(i + COLUMNS * 2, Color("fff297"))
	_glow.name = "Glow"
	_glow.light_color = Color("ff7926")
	_glow.omni_range = 0.88
	_glow.position = Vector3(0, 0.32, 0.55)
	_glow.distance_fade_enabled = true
	_glow.distance_fade_begin = 9.0
	_glow.distance_fade_length = 3.0
	add_child(_glow)
	_time = float(get_instance_id() % 997) * 0.01
	_process(0.0)
	_add_smoke(chimney_y)
	preload('res://scripts/fire_sound.gd').attach(self,_glow.position,5.5)


func _process(delta: float) -> void:
	_time += delta
	if _time < _next_frame:
		return
	_next_frame = _time + 0.065
	_glow.light_energy = 0.36 + 0.08 * sin(_time * 13.0) + 0.05 * sin(_time * 8.3)
	# Model units are 1/32 voxel. Coals end at y=7.3; bars start at z=14.2.
	for i in COLUMNS:
		var x := float(i - 5)
		var wave := sin(_time * 13.0 + x * 1.7) + sin(_time * 8.3 - x * 2.5)
		var height := 6.4 - absf(x) * 0.72 + 1.5 * wave
		for layer in 3:
			var h := maxf(0.6, height - layer * 2.25)
			var size := Vector3(1.0, h, 2.0 - layer * 0.5) / 32.0
			var center := Vector3(x, 7.2 + h * 0.5, 11.1 + layer * 0.9) / 32.0
			multimesh.set_instance_transform(i + layer * COLUMNS, Transform3D(Basis.from_scale(size), center))


func _add_smoke(chimney_y: float) -> void:
	var smoke := CPUParticles3D.new()
	smoke.name = "Smoke"
	smoke.position.y = chimney_y
	smoke.cast_shadow = SHADOW_CASTING_SETTING_OFF
	smoke.amount = 9
	smoke.lifetime = 1.55
	smoke.direction = Vector3.UP
	smoke.spread = 10.0
	smoke.gravity = Vector3(0.18, 0.08, 0)
	smoke.initial_velocity_min = 0.48
	smoke.initial_velocity_max = 0.6
	smoke.scale_amount_min = 0.7
	smoke.scale_amount_max = 1.25
	smoke.color_ramp = Gradient.new()
	smoke.color_ramp.colors = PackedColorArray([Color("454041d0"), Color("c9c1b700")])
	var haze := StandardMaterial3D.new()
	haze.albedo_color = Color("948d87")
	haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	haze.vertex_color_use_as_albedo = true
	var puff := BoxMesh.new()
	puff.size = Vector3(0.19, 0.16, 0.19)
	puff.material = haze
	smoke.mesh = puff
	add_child(smoke)
