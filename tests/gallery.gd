extends Node3D
# W1 photoreal-PBR gallery: all 16 accepted/flagged blocks in a 4x4 grid under
# the directional sun, on a stone PBR ground. Same material recipe proven by
# tests/block_iso.gd (V5) — ImageTexture+mipmaps, world-plane tangents, parallax
# depth on the relief-heavy six ONLY (pixel-parallax is a MOTION cue: the
# interactive camera orbits so it can actually be seen; screenshots won't show it).
#
# Capture mode (session-0 proof):
#   <godot> --path <repo> --position 60,60 --resolution 1280x800 res://tests/gallery.tscn
#   env GALLERY_CAPTURE=1 GALLERY_OUT=res://artifacts/gallery
# Interactive (Mike's build): GALLERY_CAPTURE unset → slow auto-orbit, ESC quits.
#   GALLERY_FPS=1 → first-person fly-walk: WASD+mouse, Space/C up/down, Shift
#   sprint, N/P cycle to face each labeled block, -/= live normal_depth dial
#   (2.5 default), ESC quits. Prints GALLERY_BUILD_V3.
# Prints GALLERY_BUILD_V3, SHOT lines (path + sha256), then GALLERY_OK.

const PBR := "res://assets/textures/pbr"
const BUILD_STAMP := "GALLERY_BUILD_V4"
const BLOCKS := ["dirt", "stone", "cobblestone", "grass", "sand", "sandstone", "gravel", "log",
                 "planks", "brick", "stone_bricks", "obsidian", "glass", "iron_block",
                 "gold_block", "diamond_block",
                 # W1b accepts (12-17): side faces, plants, water, ores
                 "grass_side", "log_top", "leaf", "water", "sapling",
                 "ore_coal", "ore_iron", "ore_gold", "ore_diamond"]
const PARALLAX := {  # relief-heavy only (Mike 12-16: normal-map for flat stuff)
	"cobblestone": true, "gravel": true, "log": true, "planks": true,
	"brick": true, "stone_bricks": true, "sandstone": true,
	"ore_coal": true, "ore_iron": true, "ore_gold": true, "ore_diamond": true }
# Multi-face blocks (Mike 12-17 walk): log rings belong on ±Y, bark on sides;
# grass block = grass top, dirt+fringe sides, dirt bottom. Rendered via six
# explicit quads (_face_cube) -- BoxMesh per-face overrides do NOT render in
# 4.7.2 (pixel-proven). W2 mesher: emit each visible face as its own surface
# with the matching material; a face's texture "up" must stay world-up on
# sides and may rotate freely on ±Y.
const PERFACE := {
	"log": {"side": "log", "top": "log_top", "bottom": "log_top"},
	"grass": {"side": "grass_side", "top": "grass", "bottom": "dirt"},
}
const METAL := { "iron_block": 1.0, "gold_block": 0.35, "diamond_block": 1.0 }

var OUT_DIR := "res://artifacts/gallery"
var _n := 0
var _cam: Camera3D
var _center := Vector3(0, 0.8, 0)
var _orbit := false
var _fps := false
var _mats: Array[StandardMaterial3D] = []
var _blk_pos := {}          # block name -> center Vector3 (for N/P cycling)
var _yaw := 0.0
var _pitch := 0.0
var _blk := -1
var _nd := 2.5              # live normal_depth dial, -/= keys
var _hud: Label
var _angles := [Vector3(-10.5, 6.5, -13.5), Vector3(-5.2, 1.9, -4.4), Vector3(6.8, 2.4, -4.8),
	Vector3(-0.4, 2.3, -3.1), Vector3(8.4, 2.3, -3.1)]
var _look := [Vector3(0, 0.7, 0), Vector3(-5.5, 0.9, 1.3), Vector3(4.4, 0.9, -1.3),
	Vector3(-1.1, 0.7, -1.3), Vector3(7.7, 0.7, -1.3)]

const SHOTS := [40, 95, 150, 205, 260]  # wide, row0-left, row0-right, GRASS close, LOG close
const WATCHDOG := 420


