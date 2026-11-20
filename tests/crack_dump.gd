extends SceneTree

func _initialize() -> void:
	var co := preload("res://scripts/crack_overlay.gd").new()
	for st in [1, 3, 5, 7, 9]:
		co.set_crack_stage(st)
		var img: Image = co._img
		var err := img.save_png("res://artifacts/crack_st%d.png" % st)
		print("CRACK_DUMP st=%d err=%d uniq=%d" % [st, err, _uniq(img)])
	quit(0)

static func _uniq(img: Image) -> int:
	var seen := {}
	for y in img.get_height():
		for x in img.get_width():
			seen[img.get_pixel(x, y)] = true
	return seen.size()
