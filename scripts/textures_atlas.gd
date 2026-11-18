class_name TexturesAtlas
extends RefCounted
## M3a procedural block-texture atlas (task t_3147a1da).
##
## ONE row of 16px tiles; the tile column index == the Blocks.Id value
## (air/id 0 is an unused transparent placeholder column), so per-face tile
## selection in the mesher is just "tile = block id" — no lookup table.
##
## Tile layout table (column = Blocks.Id, pixel x = id*TILE .. id*TILE+15):
##   0 air    unused (RGBA 0,0,0,0) — never meshed
##   1 grass  2-scale speckle, green accent
##   2 dirt   chunky lumps + pebble dark specks, warm accent
##   3 stone  posterized slab bands + crack darkening, cool accent
##   4 sand   fine low-contrast grain (keeps the old pale read)
##   5 water  soft crossed ripple bands, TAMED amplitude (~±10% luma) + sparkle
##   6 log    vertical bark grain (varies along x, smooth along y), dark streaks
##   7 leaf   2x2 chunky blobs + dark gaps, green accent
## ADDING A BLOCK: append the id to Blocks.Id (enum + NAMES/PALETTE/CHARS);
## atlas width W is derived from Blocks.COUNT, so the new column appears
## automatically — add a _fill_tile match branch with its noise character and
## you're done. UVs, the mesher, and the tests all follow the id.
##
## DESIGN (deliberate, matches the card's "keep the old capture reading the
## same world"): tiles carry LUMINANCE DETAIL only (0.55..1.0 band with tiny
## per-tile hue accents <=0.06); the block hue and the top/side directional
## shading stay in the mesh COLOR channel exactly as W2 shipped them. The
## material multiplies albedo_texture x vertex_color (vertex_color_use_as_albedo
## is already on), so final shade == palette x face-tint x tile-luma: the same
## palette math that produced the M2 captures, now with per-pixel detail.
##
## Determinism contract (texture_test.gd pins it): every pixel is a PURE
## function of (tile, tx, ty) + ATLAS_SEED — explicit FastNoiseLite seeds,
## no Engine RNG, no time, no frame counters. Same engine build => byte-
## identical atlas Image => hash-stable texture across processes and worktrees
## (proven property of this engine's byte-deterministic output, M2 W4).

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


static func _fill_tile(img: Image, id: int) -> void:
	var s: int = id * 7919
	var n1 := _mk_noise(s, FastNoiseLite.TYPE_SIMPLEX, 4)
	var n2 := _mk_noise(s + 104729, FastNoiseLite.TYPE_PERLIN, 2)
	# Tiny RGB accents around the shared luminance channel L: hue stays in the
	# palette (COLOR channel), the tile only ever modulates brightness.
	for ty in TILE:
		for tx in TILE:
			var x := float(tx)
			var y := float(ty)
			var l := 0.85
			var dr := 0.0
			var dg := 0.0
			var db := 0.0
			match id:
				Blocks.Id.GRASS:
					var a1 := n1.get_noise_2d(x * 0.45, y * 0.45)
					var a2 := n2.get_noise_2d(x * 1.35 + 5.0, y * 1.35)
					l = 0.84 + 0.10 * a1 + 0.10 * a2
					dr = -0.03
					dg = 0.04
					db = -0.06
				Blocks.Id.DIRT:
					var d1 := n1.get_noise_2d(x * 0.35, y * 0.35)
					var d2 := n2.get_noise_2d(x * 1.0 + 11.0, y * 1.0)
					l = 0.78 + 0.14 * d1 + 0.08 * d2
					if n2.get_noise_2d(x * 2.1 + 3.0, y * 2.1) > 0.62:
						l -= 0.15  # pebble specks
					dr = 0.05
					dg = 0.01
					db = -0.04
				Blocks.Id.STONE:
					# posterize to 3 slab bands, then hairline crack darkening
					var st1: float = n1.get_noise_2d(x * 0.30, y * 0.30)
					var band: float = round(st1 * 3.0) / 3.0
					l = 0.82 + 0.13 * band
					if n2.get_noise_2d(x * 1.15 + 7.0, y * 1.15) > 0.55:
						l -= 0.10
					dr = 0.0
					dg = 0.01
					db = 0.03
				Blocks.Id.SAND:
					var g1 := n1.get_noise_2d(x * 0.8 + 17.0, y * 0.8)
					var g2 := n2.get_noise_2d(x * 1.6, y * 1.6)
					l = 0.90 + 0.05 * g1 + 0.05 * g2  # low contrast: tame
					dr = 0.04
					dg = 0.02
					db = -0.06
				Blocks.Id.WATER:
					# crossed soft ripple bands, noise-warped. Amplitude ~0.055
					# luma = the TAMED version the card asks for (flat-painted
					# look came from ZERO detail; screaming ripple came from
					# high contrast — this sits deliberately in between).
					var wp := n1.get_noise_2d(x * 0.22, y * 0.22)
					var rp := sin(x * 0.85 + wp * 1.8) + sin(y * 1.05 + wp * 2.4 + 1.3)
					l = 0.88 + 0.055 * rp * 0.5
					if n2.get_noise_2d(x * 1.4 + 23.0, y * 1.4) > 0.66:
						l += 0.05  # rare sparkle flecks
					dr = -0.02
					dg = 0.01
					db = 0.05
				Blocks.Id.LOG:
					# vertical bark: noise varies fast along x, near-constant
					# along y -> streaks read upright on every side face
					var lg := n1.get_noise_2d(x * 0.9, y * 0.055)
					l = 0.80 + 0.13 * lg
					if lg < -0.35:
						l -= 0.12  # deep bark groove
					dr = 0.04
					dg = 0.01
					db = -0.03
				Blocks.Id.LEAF:
					# 2x2-pixel blob cells + dark canopy gaps
					# (4.7: floor() returns Variant — annotate explicitly, :=
					# can't infer; lesson already banked for the skill)
					var cx: float = floor(x / 2.0) * 2.0
					var cy: float = floor(y / 2.0) * 2.0
					var lf := n1.get_noise_2d(cx * 1.15 + 31.0, cy * 1.15)
					l = 0.78 + 0.16 * lf + 0.06 * n2.get_noise_2d(x * 1.2, y * 1.2 + 9.0)
					if lf < -0.52:
						l -= 0.22
					dr = -0.02
					dg = 0.06
					db = -0.02
			img.set_pixel(id * TILE + tx, ty, Color(
				clampf(l + dr, 0.0, 1.0), clampf(l + dg, 0.0, 1.0),
				clampf(l + db, 0.0, 1.0), 1.0))
