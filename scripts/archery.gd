extends RefCounted
## Only the release commits ammo. Draw and flight are transient world state.
const Audio = preload("res://scripts/play_audio.gd")
const BOW := 205
const CROSSBOW := 571
const ARROW := 206
const GRAVITY := Vector3.DOWN * 12.0

var prompt := ""
var loaded := false
var drawing := false
var charge := 0.0
var shots: Array[Dictionary] = []
var _weapon := 0
var _slot := -1
var _creative := false
var _impact_stamp := 0.0

func equipped(inv: PlayerInventory) -> bool:
	return inv != null and inv.active_item() in [BOW, CROSSBOW]

func cancel() -> void:
	loaded = false
	drawing = false
	charge = 0.0
	prompt = ""

func _available(world) -> bool:
	return world.player.captured() and not world.player.inventory_open and not world._living.guarding

func _valid(world) -> bool:
	var inv: PlayerInventory = world._inventory
	return loaded and _available(world) and inv.active_item() == _weapon \
		and inv.selected_index() == _slot and inv.is_creative() == _creative \
		and world._living.impact_until == _impact_stamp and (_creative or inv.has(ARROW))

func nock(world) -> void:
	var inv: PlayerInventory = world._inventory
	if not _available(world) or not equipped(inv): return
	if not inv.is_creative() and not inv.has(ARROW):
		world._living.say("Need an arrow")
		cancel()
		return
	if _valid(world): return
	cancel()
	_weapon = inv.active_item()
	_slot = inv.selected_index()
	_creative = inv.is_creative()
	_impact_stamp = world._living.impact_until
	loaded = true

func button(world, event: InputEventMouseButton) -> bool:
	if event.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]: return false
	if not equipped(world._inventory) or not _available(world):
		cancel()
		return false
	if event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed: cancel()
	elif not _valid(world) or event.canceled:
		cancel()
	elif event.pressed:
		drawing = true
	elif drawing:
		if charge >= .12:
			_fire(world)
		cancel()
	return true

func tick(world, dt: float) -> void:
	for i in range(shots.size() - 1, -1, -1):
		if shots[i].creative != world._inventory.is_creative() or _advance(world, shots[i], dt):
			shots[i].node.queue_free()
			shots.remove_at(i)
	var inv: PlayerInventory = world._inventory
	if not equipped(inv) or not _available(world):
		cancel()
		return
	if not _valid(world):
		cancel()
		prompt = "%s  Nock arrow" % OS.get_keycode_string(Bindings.key("eat"))
		if not inv.is_creative() and not inv.has(ARROW): prompt = "Need arrows"
	elif drawing:
		var live = world._living
		var progress: float = float(live.level - 1) + float(live.xp) / live.threshold
		var speed := (1.0 + minf(.65, progress * .08)) * preload('res://scripts/skill_paths.gd').draw_speed(live)
		charge = minf(1.0, charge + dt * speed / (1.35 if _weapon == CROSSBOW else .9))
		prompt = "Draw %d%%  •  Release to fire" % floori(charge * 100)
		if charge < .12: prompt = "Keep drawing"
	else:
		prompt = "Hold RMB to draw"

func _fire(world) -> void:
	var cam: Camera3D = world.player.get_node("Camera3D")
	if not _creative and not world._inventory.remove(ARROW): return
	var live = world._living
	var arrow := Node3D.new()
	live.add_child(arrow)
	arrow.global_transform = cam.global_transform
	arrow.visible = false
	_part(arrow, Vector3(.036,.036,.69), .37, Color("ae773e"))
	_part(arrow, Vector3(.065,.065,.11), .055, Color("818595"))
	_part(arrow, Vector3(.12,.027,.16), .62, Color("f7dfaa"))
	_part(arrow, Vector3(.027,.12,.16), .62, Color("bd4930"))
	var speed := lerpf(9, 43 if _weapon == CROSSBOW else 33, charge)
	var power := maxi(1, roundi(live.attack_power(_weapon) * charge))
	shots.append({"node":arrow, "velocity":-cam.global_basis.z * speed,
		"weapon":_weapon, "power":power, "creative":_creative, "remaining":3.0, "distance":0.0})
	Audio.emit(live.field, "combat.bow")

func _part(arrow: Node3D, size: Vector3, z: float, color: Color) -> void:
	var part := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	box.material = mat
	part.mesh = box
	part.position.z = z
	arrow.add_child(part)

# Sweep the arrowhead, not the shaft. Clip the entire step against terrain and
# scene colliders before choosing the nearest visible body along that segment.
func _advance(world, shot: Dictionary, dt: float) -> bool:
	var start: Vector3 = shot.node.global_position
	var step: Vector3 = (shot.velocity + GRAVITY * dt * .5) * dt
	var length := step.length()
	if length <= 0.0: return false
	var direction := step / length
	var wall: float = world.drop_surface(start, direction, length)
	var best := minf(length, wall)
	var live = world._living
	var picked := {}
	for actor in live.actors.values():
		if actor.group not in ["enemy", "boss", "animal", "town", "citizen"]: continue
		if not actor.node.visible or actor.get("title", "") == "Child": continue
		if start.distance_squared_to(actor.node.global_position) > (best + 6) ** 2: continue
		var bounds: AABB = live.body_bounds(actor)
		var hit = start if bounds.has_point(start) else bounds.intersects_ray(start, direction)
		if hit != null and start.distance_to(hit) < best and live.unobstructed(hit, bounds.get_center()):
			best = start.distance_to(hit)
			picked = actor
	if not picked.is_empty():
		live.player_hit(picked, shot.power, shot.weapon)
		return true
	if wall <= length: return true
	shot.node.global_position = start + step
	shot.velocity += GRAVITY * dt
	shot.node.look_at(start + step + shot.velocity, Vector3.RIGHT if absf(direction.y) > .99 else Vector3.UP)
	# Keep the tail clear of the near plane and bring it in from the weapon
	# side on launch. The tip stays on the swept center ray throughout.
	shot.distance += length
	shot.node.visible = shot.distance > 1.1
	var launch := maxf(0.0, 1.0 - shot.distance / 4.0)
	shot.node.rotate_object_local(Vector3.UP, .31 * launch)
	shot.node.rotate_object_local(Vector3.RIGHT, .14 * launch)
	shot.remaining -= dt
	return shot.remaining <= 0.0
