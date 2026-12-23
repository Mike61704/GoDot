extends Node3D
## One voxel torch for the glove and the world. Dimensions are in metres
## before the held model is scaled down. The base is the mounting point.

static var _parts := {}
var light := OmniLight3D.new()
var fire := Node3D.new()
var _tongues: Array[MeshInstance3D] = []
var _sparks: Array[MeshInstance3D] = []
var _energy: float
var _phase: float


func _init(held := false, phase := 0.0) -> void:
	if _parts.is_empty():
		_build_parts()
	_phase = phase
	_energy = 3.6 if held else 3.2
	_part(self, "Handle")
	fire.name = "TorchFlame"
	fire.position.y = .474
	add_child(fire)
	for key in ["Blaze", "Heart", "Lick"]:
		_tongues.append(_part(fire, key))
	for i in 3:
		_sparks.append(_part(fire, "Ember"))
	_part(fire, "Halo").position.y = .097
	light.name = "TorchLight"
	light.light_color = Color("ffac60")
	light.omni_range = 12.0 if held else 14.0
	light.position.y = .60
	add_child(light)
	if not held: preload('res://scripts/fire_sound.gd').attach(self,light.position,4.0)
	animate(0.0, Basis.IDENTITY)


func animate(seconds: float, handle_basis: Basis) -> void:
	var t := seconds + _phase
	var pulse := .09 * sin(t*12.7) + .055 * sin(t*21.3) + .035 * sin(t*33.1)
	light.light_energy = _energy * (.91 + pulse*.65)
	# The flame rises vertically even from an angled wall bracket.
	fire.basis = handle_basis.orthonormalized().inverse()
	for i in _tongues.size():
		var tongue := _tongues[i]
		tongue.scale.y = 1.0 + pulse + .11*sin(t*8.1 + i*2.2)
		tongue.rotation.z = .074*sin(t*5.6+i) + .044*sin(t*10.6+i)
	for i in _sparks.size():
		var age := fposmod(t * (.81 + .12*i) + .38*i, 1.0)
		var spark := _sparks[i]
		spark.position = Vector3(.068*sin(t*3+i*4), .13 + .235*age, .042*cos(t*4+i))
		spark.scale = Vector3.ONE * maxf(.001, sin(age*PI))


static func _part(parent: Node3D, key: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = key
	mi.mesh = _parts[key]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


# Bake the little blocks into shared meshes once, not one draw per voxel.
static func _bake(key: String, blocks: Array, glow := false) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cube := BoxMesh.new().get_mesh_arrays()
	for block in blocks:
		var center := Vector3(block[0],block[1],block[2]) * .001
		var size := Vector3(block[3],block[4],block[5]) * .001
		var color := Color(block[6]).srgb_to_linear()
		for idx in cube[Mesh.ARRAY_INDEX]:
			var n: Vector3 = cube[Mesh.ARRAY_NORMAL][idx]
			var shade := 1.0 + n.dot(Vector3(-.26,.45,.12)) * (.38 if glow else 1.0)
			st.set_color(Color(color * shade, 1.0))
			st.add_vertex(center + cube[Mesh.ARRAY_VERTEX][idx] * size)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if glow:
		mat.emission_enabled = true
		mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		mat.emission = Color.WHITE
		mat.emission_energy_multiplier = .38
	st.set_material(mat)
	st.index()
	_parts[key] = st.commit()


static func _build_parts() -> void:
	# Block centers, dimensions in millimetres and sRGB tint.
	var shaft := [
		[0,208,0,60,416,60,"864527"], [0,19,0,70,34,70,"452c27"],
		[0,38,0,72,9,72,"bd7237"], [0,314,0,74,28,74,"4a2a20"],
		[0,334,0,80,14,80,"d88a40"], [0,359,0,96,36,96,"56392f"],
		[0,390,0,116,30,116,"352c30"], [0,414,0,134,24,134,"b26732"],
		[0,429,0,138,9,138,"ffa944"], [0,451,0,128,36,128,"512d25"],
		[0,471,0,122,13,122,"f45412"]
	]
	for face in 4:
		var rot := Basis(Vector3.UP,face*PI*.5)
		for stripe in [[-18,222,8,142,"ae6230"],[7,254,6,81,"693820"],[20,206,5,117,"c97936"],
				[-12,276,5,33,"d38b46"],[13,184,5,29,"5b311c"]]:
			var p := rot * Vector3(stripe[0],stripe[1],30)
			var size := (rot * Vector3(stripe[2],stripe[3],2)).abs()
			shaft.append([p.x,p.y,p.z,size.x,size.y,size.z,stripe[4]])
		var rivet := rot * Vector3(0,391,59)
		shaft.append([rivet.x,391,rivet.z,16,16,16,"eba955"])
		var post := rot * Vector3(55,456,55)
		shaft.append([post.x,456,post.z,22,62,22,"643720"])
	for i in 5:
		shaft.append([0,66+i*21,0,65,18,65,"583021" if i%2 else "6f3d27"])
	_bake("Handle", shaft)
	_bake("Blaze", [
		[0,36,0,114,75,108,"f85909"],[0,83,0,95,63,89,"ff8b08"],
		[6,134,0,64,49,61,"ffab0a"],[-4,169,0,44,40,43,"ff7b05"],
		[-16,203,0,27,31,26,"ff5709"],[-8,226,0,15,18,14,"ff7a0a"]
	],true)
	var core := [[0,49,0,76,72,76,"ffdc35"],[0,91,0,58,65,59,"ffec56"]]
	for i in 4:
		var axis := Vector3.BACK.rotated(Vector3.UP,i*PI*.5)
		for row in [[55,45,69,75,"ffac0c"],[55,60,44,92,"ffda22"],
				[49,104,24,50,"fff36c"],[64,47,26,65,"fff7a0"]]:
			var size := Vector3(row[2],row[3],14 + (4 if row[1] == 60 else 0)).rotated(Vector3.UP,i*PI*.5).abs()
			core.append([axis.x*row[0],row[1],axis.z*row[0],size.x,size.y,size.z,row[4]])
	_bake("Heart",core,true)
	_bake("Lick", [
		[-52,68,-6,34,72,48,"ff8c08"],[-65,128,-6,22,56,25,"ff5705"],
		[48,79,8,27,74,44,"ffbe15"],[61,126,8,20,46,23,"ff7606"],
		[67,158,8,12,23,13,"ff5907"]
	],true)
	_bake("Ember",[[0,0,0,10,15,10,"ffb021"]],true)
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0,.30,.62,1])
	grad.colors = PackedColorArray([Color("ff942064"), Color("ff730636"), Color("ff56000e"), Color("ff490000")])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(.5,.5)
	tex.fill_to = Vector2(1,.5)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.albedo_texture = tex
	var halo := QuadMesh.new()
	halo.size = Vector2(.62,.62)
	halo.material = mat
	_parts["Halo"] = halo
