class_name CrackOverlay
extends MeshInstance3D
## M9 (t_b6f138cb): procedural crack overlay for hold-to-mine.
##
## A single quad (PlaneMesh 0.9 x 0.9) placed just in front of the aimed
## block face. The decal texture is PROCEDURAL — drawn to an ImageTexture in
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
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 1.0
	set_material_override(mat)
	var plane := PlaneMesh.new()
	plane.size = Vector2(QUAD, QUAD)
	plane.orientation = PlaneMesh.FACE_Z  # flat in XY, facing +Z (decal plane)
	set_mesh(plane)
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
	# M9-POLISH 2 (Mike 11-20 review): the worker's pattern was evenly-spread
	# RADIAL spokes + perpendicular cross-branches = "spider web growing on
	# the side". Replaced with jagged GROWING fissures: per-line direction +
	# per-segment wobble come from a deterministic hash of the line index
	# only (never the stage), so stage k+1 extends stage k's polylines along
	# identical paths — cracks GROW outward like the vanilla break anim,
	# not a whole new web every stage. Golden-angle spread kills the
	# even-spoke symmetry tell.
	var c := Vector2(TEX_SIZE * 0.5, TEX_SIZE * 0.5)
	var lines := 3 + stage  # stage1 -> 4 lines, stage9 -> 12
	var reach := float(TEX_SIZE * 0.5) * 0.82
	var segs_total := 2 + stage  # segments drawn this stage (grows 3->11)
	for i in lines:
		var ang := (float(i) * 2.39996) + _hash(i) * 0.0002  # golden angle + jitter
		var dir := Vector2(cos(ang), sin(ang))
		var p := c
		for s in segs_total:
			var step_len := reach / 11.0  # constant step -> smooth growth
			# deterministic perpendicular wobble per (line,segment)
			var w := ((_hash(i * 31 + s) % 201) - 100) / 100.0
			var perp := Vector2(-dir.y, dir.x)
			var np := p + dir * step_len + perp * step_len * 0.65 * w
			_draw_line(p, np, 0.62)
			p = np
			# one short offshoot on alternating segments, appears once the
			# wobble has grown deep enough (stage-gated, path-stable)
			if s > 0 and (i + s) % 3 == 0 and s <= segs_total - 2:
				var bang := Vector2(cos(ang + 1.1 + _hash(i * 7 + s) * 0.0004), sin(ang + 1.1))
				var bl := step_len * 1.4
				_draw_line(p, p + bang * bl, 0.55)
	_apply()


static func _hash(n: int) -> int:
	# cheap deterministic mixer (no RNG state; capture-reproducible by law)
	var x := (n * 1103515245 + 12345) & 0x7fffffff
	return (x >> 8) & 0xffff


func _draw_line(a: Vector2, b: Vector2, alpha: float) -> void:
	var n := int(ceilf(a.distance_to(b)))
	for i in n:
		var t := float(i) / float(maxi(n, 1))
		var p := Vector2(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t)
		var xi := int(p.x)
		var yi := int(p.y)
		if xi < 0 or yi < 0 or xi >= TEX_SIZE or yi >= TEX_SIZE:
			continue
		var col := Color(0.02, 0.02, 0.02, alpha)
		_img.set_pixel(xi, yi, col)


func _apply() -> void:
	if _tex != null:
		_tex.set_image(_img)


## Orient + place the quad in front of block `cell` (Vector3i, world coords)
## on its `normal` face (Vector3i unit). Called by WorldRoot each tick while
## mining.
func place_at(cell: Vector3i, normal: Vector3i) -> void:
	var center := Vector3(float(cell.x) + 0.5, float(cell.y) + 0.5, float(cell.z) + 0.5)
	var n := Vector3(float(normal.x), float(normal.y), float(normal.z)).normalized()
	global_position = center + n * 0.505  # just outside the block face
	# Orient the quad's +Z toward -n (into the face) so the decal reads flat
	# against the block from the player's side. looking_at gives a Basis
	# whose Z points from origin toward the target; pass -n so the quad
	# faces the player and sits flush on the face.
	var up := Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT
	set_basis(Basis.looking_at(-n, up))
