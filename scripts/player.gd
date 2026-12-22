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
## The host supplies a live voxel sampler. Standalone dry scenes need no world.

const LOOK_CLAMP := 1.45  # +-83 deg pitch limit
const LOOK_KEY_RATE := 1.6  # rad/s camera steer for the RDP key cluster (12-18)

@export var walk_speed := 5.0
@export var run_speed := 8.0   # M13i (Mike: "add a run feature when pressing shift"):
                               # horizontal speed while the sprint action (Shift) is held
@export var jump_velocity := 8.0
@export var gravity := 22.0
@export var step_height := 0.55  # auto-step assist, clears 0.5 m risers
const Skills = preload('res://scripts/skill_paths.gd')
var _jump_held := false
var _air_jump_ready := false
var touch_mode := false
var touch_auto_jump := false
var touch_move := Vector2.ZERO

@export var mouse_sensitivity := 0.0025
@export var external_drive := false

var block_at: Callable
var underwater := false
var _dry_environment: Environment
var _wet_environment: Environment
var _climbing_out := false
const FOOT := .85  # half the height of scenes/player.tscn's centered capsule
const FLOAT_DEPTH := 1.28  # leaves the eyes 32 cm above the surface

var view_yaw := 0.0
var view_pitch := 0.0

# M4: explicit capture INTENT, kept in sync with every mode change this
# script makes. Why not just read get_mouse_mode() and flip it: the engine
# auto-releases a CAPTURED mouse on ESC press before scene input is
# dispatched, so "flip whatever mode we're in" would fight that auto-release
# and ESC would look like a no-op when captured. With intent, the ESC branch
# and the auto-release converge on the same answer regardless of ordering.
var inventory_open := false
var _want_captured := true
var _pointer_last := Vector2.INF
var _software_look := false
var _warp_pending := false
var _warp_frames := 0
var _ignore_until_frame := 0

@onready var _camera: Camera3D = $Camera3D

## M9: public accessor for the view-model arm (WorldRoot parents the arm
## to the camera). Returns the Camera3D, or null before _ready.
func camera() -> Camera3D:
	return _camera


static func _remote_session() -> bool:
	if OS.get_name() != "Windows" or DisplayServer.get_name() == "headless":
		return false
	var session := OS.get_environment("SESSIONNAME").to_lower()
	if not session.is_empty():
		return session.begins_with("rdp-")
	# Launchers may lack SESSIONNAME. Only inspect the current session marker.
	var query := OS.get_environment("SystemRoot").path_join("System32/qwinsta.exe")
	var output := []
	if FileAccess.file_exists(query) and OS.execute(query, [], output) == 0:
		for row in String(output[0]).split("\n"):
			if row.begins_with(">"):
				return row.substr(1).strip_edges().to_lower().begins_with("rdp-")
	return false


func _ready() -> void:
	Bindings.apply()
	if not external_drive:
		var window := get_window()
		window.size_changed.connect(_reset_pointer)
		window.focus_exited.connect(_reset_pointer)
		window.focus_entered.connect(_restore_look)
		_capture_pointer(false if touch_mode else _remote_session())
	# M6 (t_ee253a23): user://settings.cfg lookups - NO file => block skipped,
	# @export defaults stay exactly as pinned (0.0025 sensitivity, 75 fov).
	if SettingsStore.file_loaded():
		var s := SettingsStore.current()
		mouse_sensitivity = float(s.get("player/mouse_sensitivity", mouse_sensitivity))
		if _camera != null:
			_camera.fov = float(s.get("player/fov", _camera.fov))


func _restore_look() -> void:
	if captured() and not inventory_open and not external_drive:
		_capture_pointer(_software_look)


