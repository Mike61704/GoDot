extends Node3D
## W3 fixture level: 5-step staircase (0.5 m risers, +2.5 m total) and a
## 2.5 m pit, all from plain BoxMesh StaticBodies. Independent of terrain.
## Player walks along +X from SPAWN; layout constants are shared with
## tests/walk_test.gd so assertions match geometry.

const FLOOR_TOP := 0.0
const UPPER_TOP := 2.5
const RISER_H := 0.5
const STAIRS_X0 := 6.0
const STAIRS_N := 5
const UPPER_X0 := 11.0        # staircase ends, upper level begins
const UPPER_ENTER_X := 12.6   # x where the climb counts as finished
const JUMP_TRIGGER_X := 18.55 # test fires jump here (pit edge at UPPER_X1)
const UPPER_X1 := 19.0        # near pit edge
const PIT_X0 := 19.0
const PIT_X1 := 21.5          # far pit edge -> 2.5 m gap
const LAND_X1 := 32.0
const SPAWN := Vector3(0.0, 1.0, 0.0)


func _ready() -> void:
	_box(Vector3(-10, -2.5, -4), Vector3(UPPER_X0, FLOOR_TOP, 4), Color(0.52, 0.40, 0.30))
	for i in STAIRS_N:
		_box(Vector3(STAIRS_X0 + i, -2.5, -4), Vector3(STAIRS_X0 + i + 1.0, RISER_H * (i + 1), 4), Color(0.78, 0.58, 0.34))
	_box(Vector3(UPPER_X0, -2.5, -4), Vector3(UPPER_X1, UPPER_TOP, 4), Color(0.44, 0.49, 0.58))
	_box(Vector3(PIT_X0, -5.0, -4), Vector3(PIT_X1, -2.5, 4), Color(0.22, 0.22, 0.26))
	_box(Vector3(PIT_X1, -2.5, -4), Vector3(LAND_X1, UPPER_TOP, 4), Color(0.36, 0.60, 0.38))


func _box(a: Vector3, b: Vector3, col: Color) -> void:
	var center := (a + b) * 0.5
	var size := b - a
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 1
	body.position = center
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mesh.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mesh.material_override = mat
	mesh.position = center
	add_child(mesh)
