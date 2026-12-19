extends SceneTree
# 12-18 light_probe: shaft + lateral tunnel brightness audit (set_block keeps
# hm honest itself). Prints baked vertex brightness bands around the dig.
func _init() -> void:
	var rd: Dictionary = WorldGen.generate_region(4242, 0, 0)
	var cx := 128
	var cz := 128
	var surf: int = WorldGen.column_height(rd, cx, cz)
	for y in range(surf, 7, -1):
		WorldGen.set_block(rd, cx, y, cz, 0)
	for i in range(1, 13):
		WorldGen.set_block(rd, cx + i, 20, cz, 0)
		WorldGen.set_block(rd, cx + i, 21, cz, 0)
	print("surf=", surf, " hm_shaft=", WorldGen.column_height(rd, cx, cz), " hm_tun5=", WorldGen.column_height(rd, cx + 5, cz))
	var pa: Array = Mesher.build_chunk_arrays(rd, cx / 16, 1, cz / 16, {})
	var arrs: Array = pa[0]
	var col: PackedColorArray = arrs[3]
	var vtx: PackedVector3Array = arrs[0]
	var bands := {}
	for i in range(vtx.size()):
		var key := int(vtx[i].y / 4.0) * 4
		if not bands.has(key):
			bands[key] = [0.0, 0]
		bands[key][0] += col[i].v
		bands[key][1] += 1
	for k in [surf, 24, 20, 16, 12, 8]:
		if bands.has(k):
			print("band y=", k, " mean_bright=", "%.3f" % (bands[k][0] / bands[k][1]), " n=", bands[k][1])
	print("PROBE_DONE")
	quit(0)