func _input(event: InputEvent) -> void:
	# Read captured deltas before a HUD control can consume them.
	if event is InputEventMouseMotion and not external_drive and not _software_look and _look_active():
		_unhandled_input(event)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if external_drive:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		# M6 two-step (t_ee253a23): captured -> RELEASE (pure M4 semantics);
		# released -> SAVE THE WORLD and return to the main menu (host is
		# WorldRoot.return_to_menu, which flushes through the proven M4
		# quit-to-save path first). Left click re-arms capture, unchanged.
		# The M4 intent-flag doc above still holds: ESC auto-release and the
		# intent branch converge regardless of dispatch ordering.
		if _want_captured:
			release_capture()
		else:
			var host: Node = get_parent()
			if host != null and host.has_method("return_to_menu"):
				host.return_to_menu()
			else:
				# player mounted bare (unit harnesses, no WorldRoot host):
				# keep the M4 flip so ESC can still re-arm capture there.
				_capture_pointer(_software_look)
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == Bindings.key("pointer") and captured():
		# Allow switching explicitly on remote clients that mask capture failure.
		_capture_pointer(not _software_look)
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_X:
		_live_dig_probe()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not captured() or not captured_engine():
			_capture_pointer(_software_look)
	elif event is InputEventMouseMotion and not _software_look and _look_active():
		var motion: Vector2 = event.screen_relative
		# Some input drivers only populate viewport-relative movement.
		if motion == Vector2.ZERO: motion = event.relative
		# A fast horizontal flick can exceed a half turn in a single frame.
		if absf(motion.x)*mouse_sensitivity > PI and not motion.is_equal_approx(event.relative): return
		_look_by(motion)


func _reset_pointer() -> void:
	_pointer_last = Vector2.INF
	_warp_pending = false
	# Windows may deliver repositioning events alongside capture/resize.
	_ignore_until_frame = Engine.get_process_frames() + 2


func _look_active() -> bool:
	if touch_mode or not captured() or inventory_open or Engine.get_process_frames() < _ignore_until_frame:
		return false
	if not is_inside_tree() or DisplayServer.get_name() == "headless":
		return true
	var mode := Input.MOUSE_MODE_CONFINED_HIDDEN if _software_look else Input.MOUSE_MODE_CAPTURED
	return get_window().has_focus() and Input.mouse_mode == mode


func touch_look(delta: Vector2) -> void:
	if touch_mode and captured() and not inventory_open and delta.is_finite():
		view_yaw -= delta.x
		view_pitch = clampf(view_pitch - delta.y, -LOOK_CLAMP, LOOK_CLAMP)


func _look_by(motion: Vector2) -> void:
	# Reject discontinuities in a single report without limiting total yaw.
	if not motion.is_finite() or absf(motion.y) * mouse_sensitivity > PI:
		return
	view_yaw -= motion.x * mouse_sensitivity
	view_pitch = clampf(view_pitch - motion.y * mouse_sensitivity, -LOOK_CLAMP, LOOK_CLAMP)


func _capture_pointer(software := false) -> void:
	_reset_pointer()
	_want_captured = true
	if touch_mode:
		return
	_software_look = software
	Input.mouse_mode = Input.MOUSE_MODE_CONFINED_HIDDEN if software else Input.MOUSE_MODE_CAPTURED
	if is_inside_tree():
		print("MOUSE_LOOK mode=", "cursor" if software else "native")


func _pointer_step(point: Vector2, size: Vector2) -> Vector2:
	# Remote mode only. A blocked warp must never generate motion.
	if _warp_pending:
		_warp_frames += 1
		if _warp_frames >= 8 and point == _pointer_last:
			_warp_pending = false # retry a lost warp without inventing rotation
	var last := _pointer_last
	_pointer_last = point
	if last == Vector2.INF or last == point:
		return Vector2.ZERO
	if _warp_pending:
		var center := (size * .5).floor()
		if point.distance_squared_to(center) < point.distance_squared_to(last):
			last = center
			_warp_pending = false
	var step := point - last
	# A remote client can snap back to the pre-warp edge after acknowledging
	# the center. Rebase there instead of turning through the cursor jump.
	if absf(step.x) > size.x*.35 or absf(step.y) > size.y*.35:
		return Vector2.ZERO
	return step


func _poll_pointer() -> void:
	# Never mix OS cursor coordinates into native relative mouse input.
	if not _software_look or not _look_active() or DisplayServer.get_name() == "headless":
		return
	var window := get_window()
	# Read the OS position directly even when the client sends no Godot motion events.
	var size := Vector2(window.size)
	var point := Vector2(DisplayServer.mouse_get_position() - window.position)
	if not Rect2(Vector2.ZERO,size).has_point(point):
		_pointer_last = Vector2.INF
		_warp_pending = false
		return
	_look_by(_pointer_step(point,size))
	if not _warp_pending and not Rect2(size*.13, size*.74).has_point(point):
		_warp_pending = true
		_warp_frames = 0
		DisplayServer.warp_mouse((size*.5).floor())


