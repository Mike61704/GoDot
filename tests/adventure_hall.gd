extends SceneTree
## Staged cross-section, for checking the pieces together at gameplay scale.
const Models := preload("res://scripts/frontier_assets.gd")
const B := Blocks.Id


func _initialize() -> void:
	run.call_deferred()


func prop(id: int, x: float, y: float, z: float, yaw := 0.0) -> void:
	var node := MeshInstance3D.new()
	node.mesh = Models.model(id)
	node.position = Vector3(x,y+1,z)
	node.rotation_degrees.y = yaw
	root.add_child(node)


func lamp(x: float,y: float,z: float,power: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = Color("ffb563")
	light.light_energy = power
	light.omni_range = 3.1
	light.position = Vector3(x,y+1,z)
	root.add_child(light)


func run() -> void:
	root.size = Vector2i(1360,850)
	root.msaa_3d = Viewport.MSAA_4X
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(10,6,19)
	camera.look_at(Vector3(7.95,2.53,5.8))
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 4.8
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("1a2734")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e8e1dc")
	env.ambient_light_energy = .5
	camera.environment = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48,24,0)
	sun.shadow_enabled = true
	sun.light_color = Color("ffe2bc")
	sun.light_energy = .78
	root.add_child(sun)
	var data := preload("res://tests/mesher_test.gd")._blank_rd()
	for x in range(3,13):
		for z in range(4,11):
			WorldGen.set_block(data,x,0,z,B.PLANKS)
			if x != 3 and z != 4:
				continue
			for y in range(1,5):
				var block := B.ASHLAR
				if x == 3 and z in [4,7,10] or z == 4 and x in [6,9,12] or y == 4:
					block = B.HEWN_OAK if y < 4 else B.LOG_WALL
				if z == 4 and x in [4,11] and y == 2:
					prop(502,x,1,4.96)
				else:
					WorldGen.set_block(data,x,y,z,block)
	var shell := MeshInstance3D.new()
	shell.mesh = WorldRoot.build_column_geometry(data,0,0).mesh
	root.add_child(shell)
	for i in 4:
		prop([568,569,570,583][i],5.55+i*1.48,2.58,5.18)
		prop(523,5.55+i*1.48,1.52,5.21)
		prop(524,5.55+i*1.48,1.91,5.22)
		lamp(5.55+i*1.48,2.25,5.55,1.5)
	for i in 6:
		prop([562,563,564,565,567,582][i],5.22+i*.49,0,5.73)
	for i in 3:
		prop(574+i,9.33+i*.58,0,5.74)
	for x in [7.8,8.8]:
		prop(527,x,0,7)
	prop(518,8.3,.025,7)
	prop(580,7.84,.87,7,-15)
	prop(581,8.45,.87,6.85,15)
	for i in 3:
		prop(577+i,8.24+i*.32,.87,7.27)
	prop(525,7.54,.87,7.13)
	lamp(7.54,1.38,7.13,1.55)
	prop(521,4.7,0,7)
	prop(573,4.7,1,7,20)
	prop(572,5.34,0,7.1)
	prop(530,10.7,0,7.3)
	lamp(10.7,.99,7.3,2.25)
	for frame in 8:
		await RenderingServer.frame_post_draw
	var path := "res://artifacts/adventure_hall.png"
	if root.get_texture().get_image().save_png(path) != OK:
		quit(1)
		return
	print("CAPTURE_OK ",path)
	quit()
