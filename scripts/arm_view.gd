class_name ArmView
extends Node3D
const Frontier := preload("res://scripts/frontier_assets.gd")
## Camera-local grip. Hand and held tool share the exact same pivot.
const GripMesh := preload("res://scripts/grip_mesh.gd")
const REST := Vector3(.255,-.184,-.53)
const ELBOW := Vector3(.405,-.375,-.12)
var _forearm: MeshInstance3D
var _chop := false
var _recovering := false
var _clock: ArmSwing
var _guarding := false
var _guard := 0.0
# Wind-up offset, contact offset, wind-up and contact wrist angles (degrees).
const ATTACKS := {
	"stab": [Vector3(.02,-.02,.04), Vector3(-.14,.10,-.18), Vector3(-38,0,-8), Vector3(-76,10,2)],
	"thrust": [Vector3(.04,.02,.07), Vector3(-.14,.08,-.22), Vector3(-57,6,0), Vector3(-82,12,1)],
	"slash": [Vector3(.06,.09,.02), Vector3(-.15,.10,-.11), Vector3(0,-24,-49), Vector3(-36,6,54)],
	"halberd": [Vector3(.06,.12,.03), Vector3(-.10,.07,-.16), Vector3(8,-17,-37), Vector3(-45,8,31)],
	"hammer": [Vector3(.02,.16,.03), Vector3(-.13,.04,-.13), Vector3(15,-18,-12), Vector3(-58,4,12)],
	"axe": [Vector3(.05,.13,.02), Vector3(-.13,.06,-.12), Vector3(9,-20,-40), Vector3(-40,5,37)],
	"mace": [Vector3(.04,.11,.02), Vector3(-.12,.07,-.12), Vector3(6,-18,-19), Vector3(-49,5,24)],
	"bow": [Vector3(-.09,.08,-.07), Vector3(-.12,.09,-.12), Vector3(0,0,-5), Vector3(-4,2,-9)],
	"crossbow": [Vector3(-.08,.06,-.03), Vector3(-.13,.08,-.09), Vector3(-12,-9,0), Vector3(-19,-10,0)],
	"staff": [Vector3(.03,.11,.01), Vector3(-.10,.07,-.13), Vector3(3,-8,-26), Vector3(-55,8,10)],
	"wand": [Vector3(.02,.06,.02), Vector3(-.12,.08,-.10), Vector3(5,-8,-35), Vector3(-63,10,7)],
}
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
const TorchModel := preload("res://scripts/torch_model.gd")
var _torch: TorchModel
var _torch_light: OmniLight3D

const HeldFit := preload("res://scripts/held_fit.gd")
const HeldTools := preload("res://scripts/held_tools56.gd")
var _draw := 0.0
var _loaded := false
const Archery := preload("res://scripts/held_archery.gd")
var _archery: Archery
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
	_torch = TorchModel.new(true)
	_torch.name = "Torch"
	_torch.scale = Vector3.ONE * .57
	_torch.position.y = -.067
	_hand.add_child(_torch)
	_torch_light = _torch.light
	_torch.visible = false


func set_guarding(active: bool) -> void:
	_guarding = active


## Sample the combat owner's ammo and normalized draw after selecting the item.
func set_draw(loaded: bool, charge: float) -> void:
	if _held_id not in [205,571]:
		return
	# Static catalog displays retain their shared pickup mesh. A gameplay
	# view opts into the articulated rig on its first sample, even unloaded.
	var amount := clampf(charge,0,1) if loaded else 0.0
	if not _archery:
		_clear_mount()
		_archery = Archery.new()
		_held.add_child(_archery.mount(_held_id == 571))
	elif loaded == _loaded and amount == _draw:
		return
	_loaded = loaded
	_draw = amount
	_archery.set_draw(loaded,amount)
	_apply_transform()


func _clear_mount() -> void:
	_archery = null
	_loaded = false
	_draw = 0.0
	for child in _held.get_children():
		_held.remove_child(child)
		child.queue_free()


func set_held_item(id: int) -> void:
	if id == _held_id:
		return
	_held_id = id
	_clear_mount()
	_torch.visible = Items.place_entity(id) == "torch"
	_held.visible = not _torch.visible and (Items.is_item(id) or id == Blocks.Id.SAPLING)
	_chop = _held.visible and (Items.category(id) in ["tool", "weapon"] or bool(Items.prop(id,"swing_pose",false)))
	if id == 206:
		var arrow := Archery.new().projectile()
		arrow.rotation.x = PI/2
		arrow.position.y = -.125
		_held.add_child(arrow)
	elif id == Blocks.Id.SAPLING:
		var sprout := MeshInstance3D.new()
		sprout.mesh = preload("res://scripts/block_model.gd").cube(id)
		sprout.scale = Vector3.ONE*.56
		sprout.position.y = .16
		sprout.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_held.add_child(sprout)
	elif _held.visible:
		var asset := Frontier.model(id)
		if asset:
			var part := MeshInstance3D.new()
			part.mesh = asset
			part.rotation_degrees = Vector3(9, -16, 0)
			var grip: Array = Items.prop(id,"grip_units",[])
			if grip.size() == 3:
				part.rotation_degrees = Vector3(float(Items.prop(id,"held_pitch",6)),float(Items.prop(id,"held_yaw",-14)),0)
				part.scale = Vector3.ONE * float(Items.prop(id,"held_height",.4)) / asset.get_aabb().size.y
				part.position = -(part.basis * (Vector3(grip[0],grip[1],grip[2])/32.0))
			else:
				Frontier.fit(part, .32)
				HeldFit.support(part,id)
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_held.add_child(part)
		elif not _chop or not _attach_tool(id):
			_attach_icon(id)
	_apply_transform()