## TEMP M6e live forensic (11-19, X key): run the PRODUCTION ray+edit path
## from a real window and print before/after data, mesh registration and
## triangle counts sampled over 5 s — the artifact Mike's ghost lives or
## dies by. Remove once the defect is closed.
func _live_dig_probe() -> void:
	var host: Node = get_parent()
	if host == null or not host.has_method("raycast_voxel"):
		print("LIVEPROBE no world host")
		return
	var cam: Camera3D = _camera
	var fwd0: Vector3 = -cam.global_transform.basis.z
	var hit := {}
	var fallback := {}
	for dp in [0.0, -0.17, -0.35, -0.52, -0.7, -1.0]:
		var dir: Vector3 = fwd0.slerp(Vector3(0, -1, 0), -dp).normalized()
		var h: Dictionary = host.call("raycast_voxel", cam.global_position, dir, 7.0)
		if h.is_empty():
			continue
		if fallback.is_empty():
			fallback = h
		if float(h["dist"]) >= 1.5:  # skip the "mine under my own feet" degenerate aim
			hit = h
			break
	if hit.is_empty():
		hit = fallback
	if hit.is_empty():
		print("LIVEPROBE ray empty within 7 (look 10-20 deg down at nearby ground)")
		return
	var cell: Vector3i = hit["block"]
	var id_b := int(host.call("get_block_world", cell.x, cell.y, cell.z))
	host.call("edit_block", cell.x, cell.y, cell.z, 0)  # AIR id 0 = production break
	var wk := Vector2i(cell.x >> 4, cell.z >> 4)
	var reg := "n/a"
	var tris_now := -999
	var cols_dict = host.get("_cols")
	if cols_dict != null and cols_dict is Dictionary:
		reg = str((cols_dict as Dictionary).has(wk))
		if reg == "true":
			var entry: Dictionary = (cols_dict as Dictionary)[wk]
			if entry.has("mi"):
				var m3: ArrayMesh = (entry["mi"] as MeshInstance3D).mesh as ArrayMesh
				tris_now = 0 if m3 == null else -2
				if m3 != null:
					tris_now = 0
					for sf in m3.get_surface_count():
						tris_now += m3.surface_get_array_len(sf)
	print("LIVEPROBE t=0 cell=%s id_b=%d data_a=%d reg=%s tris=%d d=%.2f" % [
		str(cell), id_b, int(host.call("get_block_world", cell.x, cell.y, cell.z)), reg, tris_now, float(hit["dist"])])
	var tr0 := tris_now
	for pair in [[0.5, 1], [1.0, 2], [2.0, 3], [2.0, 5]]:
		await get_tree().create_timer(float(pair[0])).timeout
		var t := -999
		if cols_dict != null and cols_dict is Dictionary and (cols_dict as Dictionary).has(wk):
			var e2: Dictionary = (cols_dict as Dictionary)[wk]
			if e2.has("mi"):
				var mm: ArrayMesh = (e2["mi"] as MeshInstance3D).mesh as ArrayMesh
				t = 0
				if mm != null:
					for sf2 in mm.get_surface_count():
						t += mm.surface_get_array_len(sf2)
		print("LIVEPROBE t=%ds data=%d tris=%d %s" % [int(pair[1]),
			int(host.call("get_block_world", cell.x, cell.y, cell.z)), t,
			"CHANGED!" if (t != int(tr0) and t != -999) else ""])
	print("LIVEPROBE events wk=%s:" % str(wk))
	print(host.call("ev_dump", wk))


## Intent is authoritative even on the headless test server.
func captured() -> bool:
	return _want_captured


## M10: programmatic release for the inventory panel (HUD calls this on
## E-open; identical semantics to ESC step 1 — intent flag drops, cursor
## frees, the next in-world LMB re-arms through the proven M4 branch).
func resume_capture() -> void:
	if not external_drive: _capture_pointer(_software_look)


func release_capture() -> void:
	if external_drive:
		return  # scripted drivers own the flag; never ambush pins
	_reset_pointer()
	_want_captured = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


## True only when the ENGINE also reports captured — real windows; the
## headless gate prints this as informational (dummy server: false).
func captured_engine() -> bool:
	return _want_captured and Input.mouse_mode in [Input.MOUSE_MODE_CAPTURED, Input.MOUSE_MODE_CONFINED_HIDDEN]


