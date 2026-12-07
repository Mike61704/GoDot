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
var _torch: Node3D = null              # M13l: held-torch model (stick+flame), child of _hand
var _torch_light: OmniLight3D = null  # M13l: warm held light; lights the shaded world
var _torch_flame: Sprite3D = null     # M13l: billboard flame sprite (flickers)
const TORCH_ENERGY := 4.0              # base light energy (flicker modulates this)
const TORCH_RANGE := 12.0              # omni range in meters (1 block = 1 m)
# M13l: generic held-item rig — any non-block item whose json carries a "model"
# box list is rendered here (same fist-parented, counter-rotated transform as
# the torch). Rebuilt only when the held id changes.
var _held: Node3D = null
var _held_id: int = -1
var _held_sprite: MeshInstance3D = null   # the icon quad; animated for the chop
var _held_is_3d := false                  # true = real 3D mesh (GLB): swing stays in-plane
# M13l-FIX: held items render as a flat icon sprite (Minecraft-style), not 3D
# boxes. Size = quad edge in meters (~a hand-sized tool); Y lifts it out of the
# fist so it reads as gripped rather than floating at the knuckles.
# M13l-FIX (Mike 11-26: "tools take up a big portion of the screen"): shrank the
# held sprite ~10% (0.52 -> 0.47). His "2%" would've been 0.51, invisible; this
# is a visible reduction. One constant to dial up/down from here.
const HELD_SPRITE_SIZE := 0.47
# M13l-FIX (Mike 11-26: "the hand grips middle-to-top of tool; it should grip
# the bottom"): the sprite center sat just above the fist, so the hand landed on
# the tool's middle. Raise it so the fist meets the handle END (bottom of the
# icon). This also puts the chop pivot (at the hand) at the grip, where it belongs.
const HELD_SPRITE_Y := 0.24
# M13l (Mike 11-26: "oriented better and maybe slightly bigger"): the pack
# icons are drawn at a shallow ~30deg diagonal; Minecraft holds tools steeper
# (~45deg, head up-right). A rest tilt steepens the sprite toward that angle.
const HELD_TILT_DEG := 18.0
# texture name -> res path, for the "tex" field in a model box spec
const HELD_TEX := {
	"wood": "res://assets/textures/wood.png",
	"flame": "res://assets/textures/flame.png",
}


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
	_build_torch()
	_build_held()
	_arm_root.add_child(_hand)


## M13l: held torch — stick + self-lit flame + warm point light, parented to the
## fist so it swings/bobs with the arm. Hidden until set_held_item() selects a
## torch. The OmniLight3D lights the SHADED opaque world (dark caves glow near
## the player); the flame box is unshaded+emissive so it reads as self-lit.
func _build_torch() -> void:
	_torch = Node3D.new()
	_torch.name = "Torch"
	# M13l: sit it right AT the fist (the end of the stump). The earlier +X/+Z
	# offsets pushed it toward the camera (giant) and off the right edge (clipped)
	# — Mike 11-24: "placement in the hand is still way off." The counter-rotation
	# in _apply_transform keeps it upright. The fist itself projects BELOW the
	# screen bottom, so pull the torch back along -Z (toward the visible forearm,
	# = up-left on screen) so it hugs the arm end instead of floating off it.
	_torch.position = Vector3(0.0, 0.0, -0.12)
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
	# M13l: billboard flame sprite (flame.png) instead of a box — Mike 11-24:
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


## M13l: generic held-item container. Mirrors the torch's fist-parented,
## counter-rotated transform so any item model sits at the hand end the same way.
func _build_held() -> void:
	_held = Node3D.new()
	_held.name = "HeldItem"
	_held.position = Vector3(0.0, 0.0, -0.12)
	_held.visible = false
	_hand.add_child(_held)


