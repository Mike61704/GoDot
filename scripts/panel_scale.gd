extends RefCounted
## Uniform design-space scaling keeps hit targets and artwork aligned. Reserve
## ten design pixels per edge, even when a wide card is width-constrained.
static func fit(card: Control, viewport: Vector2, content_size := Vector2.ZERO) -> void:
	var bounds := card.size if content_size == Vector2.ZERO else content_size
	var available := viewport / (bounds + Vector2(20,20))
	card.scale = Vector2.ONE * minf(available.x, available.y)
	card.position = (viewport - card.size * card.scale) * 0.5
