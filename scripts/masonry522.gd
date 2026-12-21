extends RefCounted
## One cached draw surface per form. Project the terrain tile in cell space,
## so a cut through a brick course or plank never scales the pattern.
const BLOCKS := [Blocks.Id.PLANKS, Blocks.Id.STONE, Blocks.Id.COBBLESTONE, Blocks.Id.STONE_BRICKS,
	Blocks.Id.SANDSTONE, Blocks.Id.ASHLAR, Blocks.Id.BRICK, Blocks.Id.SMOOTH_STONE]
const FAMILIES := ["Joiner's Oak", "Dressed Stone", "Cobblestone", "Stone Brick",
	"Sandstone", "Ashlar", "Fired Brick", "Smooth Stone"]
const FORMS := ["Stairs", "Lower Slab", "Upper Slab", "Inside Stairs", "Outside Stairs",
	"Wall", "Pillar", "Arch Header", "Roof Slope", "Trim"]
static var _cache := {}
static var _material: StandardMaterial3D
var _surface := SurfaceTool.new()
var _tile: Rect2

static func title(id: int) -> String:
	if id < 1200 or id >= 1280:
		return ""
	return FAMILIES[int((id-1200)/10)] + " " + FORMS[id%10]

static func model(id: int) -> Mesh:
	if id < 1200 or id >= 1280:
		return null
	if _cache.has(id):
		return _cache[id]
	if not _material:
		_material = StandardMaterial3D.new()
		_material.albedo_texture = TexturesPBR.albedo_tex()
		_material.normal_enabled = true
		_material.normal_texture = TexturesPBR.normal_tex()
		_material.roughness_texture = TexturesPBR.orm_tex()
		_material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_material.vertex_color_use_as_albedo = true
	var block: int = BLOCKS[int((id-1200)/10)]
	var m = new()
	m._surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	m._surface.set_material(_material)
	m._tile = TexturesPBR.face_rect(block,0)
	m._build(id%10)
	m._surface.generate_tangents()
	m._surface.index()
	_cache[id] = m._surface.commit()
	return _cache[id]

func _build(shape: int) -> void:
	match shape:
		0, 3, 4:
			# Each course occupies the union (inside) or intersection
			# (outside) of the -X and -Z flights, including the bottom.
			for i in 4:
				var cut := .5-i*.25
				if shape == 3 and i > 0:
					_tread(-.5,cut,i*.25,.5,Vector2(1,0))
					_tread(cut,.5,i*.25,cut,Vector2(0,1),true)
				elif shape == 4:
					_tread(-.5,cut,i*.25,cut,Vector2.ONE)
				else:
					_tread(-.5,.5,i*.25,cut)
		1, 2:
			var base := .5 if shape == 2 else 0.0
			_band(base,base+.366,.5,.5)
			_band(base+.366,base+.39,.5,.5,.74)
			_band(base+.39,base+.5,.5,.5)
		5:
			_band(0,.125,.5,.274)
			_band(.125,.79,.5,.218)
			_band(.79,.824,.5,.232,.74)
			_band(.824,.878,.5,.259)
			_band(.878,1,.5,.297,.97)
		6:
			_band(0,.12,.354,.354)
			_band(.12,.17,.314,.314,.82)
			_band(.17,.225,.29,.29)
			_band(.225,.735,.25,.25)
			_band(.735,.77,.274,.274,.78)
			_band(.77,.85,.294,.294)
			_band(.85,.895,.326,.326,.85)
			_band(.895,1,.354,.354)
		7: _arch()
		8: _roof()
		9:
			_band(0,.06,.5,.15)
			_band(.06,.16,.5,.109,.76)
			for tooth in 6:
				var x := (tooth-2.5)/6.0
				_box(x-.046,x+.046,.07,.16,-.148,.148)
			_band(.16,.187,.5,.158,.87)
			_band(.187,.25,.5,.192)

func _band(bottom: float, top: float, width: float, depth: float, shade := 1.0) -> void:
	_box(-width,width,bottom,top,-depth,depth,shade)

func _arch() -> void:
	# Stepped springers and a projecting keystone under a continuous cap.
	for side in [-1,1]:
		var x: float = side*.421875
		_box(x-.078125,x+.078125,0,.25,-.25,.25)
		_box(x-.078125,x+.078125,.25,.31,-.28,.28,.87)
		for i in 3:
			var span := .21875 + i*.09375
			var left: float = -.5 if side < 0 else .5-span
			var depth := .225+.013*i
			_box(left,left+span,.31+i*.125,.435+i*.125,-depth,depth)
	_band(.685,.88,.5,.218)
	_band(.612,.88,.104,.283,.91)
	_band(.88,.916,.5,.247,.75)
	_band(.916,1,.5,.281)

func _roof() -> void:
	# A solid rake with overlapping courses; the leading lip of each
	# course sits just above the face below it, not above open air.
	for i in 6:
		var front := .5-i/6.0
		var back := .5-(i+1)/6.0
		var low := .09+i*.15
		var high := .09+(i+1)*.15
		_box(-.5,.5,0,low-.034,back,front,1.0,Vector2.ZERO,.15)
		_box(-.5,.5,low-.034,low,back,front,.82,Vector2.ZERO,.15,.15)
		_box(-.5,.5,low,low+.032,back,front,1.0,Vector2.ZERO,high+.01-low-.032,.15)

func _box(left: float, right: float, bottom: float, top: float, back: float, front: float,
		shade := 1.0, inset := Vector2.ZERO, top_rise := 0.0, base_rise := 0.0, left_extension := 0.0) -> void:
	var start := Vector3(left,bottom,back)
	var size := Vector3(right,top,front) - start
	var ring := []
	for f in Mesher.FACES:
		ring.clear()
		for i in range(2,6):
			var p: Vector3 = f[i]
			var offset := Vector3(inset.x*p.x,0,inset.y*p.z)*p.y
			offset.x += left_extension*(1-p.x)*p.y
			offset.y = -(1-p.z)*lerpf(base_rise,top_rise,p.y)
			ring.append(start+size*p-offset)
		_quad(ring[0],ring[1],ring[2],ring[3],shade)

func _tread(left: float, right: float, y: float, front: float, edge := Vector2(0,1), join_left := false) -> void:
	# At a re-entrant corner the adjoining riser recedes under its lip.
	# Follow its profile right through the joint, including the bevel.
	var joint := .014 if join_left else 0.0
	var bed := .014*edge
	_box(left-joint,right-bed.x,y,y+.19,-.5,front-bed.y)
	_box(left-joint,right-bed.x,y+.19,y+.202,-.5,front-bed.y,.69)
	_box(left,right,y+.202,y+.236,-.5,front,.96)
	_box(left,right,y+.236,y+.25,-.5,front,1.0,bed,0,0,joint)

func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, shade: float) -> void:
	var normal := (b-a).cross(d-a).normalized()
	var points := [a,b,c,d]
	for i in Mesher.TRI_ORDER:
		var p: Vector3 = points[i]
		var uv := Vector2(.5+p.x*signf(normal.z),1-p.y)
		match normal.abs().max_axis_index():
			Vector3.AXIS_X: uv.x = .5-p.z*signf(normal.x)
			Vector3.AXIS_Y: uv = Vector2(.5+p.x,.5+p.z)
		_surface.set_normal(normal)
		_surface.set_color(Color(shade,shade,shade))
		_surface.set_uv(_tile.position + uv*_tile.size)
		_surface.add_vertex(p)