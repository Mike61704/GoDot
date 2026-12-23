extends Node3D
## Short-lived fragments in world space. Reuse nodes, never recolor or relocate
## the previous burst when the next block breaks.
const Model := preload("res://scripts/block_model.gd")
const LIMIT := 96
var _pool: Array[MeshInstance3D] = []
var _velocity := PackedVector3Array()
var _life := PackedFloat32Array()
var _spin := PackedVector3Array()
var _size := PackedVector3Array()
var _next := 0
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.seed = 1109
	set_process(false)


func burst(cell: Vector3i, normal: Vector3i, id: int, count: int, impact := false) -> void:
	var n := Vector3(normal)
	var center := Vector3(cell) + Vector3.ONE*.5 + n*(.53 if impact else .34)
	burst_at(center, n, id, count, impact)


func burst_at(center: Vector3, n: Vector3, id: int, count: int, impact := false) -> void:
	for i in count:
		var index := _next
		_next = (_next+1)%LIMIT
		if index == _pool.size():
			var mi := MeshInstance3D.new()
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			_pool.append(mi)
			_velocity.append(Vector3.ZERO)
			_spin.append(Vector3.ZERO)
			_life.append(0)
			_size.append(Vector3.ZERO)
		var chip := _pool[index]
		chip.mesh = Model.cube(id,i%4)
		var scatter := Vector3(_rng.randf_range(-1,1),_rng.randf_range(-1,1),_rng.randf_range(-1,1))
		chip.position = center + (scatter - n*n.dot(scatter))*(.09 if impact else .32)
		_velocity[index] = scatter*1.05 + Vector3.UP*_rng.randf_range(.65,1.95) + n*_rng.randf_range(.35,1.25)
		_spin[index] = scatter * 12.0
		_life[index] = _rng.randf_range(.25,.50) * (.65 if impact else 1.0)
		_size[index] = Vector3(1,.64,.82) * _rng.randf_range(.028,.073) * (.6 if impact else 1.0)
		chip.scale = _size[index]
		chip.rotation = scatter * PI
		chip.visible = true
	set_process(true)


func _process(delta: float) -> void:
	var alive := false
	for i in _pool.size():
		var chip := _pool[i]
		if not chip.visible:
			continue
		_life[i] -= delta
		if _life[i] <= 0:
			chip.visible = false
			continue
		alive = true
		_velocity[i] += Vector3.DOWN * 11.5 * delta
		chip.position += _velocity[i] * delta
		chip.rotation += _spin[i] * delta
		chip.scale = _size[i] * maxf(.01,smoothstep(0,.15,_life[i]))
	set_process(alive)
