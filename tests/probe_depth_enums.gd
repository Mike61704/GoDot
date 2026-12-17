extends SceneTree
func _init():
	var pl = ClassDB.class_get_property_list("StandardMaterial3D")
	for p in pl:
		if String(p.name).find("depth") >= 0:
			print(p)
	quit()
