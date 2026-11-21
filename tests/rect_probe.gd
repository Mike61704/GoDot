extends SceneTree
func _initialize() -> void:
	var r := Rect2(0, 0, 10, 10)
	print("RECT_PROBE has_point=", r.has_point(Vector2(5, 5)))
	quit(0)
