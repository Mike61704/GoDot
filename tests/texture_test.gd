extends SceneTree
## M3a texture gate (task t_3147a1da): procedural atlas + mesher UV pipeline.
## Run: <editor> --headless --path <repo> --script res://tests/texture_test.gd
##
## Proves, headless:
##   1) atlas determinism: built twice in-process -> identical sha256 (raw
##      pixel bytes AND PNG buffer); the cached texture() agrees.
##   2) tile sanity + distinctness: all 7 block tiles fully opaque, luma
##      inside the design band, and no two tiles have equal sampled bytes.
##   2b) M3a2 GRAIN-AMP contract: per-tile luminance SD >= 18 on the 0..255
##      scale (visible Minecraft-style grain — the whole point of the
##      milestone; objective floor, pixel math is the arbiter, not eyes),
##      and each tile's mean pinned inside the M3a baseline +/-10% window
##      (palette x tile final shades must keep reading as the M2 world).
##      The full mean/SD table is printed for the record.
##   3) UV mapping on known pixels: a lone STONE cube's face UVs land
##      exactly on TexturesAtlas.uv_of(tile=STONE) corner values (within
##      float-associativity eps), stay strictly inside the stone tile column
##      (NEAREST can never read a neighbour's texel), and side-face TOP
##      corners sample image row 0 (orientation pin — log bark direction).
##      Each pinned corner is then cross-sampled against the atlas pixel the
##      renderer would read at that texel center.
##   4) water surface UVs land on tile WATER (surface 1 contract).
##   5) materials: mesher opaque+water AND the world_root mirrors all carry
##      albedo_texture == the shared atlas texture, NEAREST filtering, and
##      vertex_color_use_as_albedo still true (palette x tint = the modulate).
##
## Ends with: TEXTURE_OK atlas_raw=... png=... tiles=... grain_sd=[...]
## (exit 1 on any FAIL)

const MT := preload("res://tests/mesher_test.gd")        # _blank_rd reuse
const L := preload("res://scripts/world_root.gd")        # material mirrors
const EPS := 1e-9

var _fails := 0


func check(cond: bool, msg: String) -> void:
	if not cond:
		print("FAIL: ", msg)
		_fails += 1


static func _sha(b: PackedByteArray) -> String:
	var hc := HashingContext.new()
	hc.start(HashingContext.HASH_SHA256)
	hc.update(b)
	return hc.finish().hex_encode()


