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
	# Deterministic crack pattern: a set of radial-ish polylines from the
	# center, count and length grow with stage. No RNG (fully deterministic
	# from stage alone).
	var c := Vector2(TEX_SIZE * 0.5, TEX_SIZE * 0.5)
	var lines := 3 + stage  # stage1 -> 4 lines, stage9 -> 12
	var reach := float(TEX_SIZE * 0.5) * (0.30 + 0.70 * (float(stage) / 9.0))
	for i in lines:
		# spread angles evenly with a stage-dependent offset so each stage
		# adds visible new cracks rather than re-painting the same ones.
		var ang := (TAU * float(i) / float(lines)) + float(stage) * 0.37  # M9-FIX: TWO_PI isn't a Godot global; TAU is
		var dir := Vector2(cos(ang), sin(ang))
		var p0 := c
		var p1 := c + dir * reach
		_draw_line(p0, p1, 0.55 + 0.05 * float(stage))
		# a short branch off the midpoint for a fractured look
		var mid := c + dir * reach * 0.5
		var bang := Vector2(-sin(ang), cos(ang))
		var branch_len := reach * (0.20 + 0.10 * float(stage))
		_draw_line(mid, mid + bang * branch_len, 0.5)
		_draw_line(mid, mid - bang * branch_len, 0.5)
	_apply()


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