func _tex(name: String) -> ImageTexture:
	var img := Image.new()
	if img.load_png_from_buffer(FileAccess.get_file_as_bytes(PBR + "/" + name)) != OK:
		push_error("missing " + name)
		return null
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _mat(blk: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_texture = _tex(blk + "_albedo.png")
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.roughness = 1.0
	m.metallic = METAL.get(blk, 0.0)
	m.normal_enabled = true
	m.normal_texture = _tex(blk + "_normal.png")
	m.normal_depth = 2.5
	m.roughness_enabled = true
	m.roughness_texture = _tex(blk + "_rough.png")
	if PARALLAX.has(blk):
		var d := _tex(blk + "_depth.png")
		if d != null:
			m.depth_enabled = true
			m.depth_mode = 1          # Parallax (int: enum const not nameable)
			m.depth_texture = d
			m.depth_range = 0.08
			m.depth_border_mode = 1   # Fade
			m.depth_enable_intercept_as_solid = true
			m.depth_min_layers = 2
			m.depth_max_layers = 12
	_mats.append(m)
	return m


func _ground_mesh() -> MeshInstance3D:
	var v := PackedVector3Array(); var n := PackedVector3Array()
	var c := PackedColorArray(); var u := PackedVector2Array()
	var t := PackedFloat32Array(); var idx := PackedInt32Array()
	for iz in 12:
		for ix in 22:
			var b := v.size()
			var corners := [Vector3(ix - 10, 0, iz - 6), Vector3(ix - 9, 0, iz - 6),
				Vector3(ix - 9, 0, iz - 5), Vector3(ix - 10, 0, iz - 5)]
			var uvs := [Vector2(ix - 10, iz - 6), Vector2(ix - 9, iz - 6),
				Vector2(ix - 9, iz - 5), Vector2(ix - 10, iz - 5)]
			for k in 4:
				v.append(corners[k]); n.append(Vector3.UP)
				c.append(Color(1, 1, 1, 1)); u.append(uvs[k])
				t.append_array(PackedFloat32Array([1.0, 0.0, 0.0, 1.0]))
			idx.append_array(PackedInt32Array([b, b + 2, b + 1, b, b + 3, b + 2]))
	var arr: Array = []
	arr.resize(ArrayMesh.ARRAY_MAX)
	arr[ArrayMesh.ARRAY_VERTEX] = v; arr[ArrayMesh.ARRAY_NORMAL] = n
	arr[ArrayMesh.ARRAY_COLOR] = c;  arr[ArrayMesh.ARRAY_TEX_UV] = u
	arr[ArrayMesh.ARRAY_TANGENT] = t; arr[ArrayMesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new(); mi.mesh = am
	mi.material_override = _mat("stone")
	return mi


func _face_cube(bp: Vector3, side: Material, top: Material, bottom: Material) -> Node3D:
	# Six OUTWARD-facing quads (QuadMesh normal = +Z; rotations verified by
	# the 12-shot face oracle + pixel audit). Side quads rotate about Y only,
	# so texture-up stays world-up (grass fringe hangs at the top edge).
	var n := Node3D.new()
	n.position = bp
	var q := QuadMesh.new()
	q.size = Vector2(1.6, 1.6)
	var faces := [
		[Vector3(0.8, 0, 0), Vector3(0, 90, 180), side],
		[Vector3(-0.8, 0, 0), Vector3(0, -90, 180), side],
		[Vector3(0, 0.8, 0), Vector3(-90, 0, 0), top],
		[Vector3(0, -0.8, 0), Vector3(90, 0, 0), bottom],
		[Vector3(0, 0, 0.8), Vector3(0, 0, 180), side],
		[Vector3(0, 0, -0.8), Vector3(0, 180, 180), side],
	]
	for f in faces:
		var m := MeshInstance3D.new()
		m.mesh = q
		m.position = f[0]
		m.rotation_degrees = f[1]
		m.material_override = f[2]
		n.add_child(m)
	return n

func _ready() -> void:
	print(BUILD_STAMP)
	_fps = OS.has_environment("GALLERY_FPS")
	_orbit = not OS.has_environment("GALLERY_CAPTURE") and not _fps
	if OS.has_environment("GALLERY_OUT"):
		OUT_DIR = OS.get_environment("GALLERY_OUT")
	print("GALLERY_MODE=", "fps" if _fps else ("interactive" if _orbit else "capture"))

	var env := Environment.new()
	var sky := Sky.new()
	var psm := ProceduralSkyMaterial.new()
	psm.sky_top_color = Color(0.28, 0.46, 0.78)
	psm.sky_horizon_color = Color(0.66, 0.72, 0.78)
	psm.ground_horizon_color = Color(0.32, 0.26, 0.2)
	sky.sky_material = psm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.9, 0.76)
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.92
	env.ssao_enabled = true
	env.ssao_radius = 0.4
	env.ssil_enabled = true
	var we := WorldEnvironment.new(); we.environment = env
	add_child(we)

	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-34.0, 35.0, 0.0)
	light.light_energy = 2.6
	light.shadow_enabled = true
	add_child(light)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-30.0, -140.0, 0.0)
	fill.light_energy = 0.3
	add_child(fill)

	add_child(_ground_mesh())
	# Two rows of eight, big boxes, wide spacing: no occlusion, mip wash gone
	# at the close shots, Label3D tags make identity QA trivial.
	for i in BLOCKS.size():
		var row := i / 8
		var col := i % 8
		var bp := Vector3(col * 2.2 - 7.7, 0.8, row * 2.6 - 1.3)
		_blk_pos[BLOCKS[i]] = bp
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(1.6, 1.6, 1.6)
		mi.mesh = bm
		mi.position = bp
		if PERFACE.has(BLOCKS[i]):
			# BoxMesh per-face materials are DEAD on 4.7.2: surface_material_override/N
			# stores without error but never renders (pixel-proven 12-17: zero red px
			# across all 12 oracle shots; the built box is one single surface and the
			# engine's material groups are script-invisible). So multi-face blocks are
			# built as SIX outward-facing quads -- explicit orientation, zero magic,
			# and exactly what the W2 ArrayMesh mesher will do with real materials.
			var sp: Dictionary = PERFACE[BLOCKS[i]]
			add_child(_face_cube(bp, _mat(String(sp["side"])),
				_mat(String(sp["top"])), _mat(String(sp["bottom"]))))
		else:
			mi.material_override = _mat(BLOCKS[i])
			add_child(mi)
		var lab := Label3D.new()
		lab.text = BLOCKS[i]
		lab.position = bp + Vector3(0, 1.25, 0)
		lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lab.font_size = 40
		lab.modulate = Color(1, 1, 0.4)
		lab.outline_size = 8
		add_child(lab)

	_cam = Camera3D.new(); _cam.current = true
	add_child(_cam)
	if not _fps:
		_cam.position = _angles[0]
		_cam.look_at(_center, Vector3.UP)
		return
	# --- FPS init: stand 1.55m off-deck, face block 0's corner, HIDDEN cursor
	# (CAPTURED would eat the ESC keypress — HIDDEN passes it through).
	# No rotation_order enum dependency: _process sets Ry(yaw)*Rx(pitch) directly.
	var bc: Vector3 = _blk_pos[BLOCKS[0]]
	_cam.position = bc + Vector3(1.35, 0.75, -1.75)
	var d := bc - _cam.position
	_yaw = atan2(-d.x, -d.z)
	_pitch = atan2(_cam.position.y - bc.y, Vector2(d.x, d.z).length())
	_blk = 0
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
	var cl := CanvasLayer.new(); add_child(cl)
	_hud = Label.new(); _hud.position = Vector2(12, 8)
	_hud.add_theme_color_override("font_color", Color(1, 1, 0.5))
	_hud.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_hud.add_theme_constant_override("outline_size", 6)
	cl.add_child(_hud)
	_hud_upd()