func _initialize() -> void:
	# ---- 1) determinism ----------------------------------------------------
	var a := TexturesAtlas.build_image()
	var b := TexturesAtlas.build_image()
	var raw_a := _sha(a.get_data())
	var raw_b := _sha(b.get_data())
	check(raw_a == raw_b, "atlas raw sha differs across builds: %s vs %s" % [raw_a.left(16), raw_b.left(16)])
	check(raw_a == TexturesAtlas.raw_sha(), "raw_sha() helper disagrees with fresh build")
	var png_sha := TexturesAtlas.png_sha()
	check(png_sha == _sha(a.save_png_to_buffer()), "png_sha() helper disagrees with fresh build")

	# ---- 2) tile sanity + distinctness --------------------------------------
	var sigs := {}
	for id in range(1, Blocks.COUNT):
		var distinct := true
		var sig := ""
		for ty in TexturesAtlas.TILE:
			for tx in TexturesAtlas.TILE:
				var p := a.get_pixel(id * TexturesAtlas.TILE + tx, ty)
				check(p.a > 0.999, "tile %d px (%d,%d) not opaque (a=%.3f)" % [id, tx, ty, p.a])
				var l := p.get_luminance()
				check(l > 0.30 and l <= 1.0 + EPS, "tile %d px (%d,%d) luma out of band: %.3f" % [id, tx, ty, l])
				if (tx * 5 + ty) % 8 == 0:  # 32 sampled bytes per tile signature
					sig += "%02x%02x%02x" % [int(round(p.r * 255)), int(round(p.g * 255)), int(round(p.b * 255))]
		if sigs.has(sig):
			check(false, "tiles %d and %d identical (seed collision in design)" % [id, int(sigs[sig])])
		sigs[sig] = id
		distinct = true
	check(sigs.size() == Blocks.COUNT - 1, "expected %d distinct tiles, got %d" % [Blocks.COUNT - 1, sigs.size()])

	# ---- 2b) M3a2 grain amplitude: per-tile SD floor + mean window --------
	# base_mean = M3a baseline per-tile mean luminance (0..255 scale) as
	# measured on main fcf90e3 by the t_8fa5ff84 probe. The +/-10% window
	# around each is the "still reads as the M2 world" contract; the
	# SD >= 18 floor is the visible-grain objective (pixel math, not eyes).
	var base_mean := [206.5, 192.1, 210.9, 227.2, 226.0, 204.3, 216.9]
	var sd_list := []
	for id in range(1, Blocks.COUNT):
		var gn := 0
		var gs := 0.0
		var gs2 := 0.0
		for ty in TexturesAtlas.TILE:
			for tx in TexturesAtlas.TILE:
				var gl := a.get_pixel(id * TexturesAtlas.TILE + tx, ty).get_luminance() * 255.0
				gn += 1
				gs += gl
				gs2 += gl * gl
		var gmean := gs / gn
		var gsd := sqrt(maxf(gs2 / gn - gmean * gmean, 0.0))
		var bm: float = base_mean[id - 1]
		sd_list.append("%.1f" % gsd)
		print("lum_stats tile=%d name=%s mean=%.2f base=%.1f sd=%.2f" % [id, Blocks.NAMES[id], gmean, bm, gsd])
		check(gsd >= 18.0, "tile %d (%s) luminance SD %.2f < 18.0 grain floor" % [id, Blocks.NAMES[id], gsd])
		check(gmean >= bm * 0.9 and gmean <= bm * 1.1,
			"tile %d (%s) mean %.2f outside M3a +/-10%% window [%.1f, %.1f]" % [id, Blocks.NAMES[id], gmean, bm * 0.9, bm * 1.1])

	# ---- 3) stone cube micro: UVs == uv_of reference, in-column, pinned ------
	var rd := MT._blank_rd()
	WorldGen.set_block(rd, 1, 20, 1, Blocks.Id.STONE)
	var m := Mesher.build_chunk_mesh(rd, 0, 1, 0)
	var arr: Array = m.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[ArrayMesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[ArrayMesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arr[ArrayMesh.ARRAY_TEX_UV]
	check(uvs.size() == verts.size() and uvs.size() == 24, "stone cube uv count %d want 24" % uvs.size())
	# expected corner set for tile id == Blocks.Id.STONE (3). All atlas coords
	# are exact dyadic rationals (/128, /16 of half-integers), so the inlined
	# mesher math and uv_of() agree BIT-EXACTLY — dictionary keys hold.
	var corners := {}
	for ul in [0.0, 1.0]:
		for vl in [0.0, 1.0]:
			corners[TexturesAtlas.uv_of(Blocks.Id.STONE, ul, vl)] = true
	var t0 := float(Blocks.Id.STONE * 16 + 0.5) / 128.0
	var t1 := float(Blocks.Id.STONE * 16 + 15.5) / 128.0
	# voxel vertical extent for the orientation pin (verts are chunk-local ints)
	var ymin := 1e20
	var ymax := -1e20
	for v3 in verts:
		ymin = minf(ymin, v3.y)
		ymax = maxf(ymax, v3.y)
	var ymid := (ymin + ymax) * 0.5 - 0.5  # above => a top-edge corner
	var in_col := 0
	var pins := 0
	var side_top_row0 := 0
	var side_bot_row15 := 0
	for i in uvs.size():
		check(corners.has(uvs[i]), "uv[%d]=%s not a tile-3 corner value" % [i, uvs[i]])
		if uvs[i].x >= t0 - EPS and uvs[i].x <= t1 + EPS:
			in_col += 1
		# NEAREST sample point: texel column must land inside the stone tile
		var col := int(floor(uvs[i].x * 128.0))
		check(col >= Blocks.Id.STONE * 16 and col < Blocks.Id.STONE * 16 + 16,
			"uv[%d] texel column %d escapes stone tile" % [i, col])
		# cross-sample the atlas pixel the renderer reads at this corner
		var tx := col - Blocks.Id.STONE * 16
		var ty := int(floor(uvs[i].y * 16.0))
		check(ty >= 0 and ty < 16, "uv[%d] texel row %d out of atlas" % [i, ty])
		if a.get_pixel(Blocks.Id.STONE * 16 + tx, ty).a > 0.999:
			pins += 1
		# orientation pin: side-face corners at the voxel's TOP y edge must
		# sample the tile's top image row (and bottom edge row 15) — this is
		# what keeps log bark streaks vertical; a v-flip would count 0 here.
		if absf(norms[i].y) < 0.5:
			if verts[i].y > ymid:
				if ty == 0:
					side_top_row0 += 1
			elif ty == 15:
				side_bot_row15 += 1
	check(in_col == uvs.size(), "only %d/%d uvs inside stone column" % [in_col, uvs.size()])
	check(pins == uvs.size(), "only %d/%d corner samples hit opaque stone-tile texels" % [pins, uvs.size()])
	check(side_top_row0 == 8 and side_bot_row15 == 8,
		"side-face row pins top=%d bottom=%d want 8/8 (UV v orientation flipped?)" % [side_top_row0, side_bot_row15])
	# known-pixel equality: corner texel of the stone tile == atlas at that texel
	var probe_tl := TexturesAtlas.uv_of(Blocks.Id.STONE, 0.0, 0.0)
	var px := a.get_pixel(Blocks.Id.STONE * 16, 0)
	check(absf(probe_tl.x * 128.0 - (Blocks.Id.STONE * 16 + 0.5)) < EPS and absf(probe_tl.y * 16.0 - 0.5) < EPS,
		"uv_of origin not at stone-tile texel (0,0) center: %s" % probe_tl)
	check(px.a > 0.999 and px.get_luminance() > 0.30, "known pixel stone(0,0) degenerate: %s" % px)

	# ---- 4) water column micro: surface 1 UVs ride tile WATER ---------------
	var rd2 := MT._blank_rd()
	WorldGen.set_block(rd2, 7, 19, 7, Blocks.Id.STONE)
	WorldGen.set_block(rd2, 7, 20, 7, Blocks.Id.WATER)
	WorldGen.set_block(rd2, 7, 21, 7, Blocks.Id.WATER)
	var m2 := Mesher.build_chunk_mesh(rd2, 0, 1, 0)
	check(m2.get_surface_count() == 2, "water micro wants 2 surfaces, got %d" % m2.get_surface_count())
	var wu: PackedVector2Array = m2.surface_get_arrays(1)[ArrayMesh.ARRAY_TEX_UV]
	var wv: PackedVector3Array = m2.surface_get_arrays(1)[ArrayMesh.ARRAY_VERTEX]
	check(wu.size() == wv.size() and wu.size() > 0, "water uv size %d vs verts %d" % [wu.size(), wv.size()])
	for i in wu.size():
		var col2 := int(floor(wu[i].x * 128.0))
		check(col2 >= Blocks.Id.WATER * 16 and col2 < Blocks.Id.WATER * 16 + 16,
			"water uv[%d] texel column %d outside water tile" % [i, col2])

	# ---- 5) material contract: atlas albedo + NEAREST + vertex modulate -----
	for pair in [[m.surface_get_material(0), false], [m2.surface_get_material(1), true]]:
		var mat: StandardMaterial3D = pair[0]
		var is_w: bool = pair[1]
		check(mat != null, "material missing (water=%s)" % is_w)
		if mat == null:
			continue
		check(mat.albedo_texture == TexturesAtlas.texture(), "mat water=%s albedo_texture not the shared atlas" % is_w)
		check(mat.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST, "mat water=%s not NEAREST (blurry blocks)" % is_w)
		check(mat.vertex_color_use_as_albedo, "mat water=%s lost vertex-color modulate" % is_w)
		if is_w:
			check(mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED, "water mat lost transparency")
	var wm: StandardMaterial3D = L._mat_opaque()
	check(wm.albedo_texture == TexturesAtlas.texture() and wm.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST,
		"world_root opaque mirror not textured/NEAREST")
	var wwm: StandardMaterial3D = L._mat_water()
	check(wwm.albedo_texture == TexturesAtlas.texture() and wwm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED,
		"world_root water mirror broken")

	if _fails > 0:
		print("TEXTURE_FAILED fails=%d" % _fails)
		quit(1)
	else:
		print("TEXTURE_OK atlas_raw_sha256=%s png_sha256=%s tiles=%d size=%dx%d stone_uv=%d water_uv=%d pins=%d grain_sd=%s mats=OK" % [
			raw_a, png_sha, Blocks.COUNT - 1, a.get_width(), a.get_height(),
			uvs.size(), wu.size(), pins, ", ".join(sd_list)])
		quit(0)
