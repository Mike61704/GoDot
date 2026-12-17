extends Node3D
# W0/W1 photoreal-PBR render harness. Generalized from the W0 dirt spike to
# render ANY block's 1K PBR set from res://assets/textures/pbr/<block>_{albedo,
# normal,rough}.png (+ <block>_depth.png when parallax is on). Proves the block
# lights believably under a directional sun before it is accepted by the Qwen4
# gate. Every WORKING capture is a .tscn main scene (NOT --script): --script
# root children render only sky. Frame-counted in _process (proven pattern).
#
#   <godot> --path <repo> --position 60,60 --resolution 800x600 res://tests/block_iso.tscn
# Env:
#   BLOCK_ISO_BLOCK=<name>   which block (default "dirt")
#   BLOCK_ISO_OUT=<dir>      output dir (res:// path)
#   BLOCK_ISO_METALLIC=<f>   metallic 0..1 for iron/gold/diamond (default 0)
#   BLOCK_ISO_PARALLAX=1     enable depth-mapped parallax from <block>_depth.png
#                            (relief-heavy blocks only: cobble/log/brick/gravel)
#   BLOCK_ISO_CLOSE=1        grazing sun + low near camera (max visible relief)
#   BLOCK_ISO_FLATONLY=1     albedo-only control material (A/B diff)
#   BLOCK_ISO_NOMIP=1        LINEAR no-mip (isolate plumbing from mip-erase)
#   BLOCK_ISO_NORMALPROBE=1  shove rough map into normal slot (channel sanity)
# Prints BUILD_STAMP, three SHOT lines (path + sha256), then BLOCK_ISO_OK.

const PBR_DIR := "res://assets/textures/pbr"
const BUILD_STAMP := "BLOCK_ISO_BUILD_V5"
var OUT_DIR := "res://artifacts/iso"
var BLK := "dirt"
var METALLIC := 0.0

const SHOT_PBR := 34
const SHOT_FLAT := 70
const SHOT_FAR := 106
const WATCHDOG := 500

var _n := 0
var _cam: Camera3D
var _ground: MeshInstance3D
var _cube: MeshInstance3D
var _mat_pbr: StandardMaterial3D
var _mat_flat: StandardMaterial3D


