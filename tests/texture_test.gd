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

	# ---- 3) stone cube micro: UVs == PBR atlas rect, in-cell, oriented ------
	# W0-PLUMB (12-18): the old law ("every uv == a 16px-atlas tile-3 corner
	# value") retired when opaque UVs moved to the 256px PBR atlas. New law:
	# corners are exactly TexturesPBR.uv_rect(stone) corners, texels land
	# strictly inside the cell, and the side-face orientation pins survive at
	# 256 scale (image row = floor(uv.y*H)-GUT: voxel top edge -> row 0,
	# bottom edge -> row 255). A v-flip counts 0 here — same guard that
	# protected the v13-v15 seam fix, now guarding the ported atlas.
	var rd := MT._blank_rd()
	WorldGen.set_block(rd, 1, 20, 1, Blocks.Id.STONE)
	var m := Mesher.build_chunk_mesh(rd, 0, 1, 0)
	var arr: Array = m.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[ArrayMesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[ArrayMesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arr[ArrayMesh.ARRAY_TEX_UV]
	check(uvs.size() == verts.size() and uvs.size() == 24, "stone cube uv count %d want 24" % uvs.size())
	var P3 := TexturesPBR
	var aw := float(P3.albedo_tex().get_width())
	var ah := float(P3.albedo_tex().get_height())
	var pr0: Rect2 = P3.uv_rect(0)  # stone tile (bake index 0)
	var corners: Array[Vector2] = [
		pr0.position,
		Vector2(pr0.position.x + pr0.size.x, pr0.position.y),
		Vector2(pr0.position.x + pr0.size.x, pr0.position.y + pr0.size.y),
		Vector2(pr0.position.x, pr0.position.y + pr0.size.y)]
	# float32 ulps: mesher math vs uv_rect() can differ ~1 ulp at ~0.5;
	# EPS=1e-6 stays 5 orders tighter than any real tile-column bug.
	var ymin := 1e20
	var ymax := -1e20
	for v3 in verts:
		ymin = minf(ymin, v3.y)
		ymax = maxf(ymax, v3.y)
	var ymid := (ymin + ymax) * 0.5 - 0.5  # above => a top-edge corner
	var side_top_row0 := 0
	var side_bot_row255 := 0
	for i in uvs.size():
		var hit := false
		for c in corners:
			if absf(uvs[i].x - c.x) < 1e-6 and absf(uvs[i].y - c.y) < 1e-6:
				hit = true
		check(hit, "uv[%d]=%s not a PBR stone-tile corner value" % [i, uvs[i]])
		var tx := int(floor(uvs[i].x * aw + 1e-4))
		check(tx >= P3.GUT and tx < P3.GUT + P3.TILE,
			"uv[%d] texel column %d escapes stone tile" % [i, tx])
		var ty_img := int(floor(uvs[i].y * ah)) - P3.GUT
		check(ty_img >= 0 and ty_img < P3.TILE,
			"uv[%d] texel row %d outside stone tile" % [i, ty_img])
		if absf(norms[i].y) < 0.5:
			if verts[i].y > ymid:
				if ty_img == 0:
					side_top_row0 += 1
			elif ty_img == P3.TILE - 1:
				side_bot_row255 += 1
	check(side_top_row0 == 8 and side_bot_row255 == 8,
		"side-face image-row pins top=%d bottom=%d want 8/8 (UV v orientation flipped?)" % [side_top_row0, side_bot_row255])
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
		check(mat.albedo_texture == (TexturesAtlas.texture() if is_w else TexturesPBR.albedo_tex()), "wrong atlas for UV layout")
		check(mat.texture_filter == (BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS if is_w else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC), "incorrect tile filtering")
		check(mat.vertex_color_use_as_albedo, "mat water=%s lost vertex-color modulate" % is_w)
		if is_w:
			check(mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED, "water mat lost transparency")
	L._sync_gfx_materials()
	var wm: StandardMaterial3D = L._mat_opaque()
	# W0-PLUMB (12-18): the opaque mirror moved from the 16px atlas to the
	# 256px PBR trio. These pins are the atlas<->material contract; the old
	# "textured/NEAREST" law survives only on water/leaf mirrors below.
	var P := TexturesPBR
	check(P.albedo_tex().get_width() == P.PITCH * P.COUNT and P.albedo_tex().get_height() == P.PITCH,
		"pbr atlas size %dx%d != %dx%d (bake_atlas out of date?)" % [
			P.albedo_tex().get_width(), P.albedo_tex().get_height(),
			P.PITCH * P.COUNT, P.PITCH])
	for t in range(P.COUNT):
		var pr: Rect2 = P.uv_rect(t)
		check(pr.position.x >= float(t * P.PITCH + P.GUT) / float(P.COUNT * P.PITCH) - 0.0001
			and pr.position.x + pr.size.x <= float((t + 1) * P.PITCH - P.GUT + 1.0) / float(P.COUNT * P.PITCH) + 0.0001,
			"uv_rect(%d) escapes its cell gutters" % t)
	for bid in P.FACES_PBR.keys():
		check(Blocks.is_opaque(bid) and bid != Blocks.Id.LEAF and bid != Blocks.Id.WATER,
			"FACES_PBR lists non-opaque id %d" % bid)
	check(wm.albedo_texture == P.albedo_tex(), "world_root opaque not on PBR atlas")
	check(wm.normal_enabled and wm.normal_texture == P.normal_tex(), "opaque PBR normal map missing")
	check(wm.roughness_texture == P.orm_tex()
		and wm.roughness_texture_channel == BaseMaterial3D.TEXTURE_CHANNEL_GREEN,
		"opaque ORM-G roughness law broken")
	check(wm.vertex_color_use_as_albedo == true,
		"12-18 dark-cave law: PBR opaque MUST multiply vertex color — COLOR "
		+ "carries pure skylight gray from the mesher (the pre-12-18 OFF verdict "
		+ "evicted M13 cave darkness with the palette muddle). Grayscale is "
		+ "asserted below: palette must NOT ride back in.")
	check(wm.texture_filter == BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC,
		"opaque PBR filter must be LINEAR_WITH_MIPMAPS_ANISOTROPIC (256px tiles minify; the NEAREST law was a 16px rule)")
	# 12-18: every opaque vertex COLOR must be pure gray (r==g==b) under PBR —
	# the channel carries skylight ONLY; a saturated color here means PALETTE
	# rode back into the PBR look (the muddle the v13 verdict rejected).
	var rd_g: Dictionary = WorldGen.generate_region(1337, 0, 0)
	var pa_g: Array = Mesher.build_chunk_arrays(rd_g, 8, 1, 8, {})
	var cc_g: PackedColorArray = pa_g[0][3]
	var gray_ok := cc_g.size() > 0
	for cix in cc_g.size():
		var cv: Color = cc_g[cix]
		if absf(cv.r - cv.g) > 0.0001 or absf(cv.g - cv.b) > 0.0001:
			gray_ok = false
			break
	check(gray_ok, "PBR opaque vertex COLOR must be pure light gray (palette locked out)")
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
	var wwm: ShaderMaterial = L._mat_water()
	check(wwm.shader == preload("res://scripts/water.gdshader") and wwm.get_shader_parameter("ripples") == L._gfx_textures_on(),
		"world water shader or texture toggle missing")

	print("ATLAS_HASH raw=%s png=%s unique_colors=%s" % [raw_a, png_sha, ",".join(color_counts)])
	if _fails > 0:
		print("TEXTURE_FAILED fails=%d" % _fails)
		quit(1)
	else:
		print("TEXTURE_OK atlas_raw_sha256=%s png_sha256=%s tiles=%d size=%dx%d stone_uv=%d water_uv=%d pins=%d unique_colors=%s mats=OK" % [
			raw_a, png_sha, Blocks.COUNT - 1, a.get_width(), a.get_height(),
			uvs.size(), wu.size(), side_top_row0 + side_bot_row255, ", ".join(color_counts)])
		quit(0)
