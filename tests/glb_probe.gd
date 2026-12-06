extends SceneTree
# Probe: what transform does the glTF importer put on the GLB root node?

func _init() -> void:
	var sc: PackedScene = load("res://assets/models/iron_pickaxe.glb")
	var inst: Node = sc.instantiate()
	var r: Node3D = inst as Node3D
	print("ROOT_NAME=", r.name)
	print("ROOT_POS=", r.position)
	print("ROOT_ROT_DEG=", r.rotation_degrees)
	print("ROOT_SCALE=", r.scale)
	for c in r.find_children("*", "MeshInstance3D"):
		var mi: MeshInstance3D = c
		print("CHILD=", mi.name, " pos=", mi.position, " rot=", mi.rotation_degrees, " scale=", mi.scale)
		var a: AABB = mi.global_transform * mi.get_aabb()
		print("  WORLD_AABB pos=", a.position, " size=", a.size)
		for i in mi.mesh.get_surface_count():
			var m: Material = mi.get_active_material(i)
			if m != null:
				print("  MAT=", m.resource_name, " cull=", (m as StandardMaterial3D).cull_mode if m is StandardMaterial3D else "n/a")
	quit()
