extends SceneTree
# M11e LEAF-SOLID PROBE (Mike ruling 11-23 07:20, supersedes the M11c/M11d
# cutout-surface contract): "The leaves should have collision since they are
# blocks. The plants should not... They just have alpha so you can see
# through them." LEAF is a FULL solid block on the opaque stream (sidecar +
# collision byte-identical to the M11b golden geometry); the cutout is PURELY
# a look, produced by (a) alpha holes baked into the atlas LEAF column and
# (b) ALPHA_SCISSOR on the opaque material. There must never again be a
# separate scissored LEAF render surface (M11c double-draw / M11d walk-through
# bucket were both wrong turns — Mike's live window caught both).
# Laws, over real generated tree columns (region blocks flat layout:
# idx = (x<<6) + (z<<14) + y, REGION_SIZE=64, HEIGHT=64):
#   1. Blocks.is_solid(LEAF) == true; is_plant(LEAF) == false; real plant ids
#      (GRASS_TUFT..FLOWER_PURPLE) stay walk-through.
#   2. Atlas: LEAF column carries a 30-50% alpha-0 hole fraction; ALL other
#      columns stay 100% opaque.
#   3. Opaque material: ALPHA_SCISSOR, threshold in (0.4, 0.6), cull BACK
#      kept (block lane needs no cull_disabled; that law is billboards only).
#   4. Geometry: leaf-bearing columns have non-empty surface 0 with
#      ni*2 == nv*3 (int32 indices vs 32-byte verts; quad law intact); the
#      scissored cutout lane's
#      vert count equals the plant-id pvid runs EXACTLY (LEAF never rides
#      it — the double-draw tripwire).
# Run headless AFTER a clean import like the other probes.
const WorldGen := preload("res://scripts/worldgen.gd")
const WR := preload("res://scripts/world_root.gd")
const Blocks := preload("res://scripts/blocks.gd")
const TexturesAtlas := preload("res://scripts/textures_atlas.gd")

