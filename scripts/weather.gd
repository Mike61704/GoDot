extends Node3D
## Two instanced draws. Cloud positions wrap far from the camera. Rain
## streaks only appear above the top surface of each loaded column.
const SPAN := 1000.0
const PATCHES := 165
const DROPS := 540
var clouds: MultiMeshInstance3D
var rain: MultiMeshInstance3D
var patches := PackedVector3Array()
var sizes := PackedVector3Array()
var drops := PackedVector3Array()
var cloud_mat := StandardMaterial3D.new()
var rain_mat := StandardMaterial3D.new()
var drift := Vector2.ZERO
var fall := 0.0
var cover := 0.0
var wet := 0.0
var seed_value := 0

func _batch(count: int, mat: StandardMaterial3D) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = BoxMesh.new()
	mm.instance_count = count
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

func setup(world_seed: int) -> void:
	seed_value = world_seed
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed ^ 81237
	clouds = _batch(PATCHES*3,cloud_mat)
	cloud_mat.roughness = 1
	cloud_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cloud_mat.vertex_color_use_as_albedo = true
	var shape := BoxMesh.new().get_mesh_arrays()
	var colors := PackedColorArray()
	for normal: Vector3 in shape[Mesh.ARRAY_NORMAL]:
		colors.append(Color("c1d2e8") if normal.y < 0 else Color("e7effc") if normal.x > 0 else Color.WHITE)
	shape[Mesh.ARRAY_COLOR] = colors
	var block := ArrayMesh.new()
	block.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,shape)
	clouds.multimesh.mesh = block
	rain_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rain_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rain = _batch(DROPS,rain_mat)
	rain.hide()
	for i in PATCHES:
		patches.append(Vector3(rng.randf()*SPAN,WorldGen.SEA_LEVEL+112+rng.randf()*36,rng.randf()*SPAN))
		sizes.append(Vector3(rng.randf_range(32,85),rng.randf_range(3,8),rng.randf_range(22,54)))
	for i in DROPS:
		drops.append(Vector3(rng.randf()*22,rng.randf()*14,rng.randf()*22))

# A repeating front every half game day. Seed and world time determine
# phase, so reloading a save doesn't reroll the weather.
func forecast(days: float) -> void:
	var phase := fposmod(days*2.0+float(WorldGen._hash2(seed_value,47,13)%1000)/1000.0,1.0)
	cover = smoothstep(.14,.47,phase)*(1.0-smoothstep(.72,.99,phase))
	wet = smoothstep(.44,.55,phase)*(1.0-smoothstep(.65,.78,phase))

func update(dt: float, eye: Vector3, day: float, regions: Dictionary) -> void:
	drift += Vector2(3.4,1.2)*dt*(1.0+cover)
	cloud_mat.albedo_color = Color("fff8ed").lerp(Color("727f95"),cover).darkened(.83*(1-day))
	for i in PATCHES:
		var pos := patches[i]
		pos.x = eye.x + wrapf(pos.x+drift.x-eye.x,-SPAN*.5,SPAN*.5)
		pos.z = eye.z + wrapf(pos.z+drift.y-eye.z,-SPAN*.5,SPAN*.5)
		var dim := sizes[i] * (.67+cover*1.12)
		var mm := clouds.multimesh
		mm.set_instance_transform(i*3,Transform3D(Basis.from_scale(dim),pos))
		mm.set_instance_transform(i*3+1,Transform3D(Basis.from_scale(dim*Vector3(.56,1.6,.69)),pos+dim*Vector3(.09,.76,.16)))
		mm.set_instance_transform(i*3+2,Transform3D(Basis.from_scale(dim*Vector3(.45,.64,.52)),pos-dim*Vector3(.24,.03,.42)))
	rain.visible = wet > .01
	if not rain.visible: return
	_sync_shelter()
	fall = fmod(fall+dt*15,14)
	rain_mat.albedo_color = Color(.61,.8,1,wet*.54).darkened(.45*(1-day))
	var count := 0
	var basis := Basis(Vector3.BACK,.12)*Basis.from_scale(Vector3(.024,.44,.024))
	for i in int(DROPS*wet):
		var pos := drops[i]
		pos.x = eye.x+wrapf(pos.x-eye.x,-11,11)
		pos.z = eye.z+wrapf(pos.z-eye.z,-11,11)
		pos.y = eye.y+wrapf(pos.y-fall-eye.y,-6,8)
		if _blocked(pos, regions): continue
		if pos.distance_squared_to(eye) < .8: continue
		rain.multimesh.set_instance_transform(count,Transform3D(basis,pos))
		count += 1
	rain.multimesh.visible_instance_count = count

