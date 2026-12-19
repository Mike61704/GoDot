class_name ArmView
extends Node3D
## Camera-local grip. Hand and held tool share the exact same pivot.
const GripMesh := preload("res://scripts/grip_mesh.gd")
const REST := Vector3(.255,-.184,-.53)
const ELBOW := Vector3(.405,-.375,-.12)
var _forearm: MeshInstance3D
var _chop := false
var _recovering := false
const BOB_FREQ := 1.5          # sine cycles per second while walking
const BOB_AMP_Y := 0.012       # meters of vertical bob
const BOB_AMP_X := 0.006       # meters of horizontal (screen-x) bob
const BOB_SPEED := 2.0         # m/s walk speed at which bob is at full amp

var _bob_t := 0.0              # host-accumulated clock (physics-driven)
var _swing_t := 0.0            # seconds since swing start (0 when idle)
var _swinging := false
var _arm_root: Node3D = null
var _hand: Node3D = null
var _last_hspeed := 0.0
var _torch: Node3D = null              # M13l: held-torch model (stick+flame), child of _hand
var _torch_light: OmniLight3D = null  # M13l: warm held light; lights the shaded world
var _torch_flame: Sprite3D = null     # M13l: billboard flame sprite (flickers)
const TORCH_ENERGY := 4.0              # base light energy (flicker modulates this)
const TORCH_RANGE := 12.0              # omni range in meters (1 block = 1 m)

var _held: Node3D
var _held_id := -1
const HELD_SPRITE_SIZE := .42


func setup() -> void:
	# Keep the viewmodel inside the player collision radius at full extension.
	# Uniform camera-space scaling preserves projection and the grip transform.
	scale = Vector3.ONE * .29
	_arm_root = Node3D.new()
	_arm_root.name = "ArmRoot"
	add_child(_arm_root)
	_hand = Node3D.new()
	_hand.name = "Hand"
	_arm_root.add_child(_hand)
	var maker := GripMesh.new()
	_hand.add_child(maker.glove())
	_forearm = maker.sleeve()
	add_child(_forearm)
	_build_torch()
	_held = Node3D.new()
	_held.name = "HeldItem"
	_held.visible = false
	_hand.add_child(_held)
	_apply_transform()


func _build_torch() -> void:
	_torch = Node3D.new()
	_torch.name = "Torch"
	_torch.position.y = -.03
	_hand.add_child(_torch)
	# M13l: round wood-grained handle (Mike 11-24: "its just a rectangle and
	# kind of ugly"). Low-poly cylinder + bark texture, slight taper to the top.
	# Kept UNSHADED to match the flat viewmodel arm; the grain does the shading.
	var stick := CylinderMesh.new()
	stick.top_radius = 0.028
	stick.bottom_radius = 0.04
	stick.height = 0.30
	stick.radial_segments = 6
	stick.rings = 2
	var m_stick := StandardMaterial3D.new()
	m_stick.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m_stick.albedo_texture = load("res://assets/textures/wood.png")
	m_stick.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m_stick.cull_mode = BaseMaterial3D.CULL_DISABLED
	stick.material = m_stick
	var stick_mi := MeshInstance3D.new()
	stick_mi.name = "TorchStick"
	stick_mi.mesh = stick
	stick_mi.position = Vector3(0.0, 0.13, 0.0)
	stick_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_torch.add_child(stick_mi)
	# M13l: billboard flame sprite (flame.png) instead of a box ? Mike 11-24:
	# "the square block looks pretty awful." Unshaded so it reads self-lit; it
	# always faces the camera and tick_swing() flickers it for life.
	_torch_flame = Sprite3D.new()
	_torch_flame.name = "TorchFlame"
	_torch_flame.texture = load("res://assets/textures/flame.png")
	_torch_flame.centered = true
	_torch_flame.billboard = 1  # BillboardMode int: Disabled=0, Enabled=1, Y-Billboard=2
	_torch_flame.shaded = false
	_torch_flame.pixel_size = 0.012
	_torch_flame.position = Vector3(0.0, 0.33, 0.0)
	_torch.add_child(_torch_flame)
	_torch_light = OmniLight3D.new()
	_torch_light.name = "TorchLight"
	_torch_light.light_color = Color(1.0, 0.62, 0.32)
	_torch_light.light_energy = TORCH_ENERGY
	_torch_light.omni_range = TORCH_RANGE
	_torch_light.shadow_enabled = false
	_torch_light.position = Vector3(0.0, 0.35, 0.0)
	_torch.add_child(_torch_light)
	_torch.visible = false  # shown only when a torch is the held item



func set_held_item(id: int) -> void:
	if id == _held_id:
		return
	_held_id = id
	for child in _held.get_children():
		_held.remove_child(child)
		child.queue_free()
	_torch.visible = Items.place_entity(id) == "torch"
	_held.visible = not _torch.visible and Items.is_item(id)
	_chop = _held.visible and Items.category(id) in ["tool", "weapon"]
	if _held.visible:
		if not _chop or not _attach_tool(id):
			_attach_icon(id)
	_apply_transform()


