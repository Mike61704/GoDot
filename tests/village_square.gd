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


func run() -> void:
	root.size = Vector2i(1440,960)
	root.msaa_3d = Viewport.MSAA_4X
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(9,13,26)
	cam.look_at(Vector3(0,2.05,-.5))
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 14.6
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
	slab(Vector3(0,-.65,0),Vector3(17,1,12),"564337")
	slab(Vector3(0,-.25,0),Vector3(16.98,.24,11.98),"428196")
	slab(Vector3(-5.25,-.19,0),Vector3(6.5,.38,12),"779256")
	slab(Vector3(4.5,-.19,2.5),Vector3(8,.38,7),"779256")
	slab(Vector3(5.35,-.19,-3.5),Vector3(6.3,.38,5),"779256")
	slab(Vector3(1.35,-.19,-4.25),Vector3(1.7,.38,3.5),"779256")
	for j in range(6):
		for i in range(7):
			slab(Vector3(1.3+i,.006,j-.5),Vector3(.99,.014,.99),["b9a07c","ac926e","b49a77"][(i*7+j*5)%3])
	prop(631,-6.1,0,-3)
	prop(632,2.65,0,-4.2)
	prop(537,0,1.78,-2.08)
	slab(Vector3(0,1.78,-3.04),Vector3(.25,.25,1.25),"633b27")
	prop(633,-1.5,0,-4.1)
	prop(621,-.75,0,2)
	prop(610,2.2,0,.1)
	prop(612,2.2,.91,.1)
	prop(611,4.65,0,.1)
	prop(613,4.36,.91,.1)
	prop(614,5.29,.91,.29)
	prop(620,4,0,3.3)
	prop(619,6.85,0,.1,-25)
	prop(617,7.25,0,3.75)
	prop(617,1.5,0,4.45)
	prop(618,-2.8,0,2.8)
	prop(616,-3.3,0,-.35)
	prop(623,6.8,0,-3.4)
	prop(626,6.6,0,-3.65)
	prop(625,7.15,0,-1.48)
	prop(624,6.7,0,2.55)
	prop(622,-5.6,0,3.7,15)
	prop(628,-7.4,0,.05,18)
	prop(506,-6.25,0,1)
	prop(629,-7.65,0,1.32)
	prop(538,6.2,0,4.65,-25)
	prop(539,-3.3,0,-3.55)
	prop(539,-3.9,.01,-3.05,28)
	prop(540,-3,0,-2.8)
	prop(521,5.28,0,-2.62)
	prop(521,5.17,0,-1.83)
	for frame in 8:
		await RenderingServer.frame_post_draw
	var path := "res://artifacts/village_square.png"
	if root.get_texture().get_image().save_png(path) != OK:
		quit(1)
		return
	print("CAPTURE_OK ",path)
	quit()
