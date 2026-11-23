extends SceneTree
const WorldGen := preload("res://scripts/worldgen.gd")
const WR := preload("res://scripts/world_root.gd")
const Blocks := preload("res://scripts/blocks.gd")
func _init() -> void:
	var rd: Dictionary = WorldGen.generate_region(4242, 3, 6)
	# corridor from play SPAWN (254.5,33.45,99.5): region rx=3 rz=6? compute cx,cz local
	# global x 254 -> rx=3 (192..255) cx=62; z 99 -> rz=6 (96..159) cz=3
	var g := WR.build_column_geometry(rd, 62, 3, {})
	var mesh: ArrayMesh = g["mesh"]
	print("surfaces=", mesh.get_surface_count())
	for si in mesh.get_surface_count():
		var m: Material = mesh.surface_get_material(si)
		var va: Array = mesh.surface_get_arrays(si)
		print("surf %d nv=%d mat=%s transp=%s" % [si, va[Mesh.ARRAY_VERTEX].size(), str(m), m.transparency if m else -1])
	# solid map in front of spawn looking +X with -0.9 pitch: sample ray
	var eye := Vector3(254.5, 33.45 + 1.42, 99.5)
	var dir := Vector3(1, 0, 0).rotated(Vector3(0,0,1), -0.9)
	var p := eye
	var t := 0.0
	while t < 8.0:
		var c := Vector3i(int(floor(p.x)) & 63, int(floor(p.y)), int(floor(p.z)) & 63)
		var id: int = rd["blocks"][(c.x << 6) + (c.z << 14) + c.y]
		if Blocks.is_solid(id):
			print("HIT t=%.2f cell=%s id=%d" % [t, str(Vector3i(int(floor(p.x)), int(floor(p.y)), int(floor(p.z)))), id])
			quit(0)
			return
		p += dir * 0.25
		t += 0.25
	print("MISS id-last=%d end_cell=%s" % [id, str(p)])
	quit(0)
