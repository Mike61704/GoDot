class_name CrackOverlay
extends MeshInstance3D
## A single cached fracture field, revealed continuously by completed work.
const SIZE := 128
static var _field: ImageTexture
var _mat := ShaderMaterial.new()


func _ready() -> void:
	if not _field:
		_field = _build_field()
	_mat.shader = preload("res://scripts/fracture.gdshader")
	_mat.set_shader_parameter("fracture", _field)
	_mat.render_priority = 10
	material_override = _mat
	var shell := BoxMesh.new()
	shell.size = Vector3.ONE * 1.012
	mesh = shell
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


static func _build_field() -> ImageTexture:
	# Warped Voronoi edges split the block into irregular connected fragments.
	var rng := RandomNumberGenerator.new()
	rng.seed = 4039
	var sites := PackedVector2Array()
	for row in 6:
		for col in 6:
			sites.append(Vector2(col+rng.randf_range(.1,.9),row+rng.randf_range(.1,.9))*SIZE/6.0)
	var img := Image.create(SIZE,SIZE,false,Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			var p := Vector2(x,y) + Vector2(sin(y*.52)+cos(x*.29),sin(x*.48)+cos(y*.38))
			var near := INF
			var second := INF
			var side := 0
			for i in sites.size():
				var d := p.distance_squared_to(sites[i])
				if d < near:
					second = near
					near = d
					side = i
				elif d < second:
					second = d
			var radius := p.distance_to(Vector2.ONE * SIZE*.5)
			var arrival := clampf((radius-5.0)/84.0 + .037*sin(p.x*.18+p.y*.21),.008,.91)
			var distance := (sqrt(second)-sqrt(near))*.5
			img.set_pixel(x,y,Color(arrival,minf(distance/5.0,1.0),float(side%2)))
	return ImageTexture.create_from_image(img)


func set_progress(progress: float) -> void:
	_mat.set_shader_parameter("progress",clampf(progress,0,1))


func set_crack_stage(stage: int) -> void:
	set_progress(stage/9.0)


func place_at(cell: Vector3i, _normal: Vector3i) -> void:
	global_position = Vector3(cell) + Vector3.ONE*.5
