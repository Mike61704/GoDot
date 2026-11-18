class_name TexturesAtlas
extends RefCounted
## M3a procedural block-texture atlas (task t_3147a1da); M3a2 grain
## amplitude rework (task t_8fa5ff84).
##
## ONE row of 16px tiles; the tile column index == the Blocks.Id value
## (air/id 0 is an unused transparent placeholder column), so per-face tile
## selection in the mesher is just "tile = block id" — no lookup table.
##
## Tile layout table (column = Blocks.Id, pixel x = id*TILE .. id*TILE+15):
##   0 air    unused (RGBA 0,0,0,0) — never meshed
##   1 grass  2x2 lumped speckle + fine sparkles, green accent
##   2 dirt   chunky clods + pebble dark specks, warm accent
##   3 stone  2x2 patchy mottle + crack darkening, cool accent
##   4 sand   fine low-contrast grain (keeps the old pale read)
##   5 water  crossed ripple bands + sparkle (tamed by the band)
##   6 log    vertical bark streaks (varies along x, ~flat along y), grooves
##   7 leaf   2x2 chunky blobs + dark canopy gaps, green accent
## ADDING A BLOCK: append the id to Blocks.Id (enum + NAMES/PALETTE/CHARS);
## atlas width W is derived from Blocks.COUNT, so the new column appears
## automatically — add the _fill_tile p1/p2 noise character (and band
## params) and you're done. UVs, the mesher, and the tests all follow the id.
##
## DESIGN (deliberate, matches the card's "keep the old capture reading the
## same world"): tiles carry LUMINANCE DETAIL only (per-tile band; tiny hue
## accents <=0.06); the block hue and the top/side directional shading stay
## in the mesh COLOR channel exactly as W2 shipped them. The material
## multiplies albedo_texture x vertex_color (vertex_color_use_as_albedo is
## already on), so final shade == palette x face-tint x tile-luma: the same
## palette math that produced the M2 captures, now with per-pixel detail.
##
## M3a2 GRAIN-AMP — why a NORMALIZE-then-REMAP design: FastNoiseLite at the
## default frequency=1.0 has a long inner correlation scale (probe-proven:
## even 1.1-unit coordinate steps barely decorrelated across one 16px tile;
## M3a's raw gains produced SD ~0.4-7/255), and raising raw gains blindly
## drifts each tile's mean out of the +/-10% "same world" window and into
## the 255 ceiling (clamping then compresses SD again). M3a's stone proves
## the failure mode twice over: its slab posterization quantized the RAW
## values, which had collapsed to a sliver => every pixel landed in ONE
## band => SD literally 0.0.
##
## So instead: the character field is normalized to -1..+1 by its own
## measured per-tile min/max (honest full spread; COHERENT 2x2-cell lumps
## via _cell coordinate quantization — MC blocks of shade, not TV static;
## a small non-quantized fine term breaks the checkerboard), then remapped
## into a per-tile luminance band [center - half, center + half] chosen
## INSIDE the M3a mean +/-10% window (M3a measured means, 0..255 scale:
## grass 206.5, dirt 192.1, stone 210.9, sand 227.2, water 226.0, log 204.3,
## leaf 216.9 — texture_test.gd pins that window AND the SD >= 18 floor).
## Discrete character (pebbles, cracks, bark grooves, canopy gaps, sparkle)
## rides quantile masks of those SAME normalized fields with deltas in final
## luma units, so amplitude is fully parameter-controlled: half widens
## until the SD gate passes, center pins the mean. Never tune by eye — the
## per-tile mean/SD table printed by texture_test.gd is the instrument.
##
## Determinism contract (texture_test.gd pins it): every pixel is a PURE
## function of (tile, tx, ty) + ATLAS_SEED — explicit FastNoiseLite seeds
## and per-tile min/max statistics, no Engine RNG, no time, no frame
## counters. Same engine build => byte-identical atlas Image => hash-stable
## texture across processes and worktrees (proven property of this engine's
## byte-deterministic output, M2 W4).

const ATLAS_SEED := 20261117  # fixed internal; NEVER time-derived (AGENTS.md)

const TILE := 16
const W := Blocks.COUNT * TILE  # one column per block id (8 today => 128 px)
const H := TILE                 # single row of tiles

static var _tex: ImageTexture = null

## Shared render texture: built once per process, all chunk meshes reference
## it through the two shared materials (mesher._materials / world_root mirrors).
static func texture() -> ImageTexture:
	if _tex == null:
		_tex = ImageTexture.create_from_image(build_image())
	return _tex