func _tool_model(id: int) -> Node:
	if not Items.props(id).has("held_scene"):
		var forged := HeldTools.model(id)
		if forged: return forged
	var path := "res://assets/models/%s.glb" % Items.item_name(id).to_snake_case()
	path = str(Items.prop(id, "held_scene", path))
	if not ResourceLoader.exists(path, "PackedScene"):
		return null
	var scene := load(path) as PackedScene
	return scene.instantiate() if scene else null


## Upright model, handle centered on X/Z, cutting end toward -X.
## Optional Grip marker overrides the default lower-handle socket.
func _attach_tool(id: int) -> bool:
	var model := _tool_model(id)
	if not model:
		return false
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
	HeldFit.sprite(mi,id,tex,HELD_SPRITE_SIZE)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_held.add_child(mi)


func tick_swing(delta: float, hspeed: float, swinging: bool, clock: ArmSwing = null) -> void:
	_clock = clock
	_guard = move_toward(_guard, 1.0 if _guarding else 0.0, delta / .12)
	_bob_t += delta
	if swinging and not _swinging:
		_swing_t = 0.0
		_recovering = true
	_swinging = swinging
	if clock:
		_recovering = false
		_swing_t = clock.elapsed()
	elif _recovering:
		_swing_t += delta
		if _swing_t >= ArmSwing.SWING_DURATION + ArmSwing.COOLDOWN_DURATION:
			_swing_t = 0.0
			_recovering = false
	_last_hspeed = hspeed
	_apply_transform()
	if _torch.visible:
		_torch.animate(_bob_t, _arm_root.basis)


func _apply_transform() -> void:
	var phase := _bob_t * BOB_FREQ * TAU
	var bob := Vector3(BOB_AMP_X * sin(phase), BOB_AMP_Y * sin(2*phase), 0)
	bob *= clampf(_last_hspeed / BOB_SPEED, 0, 1)
	var t := _swing_t
	var pos := REST + bob
	var angles: Vector3
	if _clock and _clock.style:
		var keys: Array = ATTACKS[_clock.style]
		var progress := t / _clock.contact
		var strike := pow(smoothstep(.4, 1, progress), 1.6)
		var wind := smoothstep(0, .48, progress) * (1 - strike)
		var back := smoothstep(_clock.duration, _clock.duration + _clock.cooldown, t)
		var hit := strike * (1 - back)
		var bounce := smoothstep(_clock.contact + .025, _clock.duration, t) * (1 - back)
		pos = REST + bob + keys[0] * wind + keys[1] * hit + Vector3(.01,.018,.04) * bounce
		var rest := Vector3(-18,-19,-24) if _chop else Vector3(-5,-12,-12)
		angles = rest + (keys[2] - rest) * wind + (keys[3] - rest) * hit
		angles.x += 10 * bounce
	else:
		# The arm leads the wrist. Accelerate into contact, hold for two frames,
		# then let the head kick back before the elbow draws home.
		var lift := smoothstep(0,.135,t)
		var drive := smoothstep(.12,ArmSwing.CONTACT_TIME,t)
		var snap := pow(smoothstep(.155,.29,t), 1.65)
		var recoil := smoothstep(.315,.38,t)
		var home := smoothstep(.35,.535,t)
		var load_up := lift * (1-drive)
		var reach := drive * (1-home)
		var kick := recoil * (1-home)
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
		angles = Vector3(pitch,yaw,roll)
	# Ranged input owns the draw, not the melee clock. Keep the shared arm
	# pivot and reveal the rail from above instead of sighting through the butt.
	if _archery and t == 0:
		var aim := smoothstep(0,1,_draw)
		pos += Vector3(-.113,.061,-.105)*aim
		if _held_id == 571:
			pos.y -= .073
			angles = Vector3(14,5,-5).lerp(Vector3(10,6,0),aim)
		else:
			angles = Vector3(-12,21,-12).lerp(Vector3(0,14,-6),aim)
	if _guard > 0 and _held_id in [568,569,570,583]:
		var amount := smoothstep(0, 1, _guard)
		pos = pos.lerp(Vector3(.16,-.08,-.57) + bob * .3, amount)
		angles = angles.lerp(Vector3(-6,18,0), amount)
	_arm_root.position = pos
	_arm_root.rotation_degrees = angles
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