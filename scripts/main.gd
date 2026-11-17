extends Node3D
## M0 smoke test: spin a cube, snap a frame, quit clean.

var _elapsed := 0.0

func _process(delta: float) -> void:
	$Cube.rotate_y(delta * 1.2)
	_elapsed += delta
	if _elapsed >= 1.5:
		var img: Image = get_viewport().get_texture().get_image()
		img.save_png("res://m0_capture.png")
		print("M0_OK frame captured")
		get_tree().quit()
