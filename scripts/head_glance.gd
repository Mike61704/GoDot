extends RefCounted
## Transient visual state. Update before posing, including when sight is lost.
const RANGE := 4.5
var delay: float
var visible_time := 0.0
var cooldown := 0.0
var weight := 0.0
var yaw := 0.0

static func update(actor: Dictionary, player_pos: Vector3, dt: float, has_los: bool) -> void:
	if actor.group not in ["animal", "town"]:
		return
	var body: Node3D = actor.node
	var offset := player_pos - body.position
	var visible: bool = has_los and not actor.get("sleeping", false) and offset.length_squared() <= RANGE * RANGE
	var angle := 0.0
	if visible:
		var local := body.basis.orthonormalized().inverse() * offset
		angle = atan2(-local.z, local.x) if actor.group == "animal" else atan2(local.x, local.z)
		visible = absf(angle) < 1.65 and Vector2(local.x, local.z).length_squared() > .04
	var state = body.get_meta(&"head_glance", null) if body.has_meta(&"head_glance") else null
	if not state:
		if not visible:
			return
		state = new()
		var rng := RandomNumberGenerator.new()
		rng.seed = str(actor.key).hash()
		state.delay = rng.randf_range(2.0, 3.5)
		body.set_meta(&"head_glance", state)
	state.advance(dt, visible, angle)

func advance(dt: float, visible: bool, angle: float) -> void:
	cooldown = maxf(0, cooldown - dt)
	if not visible or visible_time >= delay + .85:
		if visible_time >= delay:
			cooldown = 3.0 + delay * 2.0
		visible_time = 0.0
	elif cooldown <= 0.0:
		visible_time += dt
	if visible_time >= delay:
		yaw = lerpf(yaw, clampf(angle, -.85, .85), 1.0 - exp(-12.0 * dt))
		weight = move_toward(weight, 1.0, dt * 5.0)
	else:
		weight = move_toward(weight, 0.0, dt * 3.0)
		if weight == 0.0:
			yaw = 0.0