func _physics_process(delta: float) -> void:
	if external_drive:
		return
	var scene := get_parent()
	if scene is WorldRoot and is_instance_valid(scene._living):
		var live = scene._living
		if live.rowboat.mounted or live.horse_ride.mounted:
			if inventory_open: return
			var transport = live.rowboat if live.rowboat.mounted else live.horse_ride
			if transport.drive(self,delta): return
	if inventory_open:
		move_and_turn(delta, Vector2.ZERO, view_yaw, view_pitch)
		return
	# M4: named actions (move_forward/back/left/right + jump; WASD, arrows,
	# space — mapped in project.godot [input]) instead of raw keycodes, so
	# tests/play_test.gd can drive the real game loop with Input.action_press.
	var f := -touch_move.y
	if Input.is_action_pressed("move_forward"):
		f += 1.0
	if Input.is_action_pressed("move_back"):
		f -= 1.0
	var s := touch_move.x
	if Input.is_action_pressed("move_right"):
		s += 1.0
	if Input.is_action_pressed("move_left"):
		s -= 1.0
	# RDP camera steer (12-18, Mike): remote-desktop sessions never grant
	# pointer lock, so MOUSE_MODE_CAPTURED silently fails and event.relative
	# look stops arriving. Home/End/PageUp/PageDown steer yaw/pitch directly
	# (arrows are movement; this cluster is unbound everywhere else).
	var lx := 0.0
	if Input.is_key_pressed(KEY_HOME):
		lx -= 1.0
	if Input.is_key_pressed(KEY_END):
		lx += 1.0
	var ly := 0.0
	if Input.is_key_pressed(KEY_PAGEUP):
		ly += 1.0
	if Input.is_key_pressed(KEY_PAGEDOWN):
		ly -= 1.0
	if lx != 0.0 or ly != 0.0:
		view_yaw -= lx * LOOK_KEY_RATE * delta
		view_pitch = clampf(view_pitch + ly * LOOK_KEY_RATE * delta, -LOOK_CLAMP, LOOK_CLAMP)
	_poll_pointer()
	var running := Input.is_action_pressed("sprint") and (s!=0 or f!=0)
	var host := get_parent()
	if host is WorldRoot and is_instance_valid(host._living):
		running = host._living.can_sprint(running,delta)
	move_and_turn(delta, Vector2(s, f), view_yaw, view_pitch, Input.is_action_pressed("jump"), running, Input.is_key_pressed(Bindings.key("dive")))


func move_and_turn(dt: float, move_vec: Vector2, yaw: float, pitch: float, jump: bool = false, sprint: bool = false, dive: bool = false) -> void:
	view_yaw = yaw
	view_pitch = pitch
	rotation.y = yaw
	if _camera:
		_camera.rotation.x = pitch
	var grounded := is_on_floor()
	# Sample the manual action before the obstacle probe can synthesize a jump.
	var fresh := jump and not _jump_held
	_jump_held = jump or (inventory_open and Input.is_action_pressed('jump'))
	var host := get_parent()
	var live = host._living if host is WorldRoot else null
	var dir := Basis(Vector3.UP, yaw) * Vector3(move_vec.x, 0.0, -move_vec.y)
	if dir.length_squared() > 1.0:
		dir = dir.normalized()
	# M13i: Shift (sprint action) doubles into run_speed; default walk otherwise.
	var speed := run_speed if sprint else walk_speed
	var depth := _water_depth()
	if depth <= 0.0 or velocity.y <= 0:
		_climbing_out = false
	var swimming := depth > .65 and not _climbing_out
	if swimming:
		_air_jump_ready = false
		# Only forward input follows the view. Preserve lateral strafing and
		# let explicit ascent/descent override pitch near banks.
		var forward := Basis(Vector3.UP, yaw) * Vector3.FORWARD
		var amount := maxf(0, dir.dot(forward))
		if amount > .001 and not jump and not dive:
			var angle := pitch * smoothstep(.075, .20, absf(pitch))
			dir += amount * (forward * (cos(angle) - 1.0) + Vector3.UP * sin(angle))
		_swim(dt, dir, depth, jump, sprint, dive)
	else:
		# Shin-deep water slows walking without disabling ordinary jumps.
		if not _climbing_out:
			speed *= 1.0 - .38 * clampf(depth / .65, 0, 1)
		if sprint and live and not live.world._inventory.is_creative():
			speed *= 1.0 + .10 * Skills.rank(live,'stride')
		velocity.x = dir.x * speed
		velocity.z = dir.z * speed
		if grounded:
			_air_jump_ready = jump and live != null and not live.world._inventory.is_creative() and Skills.rank(live,'double_jump') > 0
			if not jump and touch_mode and touch_auto_jump and depth == 0.0 and not touch_move.is_zero_approx() and not dir.is_zero_approx():
				jump = _can_touch_jump(dir.normalized())
			velocity.y = jump_velocity if jump else -1.0
		elif fresh and _air_jump_ready and depth == 0.0 and not _climbing_out:
			_air_jump_ready = false
			velocity.y = jump_velocity
		else:
			velocity.y -= gravity * dt
	var start := global_position
	var want := Vector3(velocity.x, 0.0, velocity.z) * dt
	move_and_slide()
	# Auto-step assist: if we wanted to advance on the ground but a blocker
	# ate most of the motion, retry from one step_height up and snap down.
	if grounded and not swimming and not jump and want.length_squared() > 1e-8:
		var got := get_position_delta()
		if got.dot(want) < want.length_squared() * 0.5:
			_autostep(dt, start, want)
	if block_at.is_valid() and _camera:
		_update_water_view(_water_at(_camera.global_position))


