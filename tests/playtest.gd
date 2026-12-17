extends Node3D
## Playtest world (Mike 12-17): walk the NEW 1K PBR blocks in-game before the
## main renderer's W2 surgery lands. Single-array mesh + one atlas material.
## NOT the shipping path: scripts/mesher.gd + world_root.gd untouched.
##
## Controls: WASD move, Space jump, Shift sprint, mouse look (captured),
## Q/E cycle a "held" debug block and R stamps/replaces the targeted voxel,
## ESC releases the mouse. GALLERY_CAPTURE=1 env: auto-shots to
## res://artifacts/playtest/ and quits (session-0 safe QA).
##
## Terrain: own deterministic value-noise (decoupled from the blessed
## worldgen pins on purpose). Stone strata carry ore veins baked from the
## stone matrix -- the inheritance rule made visible.

const SIZE_X := 96
const SIZE_Y := 48
const SIZE_Z := 96
const SEA := 13

const Enum := preload("res://scripts/playtest_tiles.gd")

var _blocks := PackedByteArray()  # x + SIZE_X*(z + SIZE_Z*y)

var _cam: Camera3D
var _body: CharacterBody3D
var _mesh_inst: MeshInstance3D
var _mouse := false
var _held := 3  # block id under the cursor for R-stamp (3 = grass)
var _frame := 0
var _row_y := 0
var _quarry := Vector3(18, 12, 18)
var _tree0 := Vector3i(0, 0, 0)
var _shots := 0
var _yaw := 0.0
var _pitch := -0.12

const SHOTS := [30, 80, 130, 180, 230]  # capture frames when PLAYTEST_CAPTURE=1


func _ready() -> void:
	_blocks.resize(SIZE_X * SIZE_Y * SIZE_Z)
	_gen_world()
	_build_view()
	if OS.has_feature("android"):
		_touch = true
		_build_touch_ui()
	if OS.get_environment("PLAYTEST_CAPTURE") == "1":
		DirAccess.make_dir_recursive_absolute("res://artifacts/playtest")


func idx(x: int, y: int, z: int) -> int:
	return x + SIZE_X * (z + SIZE_Z * y)


func getb(x: int, y: int, z: int) -> int:
	if x < 0 or y < 0 or z < 0 or x >= SIZE_X or y >= SIZE_Y or z >= SIZE_Z:
		return 0
	return _blocks[idx(x, y, z)]


func setb(x: int, y: int, z: int, v: int) -> void:
	if x < 0 or y < 0 or z < 0 or x >= SIZE_X or y >= SIZE_Y or z >= SIZE_Z:
		return
	_blocks[idx(x, y, z)] = v


# ---------------------------------------------------------------- terrain ---
static func _hash2(x: int, z: int, s: int) -> float:
	# GDScript int is 64-bit wrapping; mask keeps it non-negative
	var h: int = x * 374761393 + z * 668265263 + s * 1442695040
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return float(h & 0xFFFFFF) / float(0xFFFFFF)


func _noise(x: float, z: float, s: int) -> float:
	var x0 := int(floor(x))
	var z0 := int(floor(z))
	var fx := x - float(x0)
	var fz := z - float(z0)
	fx = fx * fx * (3.0 - 2.0 * fx)
	fz = fz * fz * (3.0 - 2.0 * fz)
	var a := _hash2(x0, z0, s)
	var b := _hash2(x0 + 1, z0, s)
	var c := _hash2(x0, z0 + 1, s)
	var d := _hash2(x0 + 1, z0 + 1, s)
	return lerp(lerp(a, b, fx), lerp(c, d, fx), fz)


func _height(x: int, z: int) -> int:
	var n := _noise(float(x) * 0.035, float(z) * 0.035, 7) * 10.0 \
		+ _noise(float(x) * 0.11, float(z) * 0.11, 13) * 4.0
	var ridge := absf(_noise(float(x) * 0.02, float(z) * 0.02, 29) - 0.5) * 30.0
	return int(SEA + 2.0 + n + ridge)