func _hud_upd() -> void:
	if _hud == null:
		return
	var bn: String = BLOCKS[_blk] if _blk >= 0 else "-"
	_hud.text = "GO-DOT PBR GALLERY (V2)\nWASD move  mouse look  Space/C up/down  Shift sprint\nN/P next block  -/+ normal_depth  ESC quit\nBLOCK: %s    normal_depth: %.2f" % [bn, _nd]


func _fps_cycle(step: int) -> void:
	_blk = (_blk + step + BLOCKS.size()) % BLOCKS.size()
	var bc: Vector3 = _blk_pos[BLOCKS[_blk]]
	_cam.position = bc + Vector3(1.35, 0.75, -1.75)
	var d := bc - _cam.position
	_yaw = atan2(-d.x, -d.z)
	_pitch = atan2(_cam.position.y - bc.y, Vector2(d.x, d.z).length())
	_hud_upd()


func _set_nd(delta: float) -> void:
	_nd = clampf(_nd + delta, 0.0, 6.0)
	for m in _mats:
		m.normal_depth = _nd
	_hud_upd()


func _unhandled_input(event: InputEvent) -> void:
	if not _fps:
		return
	if event is InputEventMouseMotion:
		_yaw -= event.relative.x * 0.0028
		_pitch = clampf(_pitch - event.relative.y * 0.0028, -1.45, 1.45)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE: get_tree().quit(0)
			KEY_N: _fps_cycle(1)
			KEY_P: _fps_cycle(-1)
			KEY_MINUS, KEY_KP_SUBTRACT: _set_nd(-0.25)
			KEY_EQUAL, KEY_KP_ADD: _set_nd(0.25)