# A tilted .024 x .44 x .024 streak reaches .0383 m sideways. Expand
# blockers, not the camera: open air beyond an eave must stay wet.
const MARGIN := Vector3(.039, .25, .012)
var _placed := {}
var _villages := {}
var _homes := []
var _decor: Node
var _mounted := -1

func _index(index: Dictionary, bounds: AABB) -> void:
	var box := AABB(bounds.position - MARGIN, bounds.size + MARGIN * 2)
	for z in range(floori(box.position.z), floori(box.end.z) + 1):
		for x in range(floori(box.position.x), floori(box.end.x) + 1):
			var key := Vector2i(x, z)
			if not index.has(key): index[key] = []
			index[key].append(box)

func _invalidate_placed() -> void:
	_mounted = -1

func _sync_shelter() -> void:
	var world := get_parent() as WorldRoot
	if not world or not world._living: return
	var live = world._living
	# Mount/unmount can replace a roof without changing the piece count.
	if _decor != live.decor:
		_decor = live.decor
		_decor.child_order_changed.connect(_invalidate_placed)
		_invalidate_placed()
	if _mounted != live.decor.pieces.size():
		_placed.clear()
		for piece: MeshInstance3D in live.decor.pieces.values():
			_index(_placed, piece.global_transform * piece.get_aabb())
		_mounted = live.decor.pieces.size()
	# HouseKit attaches static roof batches directly to the streamed home.
	# Index each tile, never the whole building's enclosing box.
	var homes: Array = live.homes.values()
	# Streamed wayhouses shelter travellers without counting as towns.
	if 'wayside_huts' in live and live.wayside_huts:
		for site in live.wayside_huts.active.values(): homes.append(site.house)
	if homes == _homes: return
	_homes = homes
	_villages.clear()
	for home: Node3D in homes:
		for node in home.get_children():
			if not node is MultiMeshInstance3D: continue
			var batch: MultiMesh = node.multimesh
			var bounds := batch.mesh.get_aabb()
			var origin: Transform3D = node.global_transform
			for i in batch.instance_count:
				_index(_villages, origin * batch.get_instance_transform(i) * bounds)

func _covered(boxes: Array, point: Vector3) -> bool:
	for box: AABB in boxes:
		if point.y >= box.end.y: continue
		if point.x < box.position.x or point.x > box.end.x: continue
		if point.z >= box.position.z and point.z <= box.end.z: return true
	return false

func _terrain(regions: Dictionary, x: int, z: int, y: float) -> bool:
	var data: Dictionary = regions.get(Vector2i(x >> 8, z >> 8), {})
	return data.is_empty() or y < 1.0 + MARGIN.y + data.heightmap[(x & 255) + (z & 255) * 256]

# Player/audio queries can happen between weather frames, including while dry.
func sheltered(point: Vector3, regions: Dictionary) -> bool:
	_sync_shelter()
	return _blocked(point, regions)

func _blocked(point: Vector3, regions: Dictionary) -> bool:
	var key := Vector2i(floori(point.x), floori(point.z))
	if _placed.has(key) and _covered(_placed[key], point): return true
	if _villages.has(key) and _covered(_villages[key], point): return true
	var x := floori(point.x - MARGIN.x)
	var z := floori(point.z - MARGIN.z)
	var right := floori(point.x + MARGIN.x)
	var back := floori(point.z + MARGIN.z)
	if _terrain(regions, x, z, point.y): return true
	if right != x and _terrain(regions, right, z, point.y): return true
	if back != z and _terrain(regions, x, back, point.y): return true
	return right != x and back != z and _terrain(regions, right, back, point.y)
