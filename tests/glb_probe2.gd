extends SceneTree
# Dump per-surface vertex PCA from the IMPORTED Godot mesh (ground truth).

func _init() -> void:
	var sc: PackedScene = load("res://assets/models/iron_pickaxe.glb")
	var inst: Node = sc.instantiate()
	for mi in inst.find_children("*", "MeshInstance3D"):
		var m: Mesh = mi.mesh
		for s in m.get_surface_count():
			var arr: Array = m.surface_get_arrays(s)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var n := verts.size()
			if n == 0: continue
			var mx := 0.0; var my := 0.0; var mz := 0.0
			for v in verts: mx += v.x; my += v.y; mz += v.z
			mx /= n; my /= n; mz /= n
			var sxx := 0.0; var syy := 0.0; var sxy := 0.0
			for v in verts:
				sxx += (v.x - mx) * (v.x - mx)
				syy += (v.y - my) * (v.y - my)
				sxy += (v.x - mx) * (v.y - my)
			sxx /= n; syy /= n; sxy /= n
			var th := 0.5 * atan2(2.0 * sxy, sxx - syy)
			var xmin := 1e9; var xmax := -1e9; var ymin := 1e9; var ymax := -1e9; var zmin := 1e9; var zmax := -1e9
			for v in verts:
				xmin = min(xmin, v.x); xmax = max(xmax, v.x)
				ymin = min(ymin, v.y); ymax = max(ymax, v.y)
				zmin = min(zmin, v.z); zmax = max(zmax, v.z)
			var mat: Material = m.surface_get_material(s)
			var mname: String = mat.resource_name if mat != null else "?"
			print("SURF mat=", mname, " n=", n, " pca_xy_deg=", rad_to_deg(fmod(rad_to_deg(th) + 180.0, 180.0)))
			print("   bbox x[", xmin, ",", xmax, "] y[", ymin, ",", ymax, "] z[", zmin, ",", zmax, "]")
	quit()