func _ore_roll(x: int, y: int, z: int) -> int:
	# deterministic blobby veins: 3-octave threshold lattice
	var o := _noise(float(x) * 0.22, float(z) * 0.22 + float(y) * 0.31, 101)
	if o < 0.62:
		return 0
	var band := _noise(float(x) * 0.05 + 40.0, float(z) * 0.05, 71)
	if band < 0.45:
		return 0  # vein clusters
	if y < 8 and _hash2(x, z + y * 31, 199) < 0.30:
		return 20  # diamond deep
	if y < 14 and _hash2(x + 7, z + y * 13, 197) < 0.35:
		return 19  # gold deep-mid
	if y < 22 and _hash2(x - 3, z + y * 7, 193) < 0.45:
		return 18  # iron
	return 17     # coal shallow


func _gen_world() -> void:
	for x in SIZE_X:
		for z in SIZE_Z:
			var h: int = mini(_height(x, z), SIZE_Y - 6)
			var beach := h <= SEA + 1
			for y in h + 1:
				var v := 1  # stone
				if y == h:
					v = 4 if beach else 3  # sand or grass-top
				elif y >= h - 3:
					v = 2 if not beach else 4  # dirt band / sand
				else:
					v = _ore_roll(x, y, z)
					if v == 0:
						v = 1
				setb(x, y, z, v)
	# trees: clustered, on grass, away from edges
	for t in 26:
		var tx := 6 + int(_hash2(t, 501, 311) * float(SIZE_X - 12))
		var tz := 6 + int(_hash2(t, 502, 313) * float(SIZE_Z - 12))
		var th := _height(tx, tz)
		if th <= SEA + 1 or getb(tx, th, tz) != 3:
			continue
		if _tree0 == Vector3i(0, 0, 0):
			_tree0 = Vector3i(tx, th, tz)
		var trunk := 4 + int(_hash2(tx, tz, 401) * 3.0)
		for ty in range(th + 1, th + 1 + trunk):
			setb(tx, ty, tz, 11)  # log
		for dy in range(-2, 2):
			for dx in range(-3, 4):
				for dz in range(-3, 4):
					var r2 := dx * dx + dz * dz + dy * dy * 2
					if r2 > 11:
						continue
					var lx := tx + dx
					var lz := tz + dz
					var ly := th + trunk + 1 + dy
					if getb(lx, ly, lz) == 0:
						setb(lx, ly, lz, 12)  # leaf
	# a decorative slab row of every block near spawn for eyeballing
	var sy := _height(48, 60) + 2
	_row_y = sy
	for i in range(1, 21):
		setb(38 + i, sy, 60, i)
		setb(38 + i, sy + 1, 60, i)
	# quarry: find high ground, slice a deep box to expose vein-bearing walls
	var qx := 10
	var qz := 10
	for x in range(8, 40):
		var found := false
		for z in range(8, 40):
			if _height(x, z) >= 30:
				qx = x
				qz = z
				found = true
				break
		if found:
			break
	_quarry = Vector3(qx + 8, 0, qz + 8)
	for x in range(qx, qx + 16):
		for z in range(qz, qz + 16):
			var hq: int = _height(x, z)
			for y in range(6, maxi(6, hq - 4)):
				setb(x, y, z, 0)


# ----------------------------------------------------------------- render ---
func _uv_for_tile(t: int) -> Rect2:
	# tile interior in normalized atlas coords (skip gutter)
	var x0 := float(t * Enum.CELL_PX + Enum.GUT_PX) / float(Enum.ATLAS_W)
	var x1 := float(t * Enum.CELL_PX + Enum.GUT_PX + Enum.TILE_PX) / float(Enum.ATLAS_W)
	# Godot quad V=1 renders at the BOTTOM edge (measured 12-17); atlas rows
	# keep PNG order, so v0=top row maps to quad-local V=1:
	return Rect2(x0, 0.0, x1 - x0, 1.0)


