extends SceneTree
const Models := preload("res://scripts/frontier_assets.gd")


func _initialize() -> void:
	run.call_deferred()


func prop(id: int, x: float, y: float, z: float, yaw := 0.0) -> void:
	var node := MeshInstance3D.new()
	node.mesh = Models.model(id)
	node.position = Vector3(x,y,z)
	node.rotation_degrees.y = yaw
	root.add_child(node)


func slab(pos: Vector3, size: Vector3, tone: String) -> void:
	var node := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	node.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(tone)
	node.material_override = mat
	node.position = pos
	root.add_child(node)


func tower(x: float, z: float, height: int) -> void:
	for y in height:
		for i in range(-1,2):
			for j in range(-1,2):
				if i == 0 and j == 0:
					continue
				var slit := y in [2,4,6] and ((i == 0 and j == 1) or (j == 0 and i != 0))
				prop(587 if slit else 586,x+i,y,z+j,90*i if j == 0 else 0)
	for i in range(-1,2):
		prop(608,x+i,height-.5,z+1.6)
		prop(608,x+1.6,height-.5,z+i,90)
	prop(602,x,height,z)
	prop(526,x,2.8,z+1.58)
	prop(591,x-1,0,z+2)
	prop(591,x+1,0,z+2)


func run() -> void:
	root.size = Vector2i(1440,960)
	root.msaa_3d = Viewport.MSAA_4X
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(10,11,24)
	cam.look_at(Vector3(0,4.1,-1))
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 15.3
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("233749")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e1eaff")
	env.ambient_light_energy = .72
	cam.environment = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46,-35,0)
	sun.shadow_enabled = true
	sun.light_color = Color("ffe1b9")
	sun.light_energy = 1.2
	root.add_child(sun)
	slab(Vector3(0,-.66,0),Vector3(15,1,13),"443f42")
	slab(Vector3(0,-.25,3.25),Vector3(14.98,.2,6.48),"317287")
	slab(Vector3(0,-.27,-2.95),Vector3(13,.54,6.9),"66764a")
	slab(Vector3(0,-.27,4.99),Vector3(14,.54,2.98),"778950")
	for x in range(-6,7):
		for y in range(3):
			if abs(x) >= 2:
				prop(586,x,y,0)
		prop(588,x,3,0)
		for z in [4,5]:
			if abs(x) <= 1:
				prop(589,x,-.375,z)
	prop(592,0,0,0)
	prop(593,0,0,0)
	prop(594,0,-.25,2)
	prop(609,0,3,.33)
	for side in [-1,1]:
		tower(4*side,0,6)
		tower(4*side,-4,7)
		for z in [-2,-3]:
			for y in 4:
				prop(586,4*side,y,z)
		prop(607,side*2,0,.87)
		prop(530,side*2,2,.87)
		prop(530,side*2,0,4)
	for x in range(-2,3):
		for y in 6:
			prop(586,x,y,-4)
		prop(608,x,5.5,-3.41)
		if x != 0:
			prop(596,x,3.5,-3.32)
	prop(597,0,4.13,-3.31)
	for z in [-5,-4,-3]:
		for side in [-1,1]:
			for i in 3:
				prop(599,side*(i+.5),8-i,z,180 if side == 1 else 0)
		prop(600,0,8.75,z)
	for x in [-2,0,2]:
		prop(601,x,6,-2.58)
	for x in [-1,1]:
		prop(601,x,7,-2.58)
	prop(601,0,8,-2.58)
	for i in range(3):
		slab(Vector3(0,6.5+i,-2.9),Vector3(4.1-i*2 if i < 2 else .1,1,.45),"754229")
	prop(609,0,6.38,-2.32)
	for frame in 8:
		await RenderingServer.frame_post_draw
	var path := "res://artifacts/castle_keep.png"
	if root.get_texture().get_image().save_png(path) != OK:
		quit(1)
		return
	print("CAPTURE_OK ",path)
	quit()