## Upright GLB, handle centered on X/Z, cutting end toward -X.
## Optional Grip marker overrides the default lower-handle socket.
func _attach_tool(id: int) -> bool:
	var path := "res://assets/models/%s.glb" % Items.item_name(id).to_snake_case()
	path = str(Items.prop(id, "held_scene", path))
	if not ResourceLoader.exists(path, "PackedScene"):
		return false
	var scene := load(path) as PackedScene
	if scene == null:
		return false
	var model := scene.instantiate()
	if not model is Node3D:
		model.free()
		return false
	var mount := Node3D.new()
	mount.name = "ToolMount"
	mount.add_child(model)
	var bounds := AABB()
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D:
		meshes.append(model)
	for part: MeshInstance3D in meshes:
		if not part.mesh:
			continue
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var box := _relative(part, mount) * part.get_aabb()
		bounds = box if bounds.size == Vector3.ZERO else bounds.merge(box)
	if bounds.size.y < .001:
		mount.free()
		return false
	var grip := Vector3(0, bounds.position.y + .18 * bounds.size.y, 0)
	var marker := model.find_child("Grip", true, false) as Node3D
	if marker:
		grip = _relative(marker, mount).origin
	var fit := float(Items.prop(id, "held_height", .42)) / bounds.size.y
	mount.scale = Vector3.ONE * fit
	mount.position = -grip * fit
	_held.add_child(mount)
	return true


func _relative(part: Node3D, root: Node3D) -> Transform3D:
	var result := Transform3D.IDENTITY
	while part != root:
		result = part.transform * result
		part = part.get_parent() as Node3D
	return result


func _attach_icon(id: int) -> void:
	var tex: Texture2D = Items.icon(id)
	if tex == null:
		return
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(HELD_SPRITE_SIZE, HELD_SPRITE_SIZE)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	# Alpha-cutout (scissor) keeps pixel-art edges crisp with no sort artifacts.
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.albedo_texture = tex
	q.material = m
	mi.mesh = q

	if _chop:
		# Tool icons have a diagonal shaft running from lower left to upper right.
		mi.rotation.z = PI/4
		mi.position.y = .19
	else:
		mi.position.y = .22
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_held.add_child(mi)


func tick_swing(delta: float, hspeed: float, swinging: bool) -> void:
	_bob_t += delta
	if swinging and not _swinging:
		_swing_t = 0.0
		_recovering = true
	_swinging = swinging
	if _recovering:
		_swing_t += delta
		if _swing_t >= ArmSwing.SWING_DURATION + ArmSwing.COOLDOWN_DURATION:
			_swing_t = 0.0
			_recovering = false
	_last_hspeed = hspeed
	_apply_transform()
	# M13l: warm flame flicker ? deterministic function of the bob clock, only while
	# the torch is actually held (leaves no-torch captures untouched).
	if _torch_light != null and _torch != null and _torch.visible:
		var f := 0.86 + 0.11 * sin(_bob_t * 11.0) + 0.05 * sin(_bob_t * 27.3)
		_torch_light.light_energy = TORCH_ENERGY * f
		# M13l: flicker the flame sprite too ? height pulse + side-to-side lean,
		# deterministic in _bob_t so headless captures stay stable.
		if _torch_flame != null:
			var sy := 1.0 + 0.15 * sin(_bob_t * 13.0) + 0.08 * sin(_bob_t * 31.7)
			var sx := 1.0 + 0.06 * sin(_bob_t * 9.3 + 1.0)
			_torch_flame.scale = Vector3(sx, sy, 1.0)
			_torch_flame.position.x = 0.007 * sin(_bob_t * 7.1)



func _apply_transform() -> void:
	var phase := _bob_t * BOB_FREQ * TAU
	var bob := Vector3(BOB_AMP_X * sin(phase), BOB_AMP_Y * sin(2*phase), 0)
	bob *= clampf(_last_hspeed / BOB_SPEED, 0, 1)
	# The arm leads the wrist. Accelerate into contact, hold for two frames,
	# then let the head kick back before the elbow draws home.
	var t := _swing_t
	var lift := smoothstep(0,.135,t)
	var drive := smoothstep(.12,.285,t)
	var snap := pow(smoothstep(.155,.29,t), 1.65)
	var recoil := smoothstep(.315,.38,t)
	var home := smoothstep(.35,.535,t)
	var load_up := lift * (1-drive)
	var reach := drive * (1-home)
	var kick := recoil * (1-home)
	var pos := REST + bob
	var roll := -24.0
	var yaw := -19.0
	var pitch := -18.0
	if _chop:
		pos += Vector3(.019,.075,.0)*load_up + Vector3(-.101,.111,-.113)*reach
		pos += Vector3(.012,.022,.027)*kick
		roll += -15*lift*(1-snap) + 56*snap*(1-home) - 12*kick
		yaw -= 37*reach
		pitch += 4*load_up + 16*reach
	else:
		pos += Vector3(.014,-.014,.023)*load_up + Vector3(-.17,.13,-.18)*reach
		roll = -12 + 14*reach
		yaw = -12
		pitch = -5 - 12*reach
	_arm_root.position = pos
	_arm_root.rotation_degrees = Vector3(pitch,yaw,roll)
	# Anchor the sleeve at the heel of the palm. Its far end stays offscreen.
	var wrist := pos + _arm_root.basis * Vector3(.046,-.034,.037) + Vector3(.012,-.015,.006)
	var axis := ELBOW - wrist
	_forearm.transform = Transform3D(Basis.looking_at(-axis, Vector3.UP), wrist)
	_forearm.scale.z = 1.42  # fixed cuff length, elbow remains below the frame


## Machine-readable snapshot (headless gate surface).
func state() -> Dictionary:
	return {
		"swinging": _swinging,
		"swing_t": _swing_t,
		"bob_t": _bob_t,
		"arm_pos": _arm_root.position if _arm_root != null else Vector3.ZERO,
		"arm_rot": _arm_root.rotation if _arm_root != null else Vector3.ZERO,
	}
