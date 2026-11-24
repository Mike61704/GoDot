class_name CrackOverlay
extends MeshInstance3D
## M9 (t_b6f138cb): procedural crack overlay for hold-to-mine.
##
## M13k (Mike 11-24): a slightly-oversized BOX textured on all faces, centered
## on the block — Minecraft-style whole-block cracking. (The old single
## aimed-face quad collided with the new reach-highlight face quad and looked
## "gone".) The decal texture is PROCEDURAL — drawn to an ImageTexture in
## code, 10 deterministic stages (0..9), no external crack pack. Each stage
## paints a denser set of black crack lines onto a transparent background;
## stage 0 is empty, stage 9 is near-full. Same (stage) => same pixels,
## always, so the gate can hash a deterministic sample.
##
## Driven by WorldRoot: aim at a breakable block while LMB is held ->
## stage climbs 0..9 with hold time; on completion the block breaks and the
## overlay hides. Re-aim at a new block resets to stage 0.

const STAGE_COUNT := 10
const TEX_SIZE := 64
const QUAD := 0.92          # slightly under 1.0 so edges never bleed to neighbor

var _tex: ImageTexture
var _img: Image


func _ready() -> void:
	_tex = ImageTexture.create_from_image(Image.create_empty(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGBA8))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = _tex
	mat.cull_mode = BaseMaterial3D.CULL_BACK  # box: only camera-facing faces show
	mat.roughness = 1.0
	# M13k: Godot sorts transparent meshes by node ORIGIN, not per-pixel — the crack
	# box's origin (block center) sorts BEHIND the highlight's (on the face), so the
	# highlight drew on top regardless of the 0.51/0.505 offsets. A higher
	# render_priority forces the crack to draw AFTER (on top of) the highlight.
	mat.render_priority = 10
	set_material_override(mat)
	# M13k: whole-block crack box. Oversized (1.02) so the crack floats off the
	# block faces AND sits IN FRONT of the reach highlight (0.505): depth order is
	# block(0.5) < highlight(0.505) < crack(0.51), so the crack draws ON TOP of the
	# highlight and stays crisp while mining. The opaque block depth-hides the far
	# faces, so only the 3 camera-facing faces show the crack.
	var box := BoxMesh.new()
	box.size = Vector3(1.02, 1.02, 1.02)
	set_mesh(box)
	visible = false
	set_crack_stage(0)


## stage 0..9 -> redraw the decal image.
func set_crack_stage(stage: int) -> void:
	stage = clampi(stage, 0, 9)
	if _img == null:
		_img = Image.create_empty(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGBA8)
	_img.fill(Color(0, 0, 0, 0))
	if stage <= 0:
		_apply()
		return
	# M9-POLISH 2 (Mike 11-20): jagged GROWING fissures — per-line direction +
	# per-segment wobble come from a deterministic hash of the line index only
	# (never the stage), so stage k+1 extends stage k's polylines along identical
	# paths: cracks GROW outward like the vanilla break anim, not a new web.
	# M13k (Mike 11-24): "more cracks, over each face, not that dark." Denser
	# lines, grown PAST the face edges, origins jittered off-center so they
	# spread across the whole face, at moderate alpha (1px/0.62 was too faint;
	# 2px/0.9 was too dark + clustered in a central blob).
	var cx := TEX_SIZE * 0.5
	var lines := 6 + stage * 2            # stage1 -> 8, stage9 -> 24 (denser)
	var reach := float(TEX_SIZE) * 0.52   # past half -> cracks cross the edges
	var segs_total := 3 + stage           # longer fissures (stage9 -> 12)
	var step_len := reach / 12.0          # constant step -> smooth growth
	for i in lines:
		var ang := (float(i) * 2.39996) + _hash(i) * 0.0002  # golden angle + jitter
		var dir := Vector2(cos(ang), sin(ang))
		# jitter the origin off-center so cracks spread over the face, not one blob
		var off := (float(_hash(i * 17) % 100) / 100.0) * TEX_SIZE * 0.16
		var oa := ang + float(_hash(i * 53) % 100) / 100.0 * TAU
		var p := Vector2(cx + cos(oa) * off, cx + sin(oa) * off)
		for s in segs_total:
			var w := ((_hash(i * 31 + s) % 201) - 100) / 100.0
			var perp := Vector2(-dir.y, dir.x)
			var np := p + dir * step_len + perp * step_len * 0.65 * w
			_draw_line(p, np, 0.7)
			p = np
			if s > 0 and (i + s) % 3 == 0 and s <= segs_total - 2:
				var bang := Vector2(cos(ang + 1.1 + _hash(i * 7 + s) * 0.0004), sin(ang + 1.1))
				var bl := step_len * 1.4
				_draw_line(p, p + bang * bl, 0.6)
	_apply()


static func _hash(n: int) -> int:
	# cheap deterministic mixer (no RNG state; capture-reproducible by law)
	var x := (n * 1103515245 + 12345) & 0x7fffffff
	return (x >> 8) & 0xffff


func _draw_line(a: Vector2, b: Vector2, alpha: float, width: int = 2) -> void:
	# M13k (Mike 11-24): cracks were "barely visible" — draw a width-pixel-wide
	# line (was 1px) at higher alpha so the break reads clearly on any block.
	var n := int(ceilf(a.distance_to(b)))
	var d := b - a
	var ln := maxf(d.length(), 1e-4)
	var perp := Vector2(-d.y, d.x) / ln
	for i in n:
		var t := float(i) / float(maxi(n, 1))
		var p := a + d * t
		for w in width:
			var off := perp * (float(w) - float(width - 1) * 0.5)
			var pp := p + off
			var xi := int(round(pp.x))
			var yi := int(round(pp.y))
			if xi < 0 or yi < 0 or xi >= TEX_SIZE or yi >= TEX_SIZE:
				continue
			_img.set_pixel(xi, yi, Color(0.0, 0.0, 0.0, alpha))


func _apply() -> void:
	if _tex != null:
		_tex.set_image(_img)


## Orient + place the quad in front of block `cell` (Vector3i, world coords)
## on its `normal` face (Vector3i unit). Called by WorldRoot each tick while
## mining.
func place_at(cell: Vector3i, _normal: Vector3i) -> void:
	# M13k: the crack is now a whole-block box, so it just centers on the block;
	# the face normal no longer affects placement (kept in the signature because
	# world_root still passes _mine_n).
	global_position = Vector3(float(cell.x) + 0.5, float(cell.y) + 0.5, float(cell.z) + 0.5)