func _tex(name: String) -> ImageTexture:
	var img := Image.new()
	if img.load_png_from_buffer(FileAccess.get_file_as_bytes(PBR_DIR + "/" + name)) != OK:
		push_error("missing texture " + name)
		return null
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _make_mat(use_normal_rough: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED  # spike plane; winding is a mesh detail
	m.albedo_texture = _tex(BLK + "_albedo.png")
	if OS.has_environment("BLOCK_ISO_NOMIP"):
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	else:
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.roughness = 1.0
	m.metallic = METALLIC
	if use_normal_rough:
		m.normal_enabled = true
		m.normal_texture = _tex(BLK + "_rough.png" if OS.has_environment("BLOCK_ISO_NORMALPROBE") else BLK + "_normal.png")
		m.normal_depth = 2.5
		m.roughness_enabled = true
		m.roughness_texture = _tex(BLK + "_rough.png")
		# Pixel-parallax is OPT-IN per block. It is a viewpoint/motion cue, so it
		# only pays off on relief-heavy surfaces (cobblestone mortar, log bark,
		# brick seams, gravel) where the height field is big enough to read even
		# in a static frame. Flat/smooth blocks (dirt, sand, metals, glass) use
		# normal mapping alone. Mike's W0 ruling: normal-mapping is the ship tier;
		# parallax only "where it makes sense."
		if OS.has_environment("BLOCK_ISO_PARALLAX"):
			var d := _tex(BLK + "_depth.png")
			if d != null:
				m.depth_enabled = true
				m.depth_mode = 1  # 1 = Parallax
				m.depth_texture = d
				m.depth_range = 0.12
				m.depth_border_mode = 1  # Fade edges
				m.depth_enable_intercept_as_solid = true
				m.depth_min_layers = 2
				m.depth_max_layers = 12
	return m


func _ground_mesh() -> MeshInstance3D:
	var v := PackedVector3Array(); var n := PackedVector3Array()
	var c := PackedColorArray(); var u := PackedVector2Array()
	var t := PackedFloat32Array(); var idx := PackedInt32Array()
	for iz in 4:
		for ix in 4:
			var b := v.size()
			var corners := [Vector3(ix, 0, iz), Vector3(ix + 1, 0, iz),
				Vector3(ix + 1, 0, iz + 1), Vector3(ix, 0, iz + 1)]
			var uvs := [Vector2(ix, iz), Vector2(ix + 1, iz),
				Vector2(ix + 1, iz + 1), Vector2(ix, iz + 1)]
			for k in 4:
				v.append(corners[k]); n.append(Vector3.UP)
				c.append(Color(1, 1, 1, 1)); u.append(uvs[k])
				t.append_array(PackedFloat32Array([1.0, 0.0, 0.0, 1.0]))  # +X tan, w=+1 green-up
			idx.append_array(PackedInt32Array([b, b + 2, b + 1, b, b + 3, b + 2]))
	var arr: Array = []
	arr.resize(ArrayMesh.ARRAY_MAX)
	arr[ArrayMesh.ARRAY_VERTEX] = v; arr[ArrayMesh.ARRAY_NORMAL] = n
	arr[ArrayMesh.ARRAY_COLOR] = c;  arr[ArrayMesh.ARRAY_TEX_UV] = u
	arr[ArrayMesh.ARRAY_TANGENT] = t; arr[ArrayMesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new(); mi.mesh = am
	return mi


func _ready() -> void:
	if OS.has_environment("BLOCK_ISO_OUT"):
		OUT_DIR = OS.get_environment("BLOCK_ISO_OUT")
	if OS.has_environment("BLOCK_ISO_BLOCK"):
		BLK = OS.get_environment("BLOCK_ISO_BLOCK")
	if OS.has_environment("BLOCK_ISO_METALLIC"):
		METALLIC = float(OS.get_environment("BLOCK_ISO_METALLIC"))
	print(BUILD_STAMP, " block=", BLK, " out=", OUT_DIR, " metal=", METALLIC)
	var flatonly := OS.has_environment("BLOCK_ISO_FLATONLY")
	print("BLOCK_ISO_MODE=", "flat" if flatonly else "pbr")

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

	_mat_pbr = _make_mat(true and not flatonly)
	_mat_flat = _make_mat(false)
	_ground = _ground_mesh(); _ground.material_override = _mat_pbr
	add_child(_ground)
	_cube = MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(1, 1, 1)
	_cube.mesh = bm; _cube.position = Vector3(2, 0.5, 2)
	_cube.material_override = _mat_pbr
	add_child(_cube)

	_cam = Camera3D.new(); _cam.current = true
	add_child(_cam)
	_cam.position = Vector3(-1.5, 2.2, -1.5)
	_cam.look_at(Vector3(2.0, 0.4, 2.0), Vector3.UP)

	if OS.has_environment("BLOCK_ISO_CLOSE"):
		light.rotation_degrees = Vector3(-15.0, 35.0, 0.0)
		light.light_energy = 1.9
		_mat_pbr.normal_depth = 2.5
		_cam.position = Vector3(0.6, 0.26, 0.5)
		_cam.look_at(Vector3(2.4, 0.0, 2.7), Vector3.UP)


func _shoot(tag: String) -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var path := OUT_DIR + "/" + BLK + "_" + tag + ".png"
	var img := get_viewport().get_texture().get_image()
	if img.save_png(path) != OK:
		print("BLOCK_ISO_FAIL save ", path); get_tree().quit(1); return
	var hc := HashingContext.new()
	hc.start(HashingContext.HASH_SHA256)
	hc.update(FileAccess.get_file_as_bytes(path))
	print("SHOT ", tag, " ", path, " sha256=", hc.finish().hex_encode())


func _process(_dt: float) -> void:
	_n += 1
	if _n >= WATCHDOG:
		print("BLOCK_ISO_FAIL watchdog frames=", _n)
		get_tree().quit(2); return
	if _n == SHOT_PBR:
		_shoot("pbr")
	elif _n == SHOT_FLAT:
		_ground.material_override = _mat_flat
		_cube.material_override = _mat_flat
		_shoot("flat")
	elif _n == SHOT_FAR:
		_ground.material_override = _mat_pbr
		_cube.material_override = _mat_pbr
		_cam.position = Vector3(-1.0, 1.4, -7.0)
		_cam.look_at(Vector3(2.0, 0.0, 2.0), Vector3.UP)
		_shoot("far")
		print("BLOCK_ISO_OK out=", OUT_DIR, " frames=", _n)
		get_tree().quit(0)