func _can_touch_jump(direction: Vector3) -> bool:
	# Probe with the actual capsule. Leave half-block risers to autostep.
	var ahead := direction * .35
	if not test_move(global_transform.translated(Vector3.UP * step_height), ahead):
		return false
	var rise := Vector3.UP * 1.03
	var apex := Vector3.UP * (jump_velocity * jump_velocity / (2.0 * gravity))
	return not test_move(global_transform, apex) \
		and not test_move(global_transform.translated(rise), direction * .8) \
		and not test_move(global_transform.translated(apex), direction * .8)


func _water_at(point: Vector3) -> bool:
	return block_at.call(floori(point.x), floori(point.y), floori(point.z)) == Blocks.Id.WATER


func _water_depth() -> float:
	if not block_at.is_valid():
		return 0.0
	var feet := global_position.y - FOOT
	var probe := global_position
	var bottom := floorf(feet + .025)
	probe.y = bottom
	# Only the first few cells affect buoyancy. Never scan the entire lake.
	for i in 3:
		if not _water_at(probe):
			break
		probe.y += 1
	return maxf(0, probe.y - feet) if probe.y > bottom else 0.0


func _swim(dt: float, dir: Vector3, depth: float, jump: bool, sprint: bool, dive: bool) -> void:
	var rate := 1.0 - exp(-5.4 * dt)
	var target := dir * (4.1 if sprint else 2.8)
	velocity.x = lerpf(velocity.x, target.x, rate)
	velocity.z = lerpf(velocity.z, target.z, rate)
	# Damped surface equilibrium. Limit entry speed so long falls cannot
	# tunnel through a one-block pool before the drag takes effect.
	var rise := clampf((depth - FLOAT_DEPTH) * 4.0, -2.0, 1.35)
	if dive:
		rise = -3.1
	elif jump:
		rise = clampf((depth - .96) * 5.0, -1.5, 4.1)
		# Boost only against a bank, never bounce while treading open water.
		if depth < 1.4 and is_on_wall() and dir.dot(get_wall_normal()) < -.1:
			_climbing_out = true
			velocity.y = sqrt(2.0 * gravity * (depth + 1.16))
			return
	elif target.y < -.001:
		rise = target.y
	elif target.y > .001:
		# Settle at the same waterline as Space instead of launching into air.
		rise = minf(target.y, (depth - .96) * 5.0)
	velocity.y = lerpf(maxf(velocity.y, -4.5), rise, 1.0 - exp(-9.0 * dt))


func _update_water_view(wet: bool) -> void:
	if wet == underwater:
		return
	underwater = wet
	if not wet:
		_camera.environment = _dry_environment
		return
	_dry_environment = _camera.environment
	var base := _dry_environment if _dry_environment else get_world_3d().environment
	_wet_environment = base.duplicate() if base else Environment.new()
	_wet_environment.fog_enabled = true
	_wet_environment.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	_wet_environment.fog_light_color = Color("14647a")
	_wet_environment.fog_density = .18
	_wet_environment.fog_sky_affect = 1.0
	_wet_environment.fog_aerial_perspective = 0.0
	_camera.environment = _wet_environment


func _autostep(dt: float, start: Vector3, want: Vector3) -> void:
	var hvel := want / dt
	global_position = start + Vector3.UP * step_height
	velocity = hvel
	move_and_slide()
	velocity = hvel + Vector3(0.0, -step_height / maxf(dt, 1e-4), 0.0)
	move_and_slide()
	velocity = hvel