extends SceneTree
## M5b: source pixels, tile color floor, mipmaps, UVs and material wiring.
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

	check(a.get_size() == Vector2i(TexturesAtlas.W, TexturesAtlas.H), "atlas dimensions")
	var cached := TexturesAtlas.texture().get_image()
	check(cached.has_mipmaps(), "cached texture missing mipmaps")
	cached.clear_mipmaps()
	check(_sha(cached.get_data()) == raw_a, "cached texture base differs")
	var sigs := {}
	var color_counts := []
	for id in range(1, Blocks.COUNT):
		var tile := Image.new()
		check(tile.load_png_from_buffer(FileAccess.get_file_as_bytes(TexturesAtlas.SOURCES[id])) == OK, "source decode")
		var colors := {}
		for y in TexturesAtlas.TILE:
			for x in TexturesAtlas.TILE:
				var p := a.get_pixel(id * TexturesAtlas.TILE + x, y)
				# M11e law (Mike ruling 11-23): the atlas carries ONE sanctioned
				# cutout column — LEAF. Leaves are full solid blocks (collision,
				# sidecar, stand-on) whose LOOK has alpha holes ("they just have
				# alpha so you can see through them"). Every other column stays
				# 100% opaque or the atlas law is back to sliding.
				if id == Blocks.Id.LEAF:
					check(p.r < 0.999 or p.g < 0.999 or p.b < 0.999 or p.a > 0.001, "leaf texel fully empty")
				else:
					check(p.a > 0.999, "source tile must be opaque (only LEAF may carry alpha)")
				check(p == tile.get_pixel(x, y), "atlas must preserve source pixels")
				colors[p.to_rgba32()] = true
		check(colors.size() >= 2, "tile %s unique colors %d < 2 (flat)" % [Blocks.NAMES[id], colors.size()])
		color_counts.append(str(colors.size()))
		var sig := _sha(tile.get_data())
		check(not sigs.has(sig), "duplicate tile")
		sigs[sig] = true
	for y in TexturesAtlas.H:
		for x in TexturesAtlas.TILE:
			check(a.get_pixel(x, y).a == 0.0, "air must stay transparent")

	# ---- 3) stone cube micro: UVs == uv_of reference, in-column, pinned ------
	var rd := MT._blank_rd()
	WorldGen.set_block(rd, 1, 20, 1, Blocks.Id.STONE)
	var m := Mesher.build_chunk_mesh(rd, 0, 1, 0)
	var arr: Array = m.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[ArrayMesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[ArrayMesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arr[ArrayMesh.ARRAY_TEX_UV]
	check(uvs.size() == verts.size() and uvs.size() == 24, "stone cube uv count %d want 24" % uvs.size())
	# expected corner set for tile id == Blocks.Id.STONE (3). Atlas coords are
	# dyadic ONLY while W is a power of two; COUNT=9 => W=144 (M10 sapling
	# hotfix) and /144 rounds, so mesher math vs uv_of() can differ by ~1 ulp.
	# Compare with EPS (float32 ulp at ~0.5 is ~6e-8; EPS=1e-6 is ~16 ulps —
	# still 5 orders tighter than any real tile-column bug).
	var corners: Array[Vector2] = []
	for ul in [0.0, 1.0]:
		for vl in [0.0, 1.0]:
			corners.append(TexturesAtlas.uv_of(Blocks.Id.STONE, ul, vl))
	var _corner_hit := func(uv: Vector2) -> bool:
		for c in corners:
			if absf(uv.x - c.x) < 1e-6 and absf(uv.y - c.y) < 1e-6:
				return true
		return false
	var t0 := float(Blocks.Id.STONE * 16 + 0.5) / float(TexturesAtlas.W)
	var t1 := float(Blocks.Id.STONE * 16 + 15.5) / float(TexturesAtlas.W)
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
		check(_corner_hit.call(uvs[i]), "uv[%d]=%s not a tile-3 corner value" % [i, uvs[i]])
		if uvs[i].x >= t0 - 1e-6 and uvs[i].x <= t1 + 1e-6:  # f32 ulp on /144 (real bugs are >=1/144)
			in_col += 1
		# NEAREST sample point: texel column must land inside the stone tile
		var col := int(floor(uvs[i].x * float(TexturesAtlas.W) + 1e-4))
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
	check(absf(probe_tl.x * float(TexturesAtlas.W) - (Blocks.Id.STONE * 16 + 0.5)) < 1e-3 and absf(probe_tl.y * 16.0 - 0.5) < EPS,
		"uv_of origin not at stone-tile texel (0,0) center: %s" % probe_tl)
	check(px.a > 0.999 and px.get_luminance() > 0.0, "known pixel stone(0,0) degenerate: %s" % px)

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
		var col2 := int(floor(wu[i].x * float(TexturesAtlas.W) + 1e-4))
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
		check(mat.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS, "mat water=%s not NEAREST (blurry blocks)" % is_w)
		check(mat.vertex_color_use_as_albedo, "mat water=%s lost vertex-color modulate" % is_w)
		if is_w:
			check(mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED, "water mat lost transparency")
	var wm: StandardMaterial3D = L._mat_opaque()
	check(wm.albedo_texture == TexturesAtlas.texture() and wm.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS,
		"world_root opaque mirror not textured/NEAREST")
	# M11f: surface 0 (opaque) must be PURE OPAQUE — the M11e whole-world scissor
	# killed the depth prepass for every block (Mike 08:19 "lags really bad",
	# measured 357 vs 497 fps). The LEAF cutout moved to a dedicated scissored
	# surface. If opaque re-acquires a scissor, the lag is back; if leaf mat loses
	# its scissor, foliage silently re-solidifies. Both are guarded here.
	check(wm.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED,
		"opaque surface not pure-opaque (transp=%s) — M11e surface-0 scissor must stay gone (the lag)" % wm.transparency)
	var lm: StandardMaterial3D = L._mat_leaf()
	check(lm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR and lm.alpha_scissor_threshold > 0.4 and lm.alpha_scissor_threshold < 0.6,
		"leaf mat lost its dedicated scissor (transp=%s thr=%s) — foliage would re-solidify" % [lm.transparency, lm.alpha_scissor_threshold])
	var wwm: StandardMaterial3D = L._mat_water()
	check(wwm.albedo_texture == TexturesAtlas.texture() and wwm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED,
		"world_root water mirror broken")

	print("ATLAS_HASH raw=%s png=%s unique_colors=%s" % [raw_a, png_sha, ",".join(color_counts)])
	if _fails > 0:
		print("TEXTURE_FAILED fails=%d" % _fails)
		quit(1)
	else:
		print("TEXTURE_OK atlas_raw_sha256=%s png_sha256=%s tiles=%d size=%dx%d stone_uv=%d water_uv=%d pins=%d unique_colors=%s mats=OK" % [
			raw_a, png_sha, Blocks.COUNT - 1, a.get_width(), a.get_height(),
			uvs.size(), wu.size(), pins, ", ".join(color_counts)])
		quit(0)