## Rebuild the held item as a flat 2D sprite using the item's own icon.
## M13l-FIX (Mike 11-25: "each tool is awful, they dont look anything like
## tools"): the old path sculpted tools from 3-4 flat-colored BoxMeshes, which
## read as abstract shapes, not tools. Minecraft does NOT hold tools/food/items
## as 3D models — only blocks are 3D; every other item is held as the same 2D
## sprite you see in the inventory, tilted in the hand with a swing arc. So we
## render the icon (which already reads correctly) as a single textured quad.
## The _held node is already counter-rotated to camera space + gets the tool
## swing in _apply_transform, so the quad faces the camera at rest and slashes
## on mine — no extra orientation code needed here.
func _rebuild_held_model(id: int) -> void:
	if _held == null:
		return
	for c in _held.get_children():
		c.queue_free()
	_held_id = id
	_held_is_3d = false
	if id == 103:
		# M13m (Mike 12-05/06): Blender/Qwen4 GLB pickaxe. Mike's live-game
		# review (12-06): "+18 tilt rides too steep vs the icon's 45, the swing
		# pitch tips the arc edge-on (not diagonal), and backface culling shows
		# see-through triangles at the eye." GLB geometry is icon-diagonal in
		# its own verts (wood 45deg / iron 135deg, verified by mesh PCA), so
		# NO extra tilt here, and cull is disabled on every surface.
		var pk := _build_pickaxe_3d()
		# z=+0.03: toward camera. The fist lives at z=0 and is ~0.5 wide; a
		# coplanar shaft gets swallowed by the hand blob (Mike 12-06: handle
		# "inconsistent" = only 334px of shaft visible through the fist).
		pk.position = Vector3(0.02, HELD_SPRITE_Y, 0.03)
		pk.scale = Vector3(0.47, 0.47, 0.47)
		pk.rotation_degrees = Vector3(0.0, 0.0, 0.0)
		_held_sprite = null
		_held_is_3d = true
		_held.add_child(pk)
		return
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
	# Rise it out of the fist so it reads as gripped, not floating at the knuckles.
	mi.position = Vector3(0.0, HELD_SPRITE_Y, 0.0)
	mi.rotation.z = deg_to_rad(HELD_TILT_DEG)   # steepen toward Minecraft's held angle
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_held_sprite = mi
	_held.add_child(mi)


