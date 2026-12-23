extends Node
## Lives with the streamed vault, not with the player or the shared terrain atlas.
var active := false
var columns := {}
var _world: Node
var _start: Vector3
var _end_z: float
var _material: ShaderMaterial
var _keys: Array[Vector2i] = []

func mount(parent:Node3D, plan:Dictionary, world:Node) -> void:
	name = "VaultAtmosphere"
	_world = world
	_start = parent.to_global(Vector3(plan.rooms[0])+Vector3(.5,0,.5))
	_end_z = parent.to_global(Vector3(plan.boss)).z+10
	for z in range(floori(_start.z-19)>>4,(floori(_end_z)>>4)+1):
		for x in range(floori(_start.x-30)>>4,(floori(_start.x+30)>>4)+1):
			_keys.append(Vector2i(x,z))
	parent.add_child(self)

func _process(_delta:float) -> void:
	var camera := get_viewport().get_camera_3d()
	var inside := camera!=null and _contains(camera.global_position)
	if not inside:
		if active: _restore()
		return
	active = true
	var opaque:StandardMaterial3D = _world._mat_opaque()
	if not _material:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://shaders/vault_atmos.gdshader")
		_material.set_shader_parameter("origin",_start)
		_material.set_shader_parameter("end_z",_end_z)
		_material.set_shader_parameter("textured",opaque.albedo_texture!=null)
		_material.set_shader_parameter("atlas",opaque.albedo_texture)
		_material.set_shader_parameter("relief",opaque.normal_texture)
		_material.set_shader_parameter("orm",opaque.roughness_texture)
	# Column commits and edits can replace the mesh while we are inside.
	for key in _keys:
		if not _world._cols.has(key): continue
		var mi:MeshInstance3D = _world._cols[key].get("mi")
		if not mi or not mi.mesh or mi.mesh.get_surface_count()==0: continue
		if mi.mesh.surface_get_material(0)!=opaque:
			if mi.get_surface_override_material(0)==_material: mi.set_surface_override_material(0,null)
			continue
		if not mi.get_surface_override_material(0):
			mi.set_surface_override_material(0,_material)
			columns[key] = mi

func _contains(pos:Vector3) -> bool:
	var p := pos-_start
	if p.z < -19 or pos.z>_end_z or absf(p.x)>30: return false
	if p.z < -5: return absf(p.x)<1.6 and absf(p.y+p.z+4)<3.5
	return p.y > -6 and p.y < 8

func _restore() -> void:
	for mi in columns.values():
		if is_instance_valid(mi) and mi.get_surface_override_material_count()>0 and mi.get_surface_override_material(0)==_material:
			mi.set_surface_override_material(0,null)
	columns.clear()
	active = false

func _exit_tree() -> void:
	_restore()
