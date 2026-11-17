extends CharacterBody3D
## W3 first-person controller (GoDot).
##
## Programmatic physics API (used by tests now, later by the game loop):
##   move_and_turn(dt, move_vec, yaw, pitch, jump=false)
##   * Call EXACTLY ONCE per physics step from _physics_process —
##     move_and_slide() consumes the step delta internally, so calling it
##     outside physics runs at the wrong speed.
##   * move_vec: Vector2(x = strafe +right, y = forward +yaw-facing),
##     magnitude clamped to 1. dt in seconds. yaw/pitch in radians; pitch
##     applies to the Camera3D only. Held jump re-jumps on landing
##     (Minecraft-style, intentional).
##   * Set external_drive = true before add_child() to disable built-in
##     WASD/mouse polling so a script can drive the player directly.
##
## No flying: gravity always applies while airborne; jump only from a floor.

const LOOK_CLAMP := 1.45  # +-83 deg pitch limit

@export var walk_speed := 5.0
@export var jump_velocity := 8.0
@export var gravity := 22.0
@export var step_height := 0.55  # auto-step assist, clears 0.5 m risers
@export var mouse_sensitivity := 0.0025
@export var external_drive := false

var view_yaw := 0.0
var view_pitch := 0.0

@onready var _camera: Camera3D = $Camera3D


func _ready() -> void:
	if not external_drive:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _unhandled_input(event: InputEvent) -> void:
	if external_drive:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	elif event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		view_yaw -= event.relative.x * mouse_sensitivity
		view_pitch = clampf(view_pitch - event.relative.y * mouse_sensitivity, -LOOK_CLAMP, LOOK_CLAMP)


func _physics_process(delta: float) -> void:
	if external_drive:
		return
	var f := 0.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		f += 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		f -= 1.0
	var s := 0.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		s += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		s -= 1.0
	move_and_turn(delta, Vector2(s, f), view_yaw, view_pitch, Input.is_key_pressed(KEY_SPACE))


func move_and_turn(dt: float, move_vec: Vector2, yaw: float, pitch: float, jump: bool = false) -> void:
	view_yaw = yaw
	view_pitch = pitch
	rotation.y = yaw
	if _camera:
		_camera.rotation.x = pitch
	var grounded := is_on_floor()
	var dir := Basis(Vector3.UP, yaw) * Vector3(move_vec.x, 0.0, -move_vec.y)
	if dir.length_squared() > 1.0:
		dir = dir.normalized()
	velocity.x = dir.x * walk_speed
	velocity.z = dir.z * walk_speed
	if grounded:
		velocity.y = jump_velocity if jump else -1.0
	else:
		velocity.y -= gravity * dt
	var start := global_position
	var want := Vector3(velocity.x, 0.0, velocity.z) * dt
	move_and_slide()
	# Auto-step assist: if we wanted to advance on the ground but a blocker
	# ate most of the motion, retry from one step_height up and snap down.
	if grounded and not jump and want.length_squared() > 1e-8:
		var got := get_position_delta()
		if got.dot(want) < want.length_squared() * 0.5:
			_autostep(dt, start, want)


func _autostep(dt: float, start: Vector3, want: Vector3) -> void:
	var hvel := want / dt
	global_position = start + Vector3.UP * step_height
	velocity = hvel
	move_and_slide()
	velocity = hvel + Vector3(0.0, -step_height / maxf(dt, 1e-4), 0.0)
	move_and_slide()
	velocity = hvel
