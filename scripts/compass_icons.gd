extends RefCounted
## Same heraldry as the full map, reduced to fit a single row on the tape.
const Ink = preload("res://scripts/map_ink.gd")
const TRACK := Color("74ffda")

static func draw(canvas: Control, at: Vector2, kind: String, tracked: bool, small := false) -> void:
	canvas.draw_set_transform(at, 0, Vector2.ONE * (.39 if small else .55))
	Ink.medallion(canvas, Vector2.ZERO, kind, false, false)
	if tracked: canvas.draw_circle(Vector2.ZERO, 17, TRACK, false, 3, true)
	canvas.draw_set_transform(Vector2.ZERO)
