class_name ArmView
extends Node3D
## M9 (t_b6f138cb): first-person view-model arm/hand.
##
## A blocky voxel-styled forearm + hand built in code from two BoxMeshes —
## zero external model files (the spec allows "build in GDScript"). Parented
## to the player's Camera3D so it inherits yaw/pitch and sits lower-right
## of the screen (camera space). It is purely visual: it never blocks rays
## or physics (no CollisionShape, no cast_shadow), and it is spawned ONLY on
## the interactive path (WorldRoot._ready, make_player and not scripted_drive)
## so every scripted/capture/movie harness keeps its exact pre-M9 pixels.
##
## Motion:
##   * idle bob  — subtle sinusoid while walking, driven from the player's
##                 horizontal velocity (reused, per spec); amplitude fades to 0
##                 when standing still, so a stationary capture is unperturbed.
##   * swing     — a ~0.35 s transform tween on left-click. The visual punch
##                 is owned here (tween on position/rotation); the STATE
##                 machine (idle->swing->idle + cooldown) lives in ArmSwing
##                 (scripts/arm_swing.gd) so headless gates can assert the
##                 timing without a rendered camera. The host (WorldRoot)
##                 owns the clock and calls tick_swing() each physics step.
##
## Determinism: bob is a function of a host-accumulated clock, not wall time,
## so headless (fixed 60 Hz physics) and windowed runs take identical
## positions for identical call sequences.

const SWING_DURATION := 0.35
const BOB_FREQ := 1.5          # sine cycles per second while walking
const BOB_AMP_Y := 0.012       # meters of vertical bob
const BOB_AMP_X := 0.006       # meters of horizontal (screen-x) bob
const BOB_SPEED := 2.0         # rad/s walk speed at which bob is at full amp

var _bob_t := 0.0              # host-accumulated clock (physics-driven)
var _swing_t := 0.0            # seconds since swing start (0 when idle)
var _swinging := false
var _arm_root: Node3D = null
var _hand: Node3D = null
var _base_pos := Vector3.ZERO  # rest transform (lower-right)
var _base_rot := Vector3.ZERO
var _last_hspeed := 0.0


## Call BEFORE add_child (WorldRoot._ready pattern).
func setup() -> void:
	_build_mesh()


func _build_mesh() -> void:
	# Camera-space lower-right: +x is screen-right, -z is "forward" (camera
	# looks down -Z in its own space), -y is down. Small boxy forearm angled
	# up-and-inward, then a hand cube at its tip. Both unshaded flat colors
	# (skin + glove tint) so they read as world-voxel-styled, not skin.
	_base_pos = Vector3(0.30, -0.24, -0.55)
	_base_rot = Vector3(0.35, -0.15, -0.45)  # pitch down, yaw in, roll
	_arm_root = Node3D.new()
	_arm_root.name = "ArmRoot"
	_arm_root.position = _base_pos
	_arm_root.rotation = _base_rot
	add_child(_arm_root)
	# forearm: a short box reaching from lower-right toward center
	var fore := BoxMesh.new()
	fore.size = Vector3(0.06, 0.14, 0.22)
	var m_fore := StandardMaterial3D.new()
	m_fore.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m_fore.albedo_color = Color(0.85, 0.66, 0.50)  # skin-ish voxel
	m_fore.cull_mode = BaseMaterial3D.CULL_DISABLED
	fore.material = m_fore
	var fore_mi := MeshInstance3D.new()
	fore_mi.name = "Forearm"
	fore_mi.mesh = fore
	fore_mi.position = Vector3(0, 0, 0.11)
	fore_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arm_root.add_child(fore_mi)
	# hand: a cube at the forearm tip, slightly larger (the "fist")
	var hand_box := BoxMesh.new()
	hand_box.size = Vector3(0.09, 0.09, 0.09)
	var m_hand := StandardMaterial3D.new()
	m_hand.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m_hand.albedo_color = Color(0.80, 0.62, 0.47)
	m_hand.cull_mode = BaseMaterial3D.CULL_DISABLED
	hand_box.material = m_hand
	_hand = Node3D.new()
	_hand.name = "Hand"
	_hand.position = Vector3(0, 0, 0.24)
	var hand_mi := MeshInstance3D.new()
	hand_mi.name = "HandMesh"
	hand_mi.mesh = hand_box
	hand_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hand.add_child(hand_mi)
	_arm_root.add_child(_hand)


## Physics-rate driver: advance the bob clock and, if a swing is in flight,
## apply its transform. `hspeed` = player horizontal speed magnitude this
## step (reused per spec — no separate walk input sampled here).
func tick_swing(delta: float, hspeed: float, swinging: bool) -> void:
	_bob_t += delta
	_swing_t = 0.0 if not swinging else _swing_t + delta
	_swinging = swinging
	_last_hspeed = hspeed  # M9-FIX: was in _apply_transform scope (undeclared there)
	_apply_transform()


## Recompute arm_root.position/rotation = rest + bob + swing offset.
func _apply_transform() -> void:
	if _arm_root == null:
		return
	var off := Vector3.ZERO
	# idle bob: sine on the host clock, amplitude gated by current walk speed.
	var amp := clampf(_last_hspeed / BOB_SPEED, 0.0, 1.0)
	off.x = BOB_AMP_X * sin(_bob_t * BOB_FREQ * TAU) * amp
	off.y = BOB_AMP_Y * sin(_bob_t * BOB_FREQ * TAU * 2.0) * amp
	# swing: a damped down-and-across punch, peaking ~40% through the swing.
	var rot_off := Vector3.ZERO
	if _swinging and _swing_t > 0.0:
		var p := clampf(_swing_t / SWING_DURATION, 0.0, 1.0)
		# smooth 0->1->0 bump via sin(pi*p): rises to full at p=0.5.
		var k := sin(p * PI)
		rot_off.x = -0.55 * k   # pitch forward (swing down toward target)
		rot_off.z = 0.25 * k    # roll (across)
		off += Vector3(-0.04 * k, -0.05 * k, -0.10 * k)
	_arm_root.position = _base_pos + off
	_arm_root.rotation = _base_rot + rot_off


## Machine-readable snapshot (headless gate surface).
func state() -> Dictionary:
	return {
		"swinging": _swinging,
		"swing_t": _swing_t,
		"bob_t": _bob_t,
		"arm_pos": _arm_root.position if _arm_root != null else Vector3.ZERO,
		"arm_rot": _arm_root.rotation if _arm_root != null else Vector3.ZERO,
	}


func _ready() -> void:
	# Never cast shadows / never collide: it is a camera child, purely visual.
	for c in get_children():
		if c is GeometryInstance3D:
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
