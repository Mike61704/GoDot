extends SceneTree
# M11 scatter census probe (throwaway): region (0,0) seed 1337 — plant counts
# overall + inside the persist gate's 24-column walk window (x85..100 z55..70)
# + the stream window, and the exact cells integration walks/places near.
func _initialize() -> void:
	var rd: Dictionary = WorldGen.generate_region(1337, 0, 0)
	var blocks: PackedByteArray = rd["blocks"]
	var hm: PackedByteArray = rd["heightmap"]
	var total := {}
	var win := 0
	var near := []
	for y in WorldGen.REGION_HEIGHT:
		for z in 256:
			for x in 256:
				var id: int = blocks[y + (x << 8) + (z << 16)]
				if Blocks.is_plant(id):
					var n: String = Blocks.NAMES[id]
					total[n] = int(total.get(n, 0)) + 1
					if x >= 85 and x <= 100 and z >= 55 and z <= 70:
						win += 1
					if (x == 93 and z == 66) or (x == 89 and z == 65) or (x == 94 and z == 66):
						near.append("%s@(%d,%d,%d)" % [n, x, y, z])
	var s := 0
	for k in total: s += total[k]
	print("SCATTER_CENSUS total=%d win24=%d" % [s, win])
	for k in total.keys():
		print("  %s=%d" % [k, total[k]])
	print("NEAR_CELLS %s" % str(near))
	# heightmap sanity: plant cell must sit at hm+1 over grass
	var bad := 0
	for z in 256:
		for x in 256:
			var top: int = hm[x + z * 256]
			if blocks[_i(x, top + 1, z)] >= Blocks.Id.GRASS_TUFT:
				if blocks[_i(x, top, z)] != Blocks.Id.GRASS:
					bad += 1
	print("HM_LAW bad=%d (plant above hm+1 but hm cell not grass)" % bad)
	quit(0)

static func _i(x: int, y: int, z: int) -> int:
	return y + (x << 8) + (z << 16)
