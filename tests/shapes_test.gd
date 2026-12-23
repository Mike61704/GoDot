extends SceneTree
## Windowed -- --review <path.png> for the sheet; -- --icons to rebake sprites.
const SOURCE := "res://scripts/builder_shapes.gd"


func _initialize() -> void:
	_run.call_deferred()


func _height(mesh: Mesh, x: float, z: float) -> float:
	var faces := mesh.get_faces()
	var result := -1.0
	for i in range(0, faces.size(), 3):
		var hit = Geometry3D.ray_intersects_triangle(Vector3(x, 2, z), Vector3.DOWN,
			faces[i], faces[i+1], faces[i+2])
		if hit != null:
			result = maxf(result, hit.y)
	return result


func _run() -> void:
	if not FileAccess.file_exists(SOURCE):
		push_error("Missing outer oak stair mesh 700")
		quit(1)
		return
	var shapes = load(SOURCE)
	var stair: Mesh = shapes.model(700)
	if not is_equal_approx(_height(stair, -.23, -.31), 1.0) or not is_equal_approx(_height(stair, .23, -.31), .5):
		push_error("Wrong outer stair profile")
		quit(1)
		return
	for id in [716,717]:
		var ridge:Mesh=shapes.model(id)
		assert(_height(ridge,.04,.04)>_height(ridge,.04,.45),'Inverted ridge')
	print("SHAPES_OK ", shapes.IDS.size())
	quit()
