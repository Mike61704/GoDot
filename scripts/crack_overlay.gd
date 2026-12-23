class_name CrackOverlay
extends MeshInstance3D
## One transient surface. No edits to the shared item or terrain materials.
const SIZE := 128
static var _field: ImageTexture
var _mat := ShaderMaterial.new()
var _cube := BoxMesh.new()

func _ready() -> void:
	if not _field:
		_field = _build_field()
	_mat.shader = preload("res://scripts/fracture.gdshader")
	_mat.set_shader_parameter("fracture", _field)
	_mat.render_priority = 10
	material_override = _mat
	mesh = _cube
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


static func _build_field() -> ImageTexture:
	# Trace jagged faults outwards. Each fork starts when its parent reaches
	# the junction. Bake once, so changing tools never re-rolls the pattern.
	var rng := RandomNumberGenerator.new()
	rng.seed = 4039
	var img := Image.create(SIZE,SIZE,false,Image.FORMAT_RGB8)
	img.fill(Color.WHITE)
	for i in 8:
		var angle := i * TAU/8 + rng.randf_range(-.22,.22)
		_trace(img, rng, Vector2(63,65), angle, 0.0, 12)
	return ImageTexture.create_from_image(img)


static func _trace(img: Image, rng: RandomNumberGenerator, p: Vector2, angle: float, start: float, steps: int) -> void:
	var sign_side := rng.randf_range(-1,1)
	for i in steps:
		var v := Vector2.from_angle(angle + rng.randf_range(-.66,.66)) * rng.randf_range(6,11)
		var arrival := start + .081*i
		for j in 12:
			var point := p + v * (j/12.0)
			for y in range(int(point.y)-3,int(point.y)+5):
				for x in range(int(point.x)-3,int(point.x)+5):
					if x < 0 or y < 0 or x >= SIZE or y >= SIZE: continue
					var offset := Vector2(x,y) - point
					var distance := offset.length()/5.0
					if distance < img.get_pixel(x,y).g:
						img.set_pixel(x,y,Color(arrival + j*.00675,distance,float(v.cross(offset)>0)))
		p += v
		if not Rect2(0,0,SIZE,SIZE).has_point(p): break
		if steps == 12 and i in [1,4,6]:
			sign_side = -1.0 if sign_side > 0 else 1.0
			_trace(img,rng,p,angle+sign_side*rng.randf_range(.65,1.28),arrival+.105,5)


func set_progress(progress: float) -> void:
	_mat.set_shader_parameter("progress",clampf(progress,0,1))
	visible = progress > 0 and progress < 1


func set_crack_stage(stage: int) -> void:
	set_progress(stage/9.0)


func place_at(cell: Vector3i, _normal: Vector3i, id := 0) -> void:
	mesh = _cube
	global_transform = Transform3D(Basis.IDENTITY,Vector3(cell)+Vector3.ONE*.5)
	_mat.set_shader_parameter("bounds_min",-Vector3.ONE*.5)
	_mat.set_shader_parameter("bounds_size",Vector3.ONE)
	var plant := Blocks.is_plant(id)
	_mat.set_shader_parameter("plant", plant)
	if not plant: return
	# Use the same crossed planes and sapling mesh as the pickup. Mirror the
	# chunk mesher's region-local scatter so the cutout, not its box, cracks.
	mesh = preload("res://scripts/block_model.gd").cube(id)
	_mat.set_shader_parameter("plants", TexturesPlants.texture())
	if id == Blocks.Id.SAPLING:
		global_position.y -= .05
		return
	var roll := WorldGen._hash2(cell.y,cell.x & 255,cell.z & 255)
	var height := .47 + float(roll%50)*.01
	var width := .36 + float((roll>>8)%18)*.01
	var angle := float((roll>>16)%157)*.01
	global_basis = Basis(Vector3.UP,PI+angle).scaled(Vector3(width*2,height,width*2))
	global_position += Vector3(float((roll>>24)%25-12)*.01,(height-1)*.5,float((roll>>32)%25-12)*.01)


func cover(item: MeshInstance3D) -> void:
	if mesh != item.mesh:
		mesh = item.mesh
		var box := mesh.get_aabb()
		_mat.set_shader_parameter("bounds_min",box.position)
		_mat.set_shader_parameter("bounds_size",box.size.max(Vector3.ONE*.001))
		_mat.set_shader_parameter("plant",false)
	global_transform = item.global_transform