func _build_mesh() -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var tg := PackedFloat32Array()  # ARRAY_TANGENT = x,y,z,w quads (Vector3 was silently dropped)
	var u := PackedVector2Array()
	var c := PackedColorArray()
	var i32 := PackedInt32Array()
	# face defs: normal, corners in QUAD-LOCAL order c0..c3 (mesh expects the
	# same winding the gallery used), tangent dir, and which table slot
	# (0=top,1=side,2=bottom; 4 sides share slot 1)
	var F := [
		[Vector3(1, 0, 0), [Vector3(1,0,0),Vector3(1,0,1),Vector3(1,1,1),Vector3(1,1,0)], Vector3(0,0,-1), 1],
		[Vector3(-1, 0, 0), [Vector3(0,0,1),Vector3(0,0,0),Vector3(0,1,0),Vector3(0,1,1)], Vector3(0,0,1), 1],
		[Vector3(0, 1, 0), [Vector3(0,1,1),Vector3(1,1,1),Vector3(1,1,0),Vector3(0,1,0)], Vector3(1,0,0), 0],
		[Vector3(0, -1, 0), [Vector3(0,0,0),Vector3(1,0,0),Vector3(1,0,1),Vector3(0,0,1)], Vector3(1,0,0), 2],
		[Vector3(0, 0, 1), [Vector3(1,0,1),Vector3(0,0,1),Vector3(0,1,1),Vector3(1,1,1)], Vector3(1,0,0), 1],
		[Vector3(0, 0, -1), [Vector3(0,0,0),Vector3(1,0,0),Vector3(1,1,0),Vector3(0,1,0)], Vector3(-1,0,0), 1],
	]
	for y in SIZE_Y:
		for z in SIZE_Z:
			for x in SIZE_X:
				var id := getb(x, y, z)
				if id == 0:
					continue
				var trio: Array = Enum.FACE_TABLE.get(id, [0, 0, 0])
				for f in F:
					var nb: Vector3 = f[0]
					if getb(x + int(nb.x), y + int(nb.y), z + int(nb.z)) != 0:
						continue  # culled
					var uv := _uv_for_tile(int(trio[int(f[3])]))
					# corners c0,c1 = bottom row, c2,c3 = top row (see F defs);
					# Godot quads render V=1 at the BOTTOM edge, so image-top
					# content (fringe) must ride v=1 on the TOP corners.
					var base := v.size()
					var k := 0
					for corner in f[1]:
						v.append(Vector3(x, y, z) + corner)
						n.append(nb)
						tg.append(f[2].x); tg.append(f[2].y); tg.append(f[2].z); tg.append(1.0)
						var uu := uv.position.x + (0.0 if (k == 0 or k == 3) else uv.size.x)
						var vv := 0.0 if k < 2 else 1.0
						u.append(Vector2(uu, vv))
						c.append(Color(1, 1, 1, 1))
						k += 1
					i32.append_array([base, base + 2, base + 1, base, base + 3, base + 2])
	var arr := ArrayMesh.new()
	var a := []
	a.resize(ArrayMesh.ARRAY_MAX)
	a[ArrayMesh.ARRAY_VERTEX] = v
	a[ArrayMesh.ARRAY_NORMAL] = n
	a[ArrayMesh.ARRAY_TANGENT] = tg
	a[ArrayMesh.ARRAY_TEX_UV] = u
	a[ArrayMesh.ARRAY_COLOR] = c
	a[ArrayMesh.ARRAY_INDEX] = i32
	arr.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return arr


func _pbr_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _load_tex("res://assets/textures/atlas_pbr/atlas_albedo.png")
	if OS.get_environment("PLAYTEST_SIMPLE") == "1":
		return m
	if OS.get_environment("PLAYTEST_NO_NORMAL") != "1":
		m.normal_enabled = true
		m.normal_texture = _load_tex("res://assets/textures/atlas_pbr/atlas_normal.png")
	if OS.get_environment("PLAYTEST_NO_ROUGH") != "1":
		m.roughness_enabled = true
		m.roughness_texture = _load_tex("res://assets/textures/atlas_pbr/atlas_orm.png")
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.uv1_triplanar = false
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.cull_mode = BaseMaterial3D.CULL_BACK
	return m