## M13m (Mike 12-05/06; asset swap 12-06): iron pickaxe held model =
## ZaddyFi "Voxel Survival Camp" pickaxe.glb (CC0; vendored under
## assets/vendor/voxel_survival_camp/ with LICENSE.txt — Mike picked it
## over our Qwen4-authored GLB and the Kyrise pack in a 3-way in-hand
## compare). The pack model is upright with pivot at bottom, so auto-fit
## normalizes scale to our local size (~1.15 max dim), centers it, and
## tilts -45 deg so it rides the icon diagonal (Mike 12-06: "not held in
## a diagonal position"). Pack materials are used as-is — they import
## correctly (unlike the old self-authored GLB whose glTF-flattened
## near-white albedos needed overrides; that hack is gone). Verified in
## held_capture: handle -44.8 deg, head perpendicular upper-right.
## Fallback = the Qwen4 BoxMesh assembly (v4) if the glb import is missing.
func _build_pickaxe_3d() -> Node3D:
	if ResourceLoader.exists("res://assets/models/iron_pickaxe.glb"):
		var sc: PackedScene = load("res://assets/models/iron_pickaxe.glb")
		if sc != null:
			var inst: Node = sc.instantiate()
			if inst is Node3D:
				for g in inst.find_children("*", "GeometryInstance3D"):
					(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var acc := AABB()
				var have := false
				for p in inst.find_children("*", "GeometryInstance3D"):
					if p is MeshInstance3D and (p as MeshInstance3D).mesh == null:
						continue
					var t := Transform3D.IDENTITY
					var n: Node = p
					while n != null and n != inst:
						t = (n as Node3D).transform * t
						n = n.get_parent()
					var b: AABB = t * (p as GeometryInstance3D).get_aabb()
					if have:
						acc = acc.merge(b)
					else:
						acc = b
						have = true
				if have and acc.size.length() > 0.001:
					var fit := 1.15 / maxf(acc.size.x, maxf(acc.size.y, acc.size.z))
					var wrap := Node3D.new()
					wrap.name = "PickFit"
					var ctr := Node3D.new()
					var tilt := Basis(Vector3(0, 0, 1), deg_to_rad(-45.0))
					ctr.basis = Basis(tilt * Vector3.RIGHT * fit, tilt * Vector3.UP * fit, tilt * Vector3.FORWARD * fit)
					ctr.position = tilt * (-(acc.position + acc.size * 0.5) * fit)
					ctr.add_child(inst)
					wrap.add_child(ctr)
					return wrap
			return inst as Node3D
	return _build_pickaxe_boxes()


func _build_pickaxe_boxes() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Pickaxe"
	var make_box := func(p_name: String, size: Vector3, rot_z: float, center: Vector3, col: Color) -> MeshInstance3D:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = p_name
		var bm: BoxMesh = BoxMesh.new()
		bm.size = size
		mi.mesh = bm
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = col
		mi.material_override = mat
		mi.position = center
		mi.rotation_degrees = Vector3(0.0, 0.0, rot_z)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		return mi
	var _handle: MeshInstance3D = make_box.call("Handle", Vector3(0.16, 1.02, 0.16), -45.0, Vector3(-0.18, -0.11, 0), Color(0.73, 0.46, 0.42))
	var _head_bar: MeshInstance3D = make_box.call("HeadBar", Vector3(0.72, 0.32, 0.14), -25.0, Vector3(0.0, 0.29, 0), Color(0.86, 0.88, 0.92))
	var _left_prong: MeshInstance3D = make_box.call("LeftProng", Vector3(0.12, 0.78, 0.12), -45.0, Vector3(-0.21, -0.03, 0), Color(0.75, 0.78, 0.84))
	var _right_prong: MeshInstance3D = make_box.call("RightProng", Vector3(0.24, 0.50, 0.14), 34.0, Vector3(0.29, -0.02, 0), Color(0.75, 0.78, 0.84))
	return root


func _make_wood_tex() -> ImageTexture:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y in range(16):
		for x in range(16):
			var h := (x * 73856093) % 7
			var bright := 0.82 + float(h) * 0.055
			var c := Color(0.55 * bright, 0.35 * bright, 0.18 * bright, 1.0)
			if (x == 4 and y == 6) or (x == 11 and y == 12) or (x == 8 and y == 3):
				c = Color(0.32, 0.20, 0.11, 1.0)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


func _make_metal_tex() -> ImageTexture:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y in range(16):
		for x in range(16):
			var h := (x * 73856093 + y * 19349663) % 9
			var c := Color(0.70, 0.70, 0.72, 1.0)
			if y < 3:
				c = Color(0.86, 0.86, 0.88, 1.0)
			elif h % 5 == 0:
				c = Color(0.48, 0.48, 0.52, 1.0)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


## Physics-rate driver: advance the bob clock and, if a swing is in flight,
## apply its transform. `hspeed` = player horizontal speed magnitude this
## step (reused per spec — no separate walk input sampled here).
func tick_swing(delta: float, hspeed: float, swinging: bool) -> void:
	_bob_t += delta
	_swing_t = 0.0 if not swinging else _swing_t + delta
	_swinging = swinging
	_last_hspeed = hspeed  # M9-FIX: was in _apply_transform scope (undeclared there)
	_apply_transform()
	# M13l: warm flame flicker — deterministic function of the bob clock, only while
	# the torch is actually held (leaves no-torch captures untouched).
	if _torch_light != null and _torch != null and _torch.visible:
		var f := 0.86 + 0.11 * sin(_bob_t * 11.0) + 0.05 * sin(_bob_t * 27.3)
		_torch_light.light_energy = TORCH_ENERGY * f
		# M13l: flicker the flame sprite too — height pulse + side-to-side lean,
		# deterministic in _bob_t so headless captures stay stable.
		if _torch_flame != null:
			var sy := 1.0 + 0.15 * sin(_bob_t * 13.0) + 0.08 * sin(_bob_t * 31.7)
			var sx := 1.0 + 0.06 * sin(_bob_t * 9.3 + 1.0)
			_torch_flame.scale = Vector3(sx, sy, 1.0)
			_torch_flame.position.x = 0.007 * sin(_bob_t * 7.1)


## M13l-G: show the held torch + warm light iff the selected item is the
## torch ITEM (items/torch.json, props.place.entity == "torch"). The torch
## left the block grid (Blocks.Id.TORCH is gone) but keeps its SPECIAL rig:
## the generic box rig cannot do the billboard flame + OmniLight + flicker.
func set_held_item(id: int) -> void:
	var is_torch := Items.place_entity(id) == "torch"
	if _torch != null:
		_torch.visible = is_torch
	if _held != null:
		if not is_torch and Items.is_item(id) and Items.icon(id) != null:
			if _held_id != id:
				_rebuild_held_model(id)
			_held.visible = true
		else:
			_held.visible = false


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
		# M13l-FIX (Mike 11-26: "swing away DIAGONALLY from the player — top right
		# toward the middle but going AWAY from the player"): the chop is a
		# diagonal RECEDE. The hand swings up-left toward center (the top-right ->
		# middle line) AND forward into the screen (away from the player) at the
		# same time. The forward (-Z) travel is what makes it recede; the up-left
		# (x,y) travel is the diagonal. The tool's own pitch (below) foreshortens
		# it so the recede reads as depth, not a sideways slide.
		rot_off.x = -0.35 * k   # modest shoulder pitch
		rot_off.z = 0.45 * k    # across-body sweep (top-right toward middle)
		off += Vector3(-0.15 * k, 0.0 * k, -0.16 * k)   # LEFT + forward (away); no up-push
	_arm_root.position = _base_pos + off
	_arm_root.rotation = _base_rot + rot_off
	# M13l: keep the held torch upright in CAMERA space. The arm's base tilt
	# (pitch/roll) otherwise maps a +Y-offset torch toward the camera and off to
	# the right edge (Mike 11-24: "torch should be at the end of his stump so it
	# should be visible"). Counter-rotating by the arm basis makes the torch's
	# +Y = screen-up; it still rides the fist (swings/bobs) but stays vertical.
	if _torch != null:
		_torch.basis = _arm_root.basis.inverse()
	if _held != null:
		# The tool is a child of the fist, so it is gripped by construction and
		# rides the arm's travel for POSITION (no independent slide — that detached
		# it, Mike 11-26). Counter-rotation keeps it facing the camera at rest.
		_held.basis = _arm_root.basis.inverse()
		if _swinging and _swing_t > 0.0 and _held_id >= Items.ITEM_BASE:
			var cat := Items.category(_held_id)
			if cat == "tool" or cat == "weapon":
				var p2 := clampf(_swing_t / SWING_DURATION, 0.0, 1.0)
				var k := sin(p2 * PI)
				# M13l-FIX (Mike 11-26: "swing away DIAGONALLY from the player —
				# top right toward the middle but going AWAY"): the whole tool
				# rotates about the HAND (the grip), so it never detaches — the old
				# sprite-centered spin pivoted 0.24 above the fist and lifted the
				# shaft clean out of the hand at mid-swing. CCW (Z) swings the head
				# down-left toward center; pitch (X) tilts it INTO the screen so it
				# foreshortens = the "away from the player" depth cue. With the
				# arm's left+forward travel the head arcs diagonally away into the
				# middle, then back. Peaks mid-swing, flat at rest.
				# M13m-FIX (Mike 12-06: "the swing is not diagonal"): the -0.7 rad
				# pitch was tuned for the flat billboard sprite (it foreshortened =
				# depth cue). On the real 3D model it tips the arc edge-on and the
				# chop reads as a forward tilt, not a diagonal. For 3D-held tools
				# keep the sweep in the camera plane (Z) with only a whisper of
				# pitch; sprites keep the old recipe.
				if _held_is_3d:
					_held.basis = _held.basis * Basis(Vector3(0.0, 0.0, 1.0), 0.85 * k) * Basis(Vector3(1.0, 0.0, 0.0), -0.1 * k)
				else:
					_held.basis = _held.basis * Basis(Vector3(0.0, 0.0, 1.0), 0.6 * k) * Basis(Vector3(1.0, 0.0, 0.0), -0.7 * k)
		if _held_is_3d:
			# M13m-FIX2 (Mike 12-06: "the pickaxe separates from the hand during
			# the swing"): the camp-pack auto-fit CENTERS the AABB, so the grip
			# sits ~0.25 above the _held origin and the swing arc (0.85 rad about
			# the origin) walked the handle out of the fist — the exact failure
			# the M13l-H law warns about, re-introduced by re-centering. The old
			# self-authored GLB hid it by having its grip land on the pivot.
			# Re-anchor: solve _held.position so the grip point stays at its rest
			# _hand-space spot for ANY basis = rotation pivots AT the grip.
			var grip := Vector3(0.02, HELD_SPRITE_Y, 0.03)
			_held.position = Vector3(0.0, 0.0, -0.12) + _arm_root.basis.inverse() * grip - _held.basis * grip
		else:
			_held.position = Vector3(0.0, 0.0, -0.12)
		if _held_sprite != null:
			_held_sprite.position = Vector3(0.0, HELD_SPRITE_Y, 0.0)
			_held_sprite.rotation = Vector3(0.0, 0.0, deg_to_rad(HELD_TILT_DEG))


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
