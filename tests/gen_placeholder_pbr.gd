extends SceneTree
# W0 spike: generate PLACEHOLDER 1K PBR maps for one block (dirt) so the
# PBR/shading/tangent pipeline can be proven BEFORE any real Blender bake.
# Deterministic + seamlessly tiling by construction: the noise is a sum of
# sines at INTEGER 2-D frequencies (period exactly 1 in uv), so the left edge
# meets the right edge and top meets bottom with zero seam. A real height->
# normal map (OpenGL +Y / green-up) is derived from that height field with
# wrapped central differences, so the normals also tile.
#
#   <editor> --headless --path <repo> --script res://tests/gen_placeholder_pbr.gd
#
# Writes assets/textures/pbr/dirt_{albedo,normal,rough}.png at 1024^2.
# Prints PBRGEN_OK <sha per file> (exit 0) or PBRGEN_FAIL (exit 1).

const SZ := 1024
const OUT_DIR := "res://assets/textures/pbr"


# ---- deterministic tileable fBm --------------------------------------------
# Fixed LCG seeds the octave frequency/phase choices -> byte-identical runs.
var _seed := 0


func _lcg() -> float:
	# Numerical Recipes LCG; returns float in [0,1). Deterministic across runs.
	_seed = (_seed * 1664525 + 1013904223) & 0xFFFFFFFF
	return float(_seed) / 4294967295.0


# Precompute octaves: each = [ku, kv, phase_u, phase_v, amp]. ku/kv integers =>
# the resulting sum is exactly periodic over u,v in [0,1).
func _make_octaves(n_oct: int, base_freq: int) -> Array:
	var octs: Array = []
	var f := base_freq
	for _o in n_oct:
		var ku := f
		var kv := f
		octs.append([ku, kv, _lcg() * TAU, _lcg() * TAU, 1.0 / float(f)])
		f *= 2
	return octs


func _field(u: float, v: float, octs: Array) -> float:
	var s := 0.0
	var norm := 0.0
	for o in octs:
		s += o[4] * sin(TAU * o[0] * u + o[2]) * cos(TAU * o[1] * v + o[3])
		norm += o[4]
	return (s / norm) * 0.5 + 0.5  # remap to [0,1]


func _make_image(octs: Array, lo: float, hi: float) -> Image:
	var img := Image.create(SZ, SZ, false, Image.FORMAT_R8)
	for y in SZ:
		var v := float(y) / float(SZ)
		for x in SZ:
			var u := float(x) / float(SZ)
			var h := _field(u, v, octs)
			var g := clampf(lo + (hi - lo) * h, 0.0, 1.0)
			img.set_pixel(x, y, Color(g, g, g, 1.0))
	return img


# Height field (floats) reused for both the albedo bumpiness cue and the normal
# derivation, so the normal actually corresponds to the visible surface.
func _height_grid(octs: Array) -> PackedFloat32Array:
	var g := PackedFloat32Array()
	g.resize(SZ * SZ)
	for y in SZ:
		var v := float(y) / float(SZ)
		for x in SZ:
			var u := float(x) / float(SZ)
			g[y * SZ + x] = _field(u, v, octs)
	return g


func _normal_from_height(h: PackedFloat32Array, strength: float) -> Image:
	var img := Image.create(SZ, SZ, false, Image.FORMAT_RGB8)
	for y in SZ:
		var yp := (y + 1) % SZ
		var ym := (y - 1 + SZ) % SZ
		for x in SZ:
			var xp := (x + 1) % SZ
			var xm := (x - 1 + SZ) % SZ
			var dx := (h[y * SZ + xp] - h[y * SZ + xm]) * strength
			var dy := (h[yp * SZ + x] - h[ym * SZ + x]) * strength
			# tangent-space normal, OpenGL +Y (green-up): n = normalize(-dx, dy, 1)
			var nz := 1.0
			var inv := 1.0 / sqrt(dx * dx + dy * dy + nz * nz)
			var r := (-dx * inv) * 0.5 + 0.5
			var gg := (dy * inv) * 0.5 + 0.5
			var b := (nz * inv) * 0.5 + 0.5
			img.set_pixel(x, y, Color(r, gg, b, 1.0))
	return img


func _albedo(octs: Array) -> Image:
	var img := Image.create(SZ, SZ, false, Image.FORMAT_RGB8)
	# dirt base brown; the tileable field modulates lightness ~ +-14%.
	for y in SZ:
		var v := float(y) / float(SZ)
		for x in SZ:
			var u := float(x) / float(SZ)
			var h := _field(u, v, octs)
			var m := 0.86 + 0.28 * h  # brightness multiplier
			img.set_pixel(x, y, Color(
				clampf(0.36 * m, 0.0, 1.0),
				clampf(0.25 * m, 0.0, 1.0),
				clampf(0.16 * m, 0.0, 1.0), 1.0))
	return img


func _save(img: Image, name: String) -> String:
	var path := OUT_DIR + "/" + name
	if img.save_png(path) != OK:
		return ""
	var bytes := FileAccess.get_file_as_bytes(path)
	var hc := HashingContext.new()
	hc.start(HashingContext.HASH_SHA256)
	hc.update(bytes)
	return hc.finish().hex_encode()


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	_seed = 12345
	var h_oct := _make_octaves(5, 2)   # height/albedo octaves (freq 2,4,8,16,32)
	_seed = 999331
	var r_oct := _make_octaves(4, 3)   # a different field for roughness break-up

	var hg := _height_grid(h_oct)

	var alb := _albedo(h_oct)
	var nrm := _normal_from_height(hg, 6.0)
	var rgh := _make_image(r_oct, 0.62, 0.92)  # soil = fairly rough (0.62..0.92)

	var s1 := _save(alb, "dirt_albedo.png")
	var s2 := _save(nrm, "dirt_normal.png")
	var s3 := _save(rgh, "dirt_rough.png")
	if s1 == "" or s2 == "" or s3 == "":
		print("PBRGEN_FAIL write error")
		quit(1)
		return
	print("PBRGEN_OK albedo=", s1, " normal=", s2, " rough=", s3)
	quit(0)