func _load_tex(p: String) -> Texture2D:
	var im := Image.new()
	var err := im.load_png_from_buffer(FileAccess.get_file_as_bytes(p))
	assert(err == OK, "atlas missing: " + p)
	var t := ImageTexture.create_from_image(im)
	return t


func _build_view() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var p := ProceduralSkyMaterial.new()
	p.sky_top_color = Color(0.35, 0.52, 0.78)
	p.sky_horizon_color = Color(0.72, 0.78, 0.85)
	p.ground_bottom_color = Color(0.2, 0.18, 0.16)
	sky.sky_material = p
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.45
	env.environment = e
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 32, 0)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	add_child(sun)

	_mesh_inst = MeshInstance3D.new()
	var mesh := _build_mesh()
	_mesh_inst.mesh = mesh
	_mesh_inst.material_override = _pbr_material()
	add_child(_mesh_inst)

	_body = CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	var col := mesh.create_trimesh_shape()
	shape.shape = col
	_body.add_child(shape)
	_cam = Camera3D.new()
	_cam.current = true
	_body.add_child(_cam)
	add_child(_body)
	# spawn on the slab row overlook
	var sx := 48.5
	var sz := 66.5
	var sy := float(_height(48, 66) + 3)
	_body.position = Vector3(sx, sy, sz)


func _input_free_cam() -> void:
	pass


func _process(_dt: float) -> void:
	_frame += 1
	if OS.get_environment("PLAYTEST_CAPTURE") == "1":
		_orbit_cam()  # set camera for THIS render frame (physics-tick timing was one tick stale)
		if _frame in SHOTS:
			await RenderingServer.frame_post_draw
			_shot(str(SHOTS.find(_frame)))
			if _shots >= SHOTS.size():
				get_tree().quit()


func _shot(k: String) -> void:
	print("PTDBG verts=", _mesh_inst.mesh.surface_get_arrays(0)[ArrayMesh.ARRAY_VERTEX].size() if _mesh_inst and _mesh_inst.mesh and _mesh_inst.mesh.get_surface_count() else -1,
		" surf=", _mesh_inst.mesh.get_surface_count() if _mesh_inst and _mesh_inst.mesh else -1,
		" cam=", _cam.global_position, " body=", _body.position)
	var img := get_viewport().get_texture().get_image()
	var dir := "user://../artifacts/playtest"  # res write below instead
	var path := "res://artifacts/playtest/pt_%s.png" % k
	var err := img.save_png(path)
	_shots += 1
	print("PTSHOT ", k, " err=", error_string(err))


const GRAV := 24.0

# --- touch UI (Android only; desktop keeps mouse+keyboard even on touchscreens) ---
var _touch := false
var _joy_vec := Vector2.ZERO
var _joy_id := -1
var _joy_anchor := Vector2.ZERO
var _look_id := -1
var _look_last := Vector2.ZERO
var _want_jump := false
var _sprint := false
var _finger_btn := {}
var _joy_base: ColorRect
var _joy_knob: ColorRect
var _btn_lbl := {}


func _touch_btn(name: String, pos: Vector2, size: Vector2, col: Color) -> void:
	var r := ColorRect.new()
	r.color = col
	r.position = pos
	r.size = size
	var l := Label.new()
	l.text = name
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	r.add_child(l)
	_ui_root.add_child(r)
	r.set_meta("name", name)
	r.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventScreenTouch and ev.pressed:
			_finger_btn[int(ev.index)] = name
			get_viewport().set_input_as_handled())