func _shoot(tag: String) -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var path := OUT_DIR + "/gallery_" + tag + ".png"
	var img := get_viewport().get_texture().get_image()
	if img.save_png(path) != OK:
		print("GALLERY_FAIL save ", path); get_tree().quit(1); return
	var hc := HashingContext.new()
	hc.start(HashingContext.HASH_SHA256)
	hc.update(FileAccess.get_file_as_bytes(path))
	print("SHOT ", tag, " ", path, " sha256=", hc.finish().hex_encode())


func _process(dt: float) -> void:
	_n += 1
	if _fps:
		var B := Basis(Vector3.UP, _yaw) * Basis(Vector3(1, 0, 0), _pitch)
		_cam.transform = Transform3D(B, _cam.position)
		var dir := Vector3.ZERO
		if Input.is_key_pressed(KEY_W): dir -= B.z
		if Input.is_key_pressed(KEY_S): dir += B.z
		if Input.is_key_pressed(KEY_A): dir -= B.x
		if Input.is_key_pressed(KEY_D): dir += B.x
		if Input.is_key_pressed(KEY_SPACE): dir.y += 1.0
		if Input.is_key_pressed(KEY_C): dir.y -= 1.0
		if dir != Vector3.ZERO:
			var sp := 5.5 if Input.is_key_pressed(KEY_SHIFT) else 2.6
			_cam.position += dir.normalized() * sp * dt
		return
	if _orbit:
		var a := float(_n) * 0.004
		_cam.position = _center + Vector3(cos(a), 0.42, sin(a)) * 5.6
		_cam.look_at(_center, Vector3.UP)
		if Input.is_key_pressed(KEY_ESCAPE):
			get_tree().quit(0)
		return
	if _n >= WATCHDOG:
		print("GALLERY_FAIL watchdog"); get_tree().quit(2); return
	if _n in SHOTS:
		var k := SHOTS.find(_n)
		_cam.position = _angles[k]
		_cam.look_at(_look[k], Vector3.UP)
		# MUST await post-draw: get_texture() read synchronously in the same
		# frame returns the PREVIOUS camera's composition (measured 12-17:
		# every close-up shot was one angle behind).
		await RenderingServer.frame_post_draw
		_shoot(str(k))
		if _n == SHOTS[-1]:
			print("GALLERY_OK out=", OUT_DIR)
			get_tree().quit(0)
