extends SceneTree

func _initialize() -> void:
	var path := "res://scripts/minecart.gd"
	if not ResourceLoader.exists(path):
		print("Missing minecart model")
		quit(1)
		return
	var cart = load(path)
	var empty: Mesh = cart.mesh()
	var loaded: Mesh = cart.mesh(true)
	for model in [empty,loaded]:
		var bounds: AABB = model.get_aabb()
		print("Minecart bounds ",bounds)
		if not (bounds.get_center()*Vector3(1,0,1)).is_zero_approx() or not is_zero_approx(bounds.position.y) or bounds.size[bounds.size.max_axis_index()] > 1.0:
			quit(1)
			return
	if loaded.get_aabb().end.y <= empty.get_aabb().end.y or cart.mesh() != empty:
		quit(1)
		return
	print("MINECART_MESH_OK")
	quit()