func _build_touch_ui() -> void:
	var cl := CanvasLayer.new()
	cl.layer = 10
	add_child(cl)
	_ui_root = Control.new()
	_ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(_ui_root)
	var vs: Vector2 = get_viewport().get_visible_rect().size
	# crosshair
	for bar in [Vector2(3, 21), Vector2(21, 3)]:
		var c := ColorRect.new()
		c.color = Color(1, 1, 1, 0.7)
		c.size = Vector2(bar.x, bar.y)
		c.position = vs / 2.0 - c.size / 2.0
		_ui_root.add_child(c)
	# joystick base (visual only; anchor is dynamic at touch point)
	_joy_base = ColorRect.new()
	_joy_base.color = Color(1, 1, 1, 0.22)
	_joy_base.size = Vector2(120, 120)
	_joy_base.position = Vector2(30, vs.y - 150)
	_ui_root.add_child(_joy_base)
	_joy_knob = ColorRect.new()
	_joy_knob.color = Color(1, 1, 1, 0.55)
	_joy_knob.size = Vector2(44, 44)
	_ui_root.add_child(_joy_knob)
	# buttons
	var bw := 130.0
	var bh := 74.0
	_touch_btn("JUMP", Vector2(vs.x - bw - 20, vs.y - bh - 20), Vector2(bw, bh), Color(0.2, 0.5, 0.9, 0.55))
	_touch_btn("PLACE", Vector2(vs.x - bw - 20, vs.y - bh * 2.0 - 34), Vector2(bw, bh), Color(0.2, 0.7, 0.35, 0.55))
	_touch_btn("NEXT", Vector2(vs.x - bw * 2.0 - 34, vs.y - bh - 20), Vector2(bw, bh), Color(0.7, 0.5, 0.15, 0.55))
	_touch_btn("RUN", Vector2(vs.x - bw * 2.0 - 34, vs.y - bh * 2.0 - 34), Vector2(bw, bh), Color(0.6, 0.2, 0.2, 0.45))
	# held-block readout
	var hl := Label.new()
	hl.name = "HELD"
	hl.position = Vector2(16, 10)
	hl.add_theme_color_override("font_color", Color(1, 1, 1, 0.9))
	_ui_root.add_child(hl)
	_update_held_label()


var _ui_root: Control


func _update_held_label() -> void:
	if _ui_root == null:
		return
	var hl: Label = _ui_root.get_node_or_null("HELD")
	if hl != null:
		var t: Array = PlaytestTiles.FACE_TABLE.get(_held, [])
		var nm: String = "?"
		if t.size() > 1 and t[1] < PlaytestTiles.TILE_NAMES.size():
			nm = PlaytestTiles.TILE_NAMES[t[1]]
		hl.text = "Block: %s" % nm


func _touch_input(ev: InputEvent) -> bool:
	var vs: Vector2 = get_viewport().get_visible_rect().size
	if ev is InputEventScreenTouch:
		var idx := int(ev.index)
		if ev.pressed:
			if _finger_btn.has(idx):
				return true
			# (pressed) finger that lands on a button is claimed by the button's
			# own gui_input first; anything reaching here is a free finger
			if idx != _joy_id and idx != _look_id:
				if ev.position.x < vs.x * 0.42:
					_joy_id = idx
					_joy_anchor = ev.position
					_joy_base.position = _joy_anchor - Vector2(60, 60)
					_joy_knob.position = _joy_anchor - Vector2(22, 22)
				else:
					_look_id = idx
					_look_last = ev.position
			return true
		else:
			if idx == _joy_id:
				_joy_id = -1
				_joy_vec = Vector2.ZERO
				_joy_knob.position = _joy_base.position + Vector2(38, 38)
			elif idx == _look_id:
				_look_id = -1
			elif _finger_btn.has(idx):
				var b: String = _finger_btn[idx]
				_finger_btn.erase(idx)
				match b:
					"JUMP":
						_want_jump = true
					"PLACE":
						_stamp_block()
					"NEXT":
						_held = 3 + (_held - 3 + 1) % 18
						_update_held_label()
					"RUN":
						_sprint = not _sprint
			return true
	elif ev is InputEventScreenDrag:
		var idx2 := int(ev.index)
		if _finger_btn.has(idx2):
			return true
		if idx2 == _joy_id:
			var v: Vector2 = (ev.position - _joy_anchor) / 64.0
			if v.length() > 1.0:
				v = v.normalized()
			_joy_vec = v
			_joy_knob.position = _joy_anchor + v * 64.0 - Vector2(22, 22)
			return true
		elif idx2 == _look_id:
			_yaw -= ev.relative.x * 0.005
			_pitch = clampf(_pitch - ev.relative.y * 0.005, -1.45, 1.45)
			_cam.rotation = Vector3(_pitch, _yaw, 0)
			_look_last = ev.position
			return true
	return false