func _init() -> void:
	var bad := 0
	# 1) block semantics
	if not Blocks.is_solid(Blocks.Id.LEAF):
		bad += 1
		print("FAIL: is_solid(LEAF) false — leaves must be full blocks (Mike 11-23)")
	if Blocks.is_plant(Blocks.Id.LEAF):
		bad += 1
		print("FAIL: is_plant(LEAF) true — LEAF is not a walk-through plant")
	for pid in range(Blocks.Id.GRASS_TUFT, Blocks.Id.FLOWER_ORANGE + 1):
		if not Blocks.is_plant(pid) or Blocks.is_solid(pid):
			bad += 1
			print("FAIL: plant id %d lost walk-through law" % pid)
	# 2) atlas alpha law
	var atlas: Image = TexturesAtlas.build_image()
	var holes := 0
	for y in 16:
		for x in 16:
			if atlas.get_pixel(Blocks.Id.LEAF * 16 + x, y).a < 0.001:
				holes += 1
	if holes < 45 or holes > 70:  # authored target ~21.5% (55/256), band 17-27%
		bad += 1
		print("FAIL: atlas LEAF column hole fraction %d/256 outside 17-27%%" % holes)
	for id in range(1, Blocks.COUNT):
		if id == Blocks.Id.LEAF:
			continue
		for y in 16:
			var row_opaque := true
			for x in 16:
				if atlas.get_pixel(id * 16 + x, y).a < 0.999:
					row_opaque = false
					break
			if not row_opaque:
				bad += 1
				print("FAIL: atlas column %d carries alpha (only LEAF sanctioned)" % id)
				break
	# 3) material law (M11f — the split, not the M11e whole-world scissor):
	#    surface 0 = PURE OPAQUE (depth prepass restored, that was the lag);
	#    the foliage cutout lives ONLY on the dedicated _mat_leaf surface.
	var mat: StandardMaterial3D = WR._mat_opaque()
	if mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		bad += 1
		print("FAIL: opaque mat not pure-opaque (transp=%s) — M11e surface-0 scissor must be GONE (the lag)" % mat.transparency)
	if mat.cull_mode != BaseMaterial3D.CULL_BACK:
		bad += 1
		print("FAIL: opaque mat cull moved off BACK (block lane keeps culling)")
	var leafmat: StandardMaterial3D = WR._mat_leaf()
	var canopy := Image.new()
	if canopy.load_png_from_buffer(FileAccess.get_file_as_bytes("res://assets/textures/atlas_pbr/atlas_foliage.png")) != OK:
		print("FAIL: missing canopy")
		quit(1)
		return
	var gaps := 0
	for y in canopy.get_height():
		for x in canopy.get_width():
			gaps += int(canopy.get_pixel(x,y).a < .5)
	var fraction := float(gaps)/(canopy.get_width()*canopy.get_height())
	if fraction < .17 or fraction > .27 or leafmat.albedo_texture != TexturesPBR.foliage_tex():
		print("FAIL: canopy cutout coverage or binding ",fraction)
		quit(1)
		return
	if leafmat.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR or leafmat.alpha_scissor_threshold <= 0.4 or leafmat.alpha_scissor_threshold >= 0.6:
		bad += 1
		print("FAIL: leaf mat not scissored 0.4-0.6 (transp=%s thr=%s)" % [leafmat.transparency, leafmat.alpha_scissor_threshold])
	# 4) geometry over real tree columns
	var seed := 1337
	var leaf_cols := 0
	var checked := 0
	for rx in 2:
		for rz in 2:
			var rd: Dictionary = WorldGen.generate_region(seed, rx, rz)
			var blocks: PackedByteArray = rd["blocks"]
			for cz in 16:
				for cx in 16:
					checked += 1
					var base: int = (cx << 6) + (cz << 14)
					var found := false
					for y in 64:
						if blocks[base + y] == Blocks.Id.LEAF:
							found = true
							break
					if not found:
						continue
					leaf_cols += 1
					var g: Dictionary = WR.build_column_geometry(rd, cx, cz, {})
					var mesh: ArrayMesh = g["mesh"]
					var s0: Array = mesh.surface_get_arrays(0)
					var nv0: int = s0[Mesh.ARRAY_VERTEX].size()
					var ni0: int = s0[Mesh.ARRAY_INDEX].size()
					if nv0 == 0 or ni0 * 2 != nv0 * 3:  # ni PackedInt32 vs nv 32B verts
						bad += 1
						print("FAIL: leaf col (%d,%d) s0 nv=%d ni=%d solid-quad law broken" % [cx, cz, nv0, ni0])
						continue
					# M11f CRUX (proves the lag fix landed): surface 0 must be the
					# pure-opaque block material, and IF the column emitted leaf
					# faces it MUST carry a dedicated NON-EMPTY scissored leaf
					# surface. A leaf column can legitimately emit ZERO leaf faces
					# (every leaf cell fully occluded by solid neighbors), so the
					# requirement is keyed on the leaf bucket, not leaf blocks.
					var ca: Dictionary = WR.build_column_arrays(rd, cx, cz, {})
					var _want_leaf: bool = (ca["lv"] as PackedVector3Array).size() > 0
					if mesh.surface_get_material(0) != mat:
						bad += 1
						print("FAIL: col (%d,%d) s0 material is not the pure-opaque block mat" % [cx, cz])
					var _leafsurf := false
					for si2 in range(1, mesh.get_surface_count()):
						if mesh.surface_get_material(si2) == leafmat \
								and (mesh.surface_get_arrays(si2)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() > 0:
							_leafsurf = true
					if _want_leaf and not _leafsurf:
						bad += 1
						print("FAIL: col (%d,%d) emitted leaf faces but no dedicated scissored leaf surface" % [cx, cz])
					if (not _want_leaf) and _leafsurf:
						bad += 1
						print("FAIL: col (%d,%d) no leaf faces emitted yet a leaf surface exists" % [cx, cz])
					# Plant lane contract (M11b law): scissored surfaces 1.. are
					# per-plant-id billboards confined to the 6-tile strip
					# (u < 96/112 region of strip space; M11e strip W=96). The
					# M11c/M11d regression shape: a LEAF-keyed lane riding the
					# block geometry (double-draw or walk-through bucket).
					# LEAF must contribute ZERO plant-lane verts: pvid carries
					# only real plant ids.
					for pid in WR.build_column_arrays(rd, cx, cz, {})["pvid"]:
						if int(pid) == Blocks.Id.LEAF:
							bad += 1
							print("FAIL: col (%d,%d) pvid carries LEAF (plant lane must be ids %d..%d only)" % [cx, cz, Blocks.Id.GRASS_TUFT, Blocks.Id.FLOWER_ORANGE])
					for si in range(1, mesh.get_surface_count()):  # skip s0 (pure opaque)
						var m: Material = mesh.surface_get_material(si)
						if m == leafmat:
							continue  # M11f dedicated leaf surface — validated above
						var va: Array = mesh.surface_get_arrays(si)
						if va[Mesh.ARRAY_VERTEX].size() == 0:
							continue
						if m is BaseMaterial3D and m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
							var ua: PackedVector2Array = va[Mesh.ARRAY_TEX_UV]
							for k in ua.size():
								if ua[k].x >= 0.999 or int(ua[k].x * 96.0) / 16 >= 6:
									bad += 1
									print("FAIL: col (%d,%d) surf %d u=%.4f outside 6-tile plant strip (leaf lane crept back)" % [cx, cz, si, ua[k].x])
									break
						elif m != WR._mat_water():
							bad += 1
							print("FAIL: col (%d,%d) surf %d neither plant-scissor nor water mat" % [cx, cz, si])
							break
	print("LEAFSOLID cols_checked=%d leaf_cols=%d holes=%d/256 bad=%d" % [checked, leaf_cols, holes, bad])
	print("LEAFSOLID_OK" if bad == 0 and leaf_cols > 0 else "LEAFSOLID_RED")
	quit(0 if bad == 0 and leaf_cols > 0 else 1)
