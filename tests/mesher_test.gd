extends SceneTree
## Headless W2 mesher test (per AGENTS.md verify loop).
## Run: <editor> --headless --path . --script res://tests/mesher_test.gd
## Micro-cases assert EXACT triangle counts (hand-derived below); the real-terrain
## patch asserts culling stays well under the naive all-faces bound.
## Ends with: MESHER_OK tris=... naive=... time=... (exit 1 on any FAIL)

const SEED := 1337
var _fails := 0


func check(cond: bool, msg: String) -> void:
	if not cond:
		print("FAIL: ", msg)
		_fails += 1


static func _blank_rd() -> Dictionary:
	var blocks := PackedByteArray()
	blocks.resize(256 * 256 * WorldGen.REGION_HEIGHT)  # all zero == Blocks.AIR
	var hm := PackedByteArray()
	hm.resize(256 * 256)
	return {
		"seed": 0, "rx": 0, "rz": 0,
		"size": 256, "height": WorldGen.REGION_HEIGHT, "sea": WorldGen.SEA_LEVEL,
		"blocks": blocks, "heightmap": hm,
	}


## Per-surface tri counts [s0, s1(0 if absent)]; index mode via SurfaceTool.index().
static func _surface_tris(mesh: ArrayMesh) -> Array[int]:
	var out: Array[int] = [0, 0]
	for s in mesh.get_surface_count():
		var a: Array = mesh.surface_get_arrays(s)
		var idx: PackedInt32Array = a[ArrayMesh.ARRAY_INDEX]
		var tris: int = idx.size() / 3 if idx.size() > 0 else (a[ArrayMesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		out[s] = tris
	return out


func _initialize() -> void:
	# ---- micro-cases on a blank region --------------------------------------
	var b := _blank_rd()

	# a) single stone cube at (1,20,1) in chunk (0,1,0): 6 faces = 12 tris.
	WorldGen.set_block(b, 1, 20, 1, Blocks.Id.STONE)
	var m := Mesher.build_chunk_mesh(b, 0, 1, 0)
	var st := _surface_tris(m)
	check(m.get_surface_count() == 1 and st[0] == 12, "a) single cube tris=%s surfaces=%d" % [st, m.get_surface_count()])

	# b) + adjacent cube at (2,20,1): shared pair hidden -> 24 - 4 = 20 tris.
	WorldGen.set_block(b, 2, 20, 1, Blocks.Id.STONE)
	st = _surface_tris(Mesher.build_chunk_mesh(b, 0, 1, 0))
	check(st[0] == 20, "b) two cubes tris=" + str(st) + " want 20")

	# c) 2x2x2 solid at (4..5, 20..21, 4..5): 6 sides * 4 quads = 24 quads = 48 tris.
	for dx in 2:
		for dy in 2:
			for dz in 2:
				WorldGen.set_block(b, 4 + dx, 20 + dy, 4 + dz, Blocks.Id.STONE)
	st = _surface_tris(Mesher.build_chunk_mesh(b, 0, 1, 0))
	check(st[0] == 48 + 20, "c) 2x2x2 plus earlier cubes tris=" + str(st) + " want 68")

	# d) water column over stone at x=7,z=7: stone(7,19,7) all-air-sides 12 tris;
	#    water y=20 (4 sides = 4 quads) + y=21 (top + 4 sides = 5 quads)
	#    = 9 quads = 18 water tris.
	WorldGen.set_block(b, 7, 19, 7, Blocks.Id.STONE)
	WorldGen.set_block(b, 7, 20, 7, Blocks.Id.WATER)
	WorldGen.set_block(b, 7, 21, 7, Blocks.Id.WATER)
	m = Mesher.build_chunk_mesh(b, 0, 1, 0)
	st = _surface_tris(m)
	check(st[0] == 68 + 12 and st[1] == 18, "d) water column tris=" + str(st) + " want [80,18]")

	# e) floating lone water cube at region corner (0,20,0): every neighbor is
	#    air/foreign-region-air/y>=64-air -> 6 faces, and boundary faces ARE drawn
	#    (foreign region sampled as AIR). Also: water bottom against air draws.
	var b2 := _blank_rd()
	WorldGen.set_block(b2, 0, 20, 0, Blocks.Id.WATER)
	m = Mesher.build_chunk_mesh(b2, 0, 1, 0)
	st = _surface_tris(m)
	check(m.get_surface_count() == 1 and st[0] == 12, "e) lone water cube tris=%s surfaces=%d want [12,0]/1 surf" % [st, m.get_surface_count()])

	# f) cross-chunk-boundary culling: stone pair (15,20,7)+(16,20,7) straddles
	#    cx=0/cx=1. Each chunk must cull the shared face: 5 faces = 10 tris each.
	WorldGen.set_block(b2, 15, 20, 7, Blocks.Id.STONE)
	WorldGen.set_block(b2, 16, 20, 7, Blocks.Id.STONE)
	st = _surface_tris(Mesher.build_chunk_mesh(b2, 0, 1, 0))
	check(st[0] == 10 and st[1] == 12, "f) chunk0: stone@15 culled +X (surf0=10) + lone water cube (surf1=12) got " + str(st) + " want [10,12]")
	st = _surface_tris(Mesher.build_chunk_mesh(b2, 1, 1, 0))
	check(st[0] == 10, "f) chunk1 cube@16 culled at boundary tris=" + str(st) + " want 10")

	# g) bedrock convention: solid at y=0 -> bottom face culled (y=-1 = solid).
	var b3 := _blank_rd()
	WorldGen.set_block(b3, 3, 0, 3, Blocks.Id.STONE)
	st = _surface_tris(Mesher.build_chunk_mesh(b3, 0, 0, 0))
	check(st[0] == 10, "g) floor cube at y=0 tris=" + str(st) + " want 10 (bottom culled)")

	# h) COLOR channel written (tint present) and matches vertex count.
	m = Mesher.build_chunk_mesh(b, 0, 1, 0)
	var a: Array = m.surface_get_arrays(0)
	var cols: PackedColorArray = a[ArrayMesh.ARRAY_COLOR]
	check(cols.size() == (a[ArrayMesh.ARRAY_VERTEX] as PackedVector3Array).size() and cols.size() > 0, "h) color channel size=%d" % cols.size())
	# top face vertices (normal +Y) must be brighter than bottom face vertices
	var top_r := 0.0
	var bot_r := 1.0
	for i in cols.size():
		var nrm: Vector3 = (a[ArrayMesh.ARRAY_NORMAL] as PackedVector3Array)[i]
		if nrm.y > 0.5:
			top_r = maxf(top_r, cols[i].r)
		elif nrm.y < -0.5:
			bot_r = minf(bot_r, cols[i].r)
	check(top_r > bot_r * 1.5, "h) top tint (%.2f) should be well brighter than bottom (%.2f)" % [top_r, bot_r])

	print("MICRO_DONE fails=%d" % _fails)

	# ---- real terrain: 4x4x4-chunk patch, seed 1337 region (0,0) -------------
	var rd := WorldGen.generate_region(SEED, 0, 0)
	# patch window: cx 0..3, cz 12..15, cy 0..3 (W1 seed puts water in the cz>=12 band)
	var total := 0
	var water_total := 0
	var nonair := 0
	var t0 := Time.get_ticks_msec()
	for cx in 4:
		for cz0 in range(12, 16):
			for cy in WorldRoot.CHUNKS_Y:
				var cm := Mesher.build_chunk_mesh(rd, cx, cy, cz0)
				var per: Array[int] = []
				for s in cm.get_surface_count():
					var aa: Array = cm.surface_get_arrays(s)
					var idx: PackedInt32Array = aa[ArrayMesh.ARRAY_INDEX]
					per.append(idx.size() / 3 if idx.size() > 0 else (aa[ArrayMesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3)
				# last surface (index 1) is water iff two surfaces; single-surface
				# chunks: water-only vs opaque distinguished by material alpha < 1.
				var watert := 0
				if cm.get_surface_count() == 2:
					watert = per[1]
				elif cm.get_surface_count() == 1:
					var mat: StandardMaterial3D = cm.surface_get_material(0)
					if mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
						watert = per[0]
				total += per[0] if per.size() > 0 else 0
				water_total += watert
				# naive bound: every non-air voxel in this chunk emits all 6 faces
				var blocks: PackedByteArray = WorldGen.chunk_bytes(rd, cx, cy, cz0)
				for v in blocks:
					if v != Blocks.Id.AIR:
						nonair += 1
	var mesh_ms := Time.get_ticks_msec() - t0
	var naive := nonair * 12  # 6 faces * 2 tris per voxel, zero culling

	print("PATCH tris=%d water_tris=%d naive=%d nonair_voxels=%d chunks=256 window=cx0-3,cz12-15,cy0-15" % [total, water_total, naive, nonair])
	check(total > 1000, "patch generated plausible tri count (%d)" % total)
	check(total * 4 < naive, "patch tris %d should be well under naive %d/4" % [total, naive])
	check(water_total > 0, "patch must contain visible water faces (water_tris=%d)" % water_total)
	check(_fails == 0, "micro-cases: %d failures" % _fails)

	if _fails > 0:
		print("MESHER_FAILED fails=%d" % _fails)
		quit(1)
	else:
		print("MESHER_OK tris=%d naive=%d ratio=%.1fx time=%dms water_tris=%d" % [total, naive, float(naive) / float(total), mesh_ms, water_total])
		quit(0)
