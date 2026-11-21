extends SceneTree
func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://cache/probe_dir_test")
	var d := DirAccess.dir_exists_absolute("res://cache/probe_dir_test")
	DirAccess.remove_absolute("res://cache/probe_dir_test")
	print("DIRPROBE made=", d)
	quit(0)
