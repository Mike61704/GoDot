extends Node3D
## W0-plumb dev harness (12-18): renders a PBR test gallery using the MAIN
## mesher's corner/winding/FACE_UV tables with two rival UV orientation rules
## (A: FACE_UV ring semantics, B: playtest k-rule). Each pyramid: 3x3 GRASS
## slab + a FLOATING LOG at y=3 (all six log faces render: rings on top/bottom
## vs bark streaks on sides settle image-V orientation empirically). Left =
## rule A (white tint), right = rule B (warm tint). Dev-only; not a gate.
## Windowed run, auto-quits at shot.

var _tick := 0

func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var pm := ProceduralSkyMaterial.new()
	pm.sky_top_color = Color(0.45, 0.62, 0.85)
	sky.sky_material = pm
	env.sky = sky
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	add_child(sun)
	var cam := Camera3D.new()
	cam.position = Vector3(3.0, 4.5, 12.0)
	cam.rotation_degrees = Vector3(-12, -6, 0)
	add_child(cam)
	cam.current = true

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = TexturesPBR.albedo_tex()
	mat.normal_enabled = true
	mat.normal_texture = TexturesPBR.normal_tex()
	mat.roughness_texture = TexturesPBR.orm_tex()
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED  # kill lighting gradient: pure texture banding
	mat.vertex_color_use_as_albedo = true

	for rule in 2:
		var ox := -4.0 if rule == 0 else 3.0
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var c := PackedColorArray()
		var u := PackedVector2Array()
		var i32 := PackedInt32Array()
		for dx in 3:
			for dz in 3:
				_emit_block(v, n, c, u, i32, Vector3(ox + dx, 0, dz), Blocks.Id.GRASS, rule)
		_emit_block(v, n, c, u, i32, Vector3(ox + 1, 3, 1), Blocks.Id.GRASS, rule)
		var arr := ArrayMesh.new()
		var a := []
		a.resize(ArrayMesh.ARRAY_MAX)
		a[ArrayMesh.ARRAY_VERTEX] = v
		a[ArrayMesh.ARRAY_NORMAL] = n
		a[ArrayMesh.ARRAY_COLOR] = c
		a[ArrayMesh.ARRAY_TEX_UV] = u
		a[ArrayMesh.ARRAY_INDEX] = i32
		arr.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		var mi := MeshInstance3D.new()
		mi.mesh = arr
		mi.material_override = mat
		add_child(mi)

func _emit_block(v, n, c, u, i32, p: Vector3, id: int, rule: int) -> void:
	for fi in Mesher.FACES.size():
		var face: Array = Mesher.FACES[fi]
		var nr: Vector3 = face[0]
		var b: int = v.size()
		for k in 4:
			v.append(face[2 + k] + p)
			n.append(nr)
			c.append(Color(1, 1, 1, 1))
			u.append(_uv(id, fi, rule, k))
		for e in Mesher.TRI_ORDER:
			i32.append(b + e)

func _uv(id: int, fi: int, rule: int, k: int) -> Vector2:
	var pr: Rect2 = TexturesPBR.uv_rect(TexturesPBR.tile_for(id, fi))
	if rule == 0:
		var ring: Array = Mesher.FACE_UV[fi]
		var r2: Vector2 = ring[k]
		return Vector2(pr.position.x + r2.x * pr.size.x, pr.position.y + r2.y * pr.size.y)
	var x := pr.position.x if (k == 0 or k == 3) else pr.position.x + pr.size.x
	var y := pr.position.y if k < 2 else pr.position.y + pr.size.y
	return Vector2(x, y)

func _process(_d: float) -> void:
	_tick += 1
	if _tick == 200:
		var img := get_viewport().get_texture().get_image()
		img.save_png("res://artifacts/playtest/pt_orient.png")
		print("PTSHOT pt_orient OK ", img.get_size())
		get_tree().quit()