## Face UV: (ul, vl) in 0..1 corner space -> atlas texel-CENTER coords, inset
## by half a texel so NEAREST sampling can never straddle into a neighbour
## column (rows need no inset: the single-row atlas clamps onto itself).
## The mesher inlines the same math on the hot path; texture_test.gd pins
## that the inlined values equal this reference function exactly.
static func uv_of(tile: int, ul: float, vl: float) -> Vector2:
	return Vector2((float(tile * TILE) + 0.5 + ul * float(TILE - 1)) / float(W),
		(0.5 + vl * float(TILE - 1)) / float(H))


static func build_image() -> Image:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))  # air column + any unwritten pixel
	for id in range(1, Blocks.COUNT):
		_fill_tile(img, id)
	return img


static func png_sha() -> String:
	return _sha(build_image().save_png_to_buffer())


static func raw_sha() -> String:
	return _sha(build_image().get_data())


static func _sha(b: PackedByteArray) -> String:
	var hc := HashingContext.new()
	hc.start(HashingContext.HASH_SHA256)
	hc.update(b)
	return hc.finish().hex_encode()


# ---- per-tile character (pure: id + pixel coords in, RGBA out) -------------

static func _mk_noise(seed_off: int, type: int, octaves: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = ATLAS_SEED + seed_off
	n.noise_type = type
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = octaves
	return n  # frequency stays 1.0: callers scale COORDINATES per look


## Quantize coords to q x q pixel cells (center of the cell containing v)
## BEFORE the noise lookup: the dominant gain then rides q-sized lumps
## (MC-style coherent blocks of shade) instead of per-pixel TV static.
## (4.7: global floor() returns UNTYPED Variant — annotate, := can't infer.)
static func _cell(v: float, q: int) -> float:
	return floor(v / float(q)) * float(q) + float(q) * 0.5


static func _fill_tile(img: Image, id: int) -> void:
	var s: int = id * 7919
	var n1 := _mk_noise(s, FastNoiseLite.TYPE_SIMPLEX, 4)
	var n2 := _mk_noise(s + 104729, FastNoiseLite.TYPE_PERLIN, 2)
	# Per-tile luma band (0..1, pre-accent): center pins the mean inside the
	# M3a +/-10% window (accent/mask mean drift is small but the probe gate
	# measures it), half sets the spread — grow half until SD >= 18.
	var center := 0.85
	var half := 0.12
	var mix2 := 0.25            # fine-term weight (breaks the cell checkerboard)
	var dark_frac := 0.0        # fraction of px darkened by the mask character
	var dark_delta := 0.0       # its depth in FINAL luma (0..1)
	var dark_on_f2 := true      # false => the mask rides the main field f1
	var spark_frac := 0.0       # fraction brightened (water sparkle)
	var spark_delta := 0.0
	# Tiny RGB accents around the shared luminance channel L: hue stays in the
	# palette (COLOR channel), the tile only ever modulates brightness.
	var dr := 0.0
	var dg := 0.0
	var db := 0.0
	match id:
		Blocks.Id.GRASS:
			center = 0.792
			half = 0.160
			dr = -0.03
			dg = 0.04
			db = -0.06
		Blocks.Id.DIRT:
			center = 0.737
			half = 0.150
			dark_frac = 0.14
			dark_delta = 0.12
			dr = 0.05
			dg = 0.01
			db = -0.04
		Blocks.Id.STONE:
			center = 0.804
			half = 0.185
			dark_frac = 0.18
			dark_delta = 0.13
			dr = 0.0
			dg = 0.01
			db = 0.03
		Blocks.Id.SAND:
			center = 0.828
			half = 0.160
			mix2 = 0.45
			dr = 0.04
			dg = 0.02
			db = -0.06
		Blocks.Id.WATER:
			center = 0.835
			half = 0.145
			mix2 = 0.0
			spark_frac = 0.10
			spark_delta = 0.04
			dr = -0.02
			dg = 0.01
			db = 0.05
		Blocks.Id.LOG:
			center = 0.785
			half = 0.130
			mix2 = 0.15
			dark_frac = 0.15
			dark_delta = 0.10
			dark_on_f2 = false
			dr = 0.04
			dg = 0.01
			db = -0.03
		Blocks.Id.LEAF:
			center = 0.800
			half = 0.140
			dark_frac = 0.22
			dark_delta = 0.18
			dark_on_f2 = false
			dr = -0.02
			dg = 0.06
			db = -0.02
	# Pass 1: raw character fields f1 (dominant) / f2 (fine term or mask
	# source). Only their per-tile RELATIVE spread and ORDER matter from here
	# on: pass 3's min/max remap makes FastNoiseLite's opaque output scale
	# irrelevant — that is the whole point of the M3a2 rework.
	var f1 := []
	var f2 := []
	var a1min := 1e20
	var a1max := -1e20
	var a2min := 1e20
	var a2max := -1e20
	for ty in TILE:
		for tx in TILE:
			var x := float(tx)
			var y := float(ty)
			var p1 := 0.0
			var p2 := 0.0
			match id:
				Blocks.Id.GRASS:
					# 2x2 lumped speckle + fine sparkles
					p1 = n1.get_noise_2d(_cell(x, 2) * 0.60, _cell(y, 2) * 0.60)
					p2 = n2.get_noise_2d(x * 1.6 + 5.0, y * 1.6)
				Blocks.Id.DIRT:
					# chunky clods; f2 doubles as the pebble mask field
					p1 = n1.get_noise_2d(_cell(x, 2) * 0.55, _cell(y, 2) * 0.55)
					p2 = n2.get_noise_2d(x * 1.05 + 3.0, y * 1.05)
				Blocks.Id.STONE:
					# mottled patches (M3a's slab posterization quantized the
					# raw field and collapsed => SD 0.0; mottle + crack masks
					# keeps the patched-slab read at guaranteed amplitude)
					p1 = n1.get_noise_2d(_cell(x, 2) * 0.55, _cell(y, 2) * 0.52)
					p2 = n2.get_noise_2d(x * 0.95 + 7.0, y * 0.95)
				Blocks.Id.SAND:
					# palest and calmest tile, but real 2x2 grain now
					p1 = n1.get_noise_2d(_cell(x, 2) * 0.75, _cell(y, 2) * 0.75)
					p2 = n2.get_noise_2d(x * 1.8 + 17.0, y * 1.8)
				Blocks.Id.WATER:
					# crossed ripple bands, noise-warped: the bands ARE the
					# grain here (coherent across the whole tile; the card
					# okays >=18 SD for water — bands carry it honestly)
					var wp := n1.get_noise_2d(x * 0.22, y * 0.22)
					p1 = sin(x * 0.85 + wp * 1.8) + sin(y * 1.05 + wp * 2.4 + 1.3)
					p2 = n2.get_noise_2d(x * 1.4 + 23.0, y * 1.4)
				Blocks.Id.LOG:
					# vertical bark: y moves ~7x slower than x -> upright
					# streaks (M3a's y-scale left the tile ~flat at SD 1.3);
					# f2 adds intra-streak roughness, y-cell-quantized so
					# streaks never wobble mid-row
					p1 = n1.get_noise_2d(x * 0.55, _cell(y, 2) * 0.08)
					p2 = n2.get_noise_2d(x * 1.9 + 5.0, _cell(y, 2) * 0.2)
				Blocks.Id.LEAF:
					# 2x2 blob cells + dark canopy gaps (gaps ride f1 order)
					p1 = n1.get_noise_2d(_cell(x, 2) * 0.95 + 31.0, _cell(y, 2) * 0.95)
					p2 = n2.get_noise_2d(x * 1.2, y * 1.2 + 9.0)
			f1.append(p1)
			f2.append(p2)
			a1min = minf(a1min, p1)
			a1max = maxf(a1max, p1)
			a2min = minf(a2min, p2)
			a2max = maxf(a2max, p2)
	var a1span: float = maxf(a1max - a1min, 1e-9)
	var a2span: float = maxf(a2max - a2min, 1e-9)
	# Pass 2: compose the remap source field v (mix fine term only where it
	# adds roughness, not structure).
	var v := []
	var vmin := 1e20
	var vmax := -1e20
	for i in TILE * TILE:
		var vv: float = f1[i] + mix2 * f2[i]
		v.append(vv)
		vmin = minf(vmin, vv)
		vmax = maxf(vmax, vv)
	var vspan: float = maxf(vmax - vmin, 1e-9)
	# Pass 3: remap v into the per-tile band, apply final-unit character
	# deltas, then the (constant) RGB accents.
	for ty in TILE:
		for tx in TILE:
			var i: int = ty * TILE + tx
			var l: float = center + half * (2.0 * v[i] - vmin - vmax) / vspan
			if dark_frac > 0.0:
				# f2-sourced masks darken the TOP dark_frac% (pebbles and
				# cracks = darker flecks); f1-sourced masks darken the
				# BOTTOM dark_frac% (bark grooves and canopy gaps = darker
				# patches of the main structure).
				if dark_on_f2:
					if f2[i] > a2min + (1.0 - dark_frac) * a2span:
						l -= dark_delta
				elif f1[i] < a1min + dark_frac * a1span:
					l -= dark_delta
			if spark_frac > 0.0 and f2[i] > a2min + (1.0 - spark_frac) * a2span:
				l += spark_delta
			img.set_pixel(id * TILE + tx, ty, Color(
					clampf(l + dr, 0.0, 1.0), clampf(l + dg, 0.0, 1.0),
					clampf(l + db, 0.0, 1.0), 1.0))