func _physics_process(dt: float) -> void:
	if OS.get_environment("PLAYTEST_CAPTURE") == "1":
		return
	var f0 := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var mv := Vector2(f0.x, f0.y)
	if mv == Vector2.ZERO:
		mv = Vector2(
			int(Input.is_key_pressed(KEY_D)) - int(Input.is_key_pressed(KEY_A)),
			int(Input.is_key_pressed(KEY_W)) - int(Input.is_key_pressed(KEY_S)))
	if _touch:
		mv = _joy_vec
	var fwd := Vector3(-sin(_yaw), 0, -cos(_yaw))
	var right := Vector3(-fwd.z, 0, fwd.x)
	var dir := (fwd * mv.y + right * mv.x).normalized() if mv != Vector2.ZERO else Vector3.ZERO
	if not _body.is_on_floor():
		_velocity_y -= GRAV * dt
	else:
		_velocity_y = -1.0
		if Input.is_key_pressed(KEY_SPACE) or _want_jump:
			_velocity_y = 8.2
	_want_jump = false
	var speed := 9.0 if (Input.is_key_pressed(KEY_SHIFT) or _sprint) else 4.5
	var vel := Vector3(dir.x * speed, _velocity_y, dir.z * speed)
	_body.velocity = vel
	_body.move_and_slide()


var _velocity_y := 0.0


func _unhandled_input(ev: InputEvent) -> void:
	if _touch and _touch_input(ev):
		return
	if ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_LEFT:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if _mouse else Input.MOUSE_MODE_VISIBLE
			_mouse = not _mouse
		elif ev.button_index == MOUSE_BUTTON_WHEEL_UP:
			_held = 3 + (_held - 3 + 1) % 18
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_held = 3 + (_held - 3 + 17) % 18
	elif ev is InputEventMouseMotion and _mouse:
		_yaw -= ev.relative.x * 0.003
		_pitch = clampf(_pitch - ev.relative.y * 0.003, -1.45, 1.45)
		_cam.rotation = Vector3(_pitch, _yaw, 0)
	elif ev is InputEventKey and ev.pressed and ev.keycode == KEY_R:
		_stamp_block()
	elif ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_mouse = false


func _stamp_block() -> void:
	var q := _cam.project_ray_normal(get_viewport().get_screen_center())
	var res := PhysicsRayQueryParameters3D.create(_cam.global_position, _cam.global_position + q * 7.0)
	var hit := get_world_3d().direct_space_state.intersect_ray(res)
	if hit.is_empty():
		return
	var p: Vector3 = hit.position + q * 0.02
	var bx := int(floor(p.x))
	var by := int(floor(p.y))
	var bz := int(floor(p.z))
	setb(bx, by, bz, _held)
	# rebuild (96^3 in ~0.2s on this cpu; fine for playtest cadence)
	var m := _build_mesh()
	_mesh_inst.mesh = m
	_body.get_child(0).shape = m.create_trimesh_shape()


func _orbit_cam() -> void:
	var k := clampf(float(_frame) / 240.0, 0.0, 1.0)
	var ang := lerpf(0.9, 2.6, k)
	var r := lerpf(20.0, 34.0, k)
	var center := Vector3(48.0, 20.0, 52.0)
	_body.visible = false
	var shot := SHOTS.find(_frame)
	if shot >= 3:
		if shot == 3:
			# sample row, eye-level from the south: front faces readable
			center = Vector3(48.0, float(_row_y) + 1.0, 60.0)
			_cam.global_position = center + Vector3(6.0, 2.5, 14.0)
		else:
			# quarry walls: ore veins in exposed strata
			var qy := maxf(float(_row_y), 14.0)
			center = Vector3(_quarry.x, qy, _quarry.z)
			_cam.global_position = center + Vector3(7.0, 4.0, 9.0)
	else:
		_cam.global_position = center + Vector3(cos(ang) * r, lerpf(30.0, 52.0, k), sin(ang) * r)
	_cam.look_at(center, Vector3.UP)
