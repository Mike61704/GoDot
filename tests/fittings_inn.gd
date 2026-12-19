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
	camera.position = Vector3(13,10,21)
	camera.look_at(Vector3(7.8,2.43,7.4))
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 10.55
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
				var block := B.LIMEWASH if y > 1 else B.ASHLAR
				if x == 3 and z in [4,7,10] or z == 4 and x in [6,9,12] or y == 4:
					block = B.HEWN_OAK if y < 4 else B.LOG_WALL
				if z == 4 and x in [4,5,10,11] and y == 2:
					prop(502,x,1,4.96)
				else:
					WorldGen.set_block(data,x,y,z,block)
	var shell := MeshInstance3D.new()
	shell.mesh = WorldRoot.build_column_geometry(data,0,0).mesh
	root.add_child(shell)
	# Reading nook and wool bed.
	prop(516,4.65,0,6.22)
	prop(520,4.24,0,7.9,90)
	prop(507,4.7,0,9.5,60)
	prop(523,5.8,1.8,5.21)
	prop(528,5.86,2.19,5.28)
	prop(526,7.96,1.37,5.08)
	prop(526,4.08,1.35,9.2,90)
	# Sideboard and a pair of casks.
	prop(518,8,0,5.58)
	prop(531,7.7,.84,5.54)
	prop(524,8.65,.84,5.6)
	lamp(8.65,1.27,5.72,1.45)
	prop(521,11.83,0,5.52)
	prop(521,11.18,0,5.88)
	prop(522,12.18,0,6.37,-12)
	# Supper table, rugs and a low bench.
	prop(527,7.15,0,8.27)
	prop(527,8.13,0,8.27)
	prop(518,7.65,.025,8.1)
	prop(525,7.75,.86,8.1)
	lamp(7.75,1.33,8.1,1.35)
	prop(529,7.07,.86,8.18,-25)
	prop(529,8.27,.86,8,50)
	prop(517,6.36,0,8.13,80)
	prop(517,8.96,0,8.13,-82)
	prop(519,7.65,.025,8.97)
	prop(530,10.95,0,8.3)
	lamp(10.95,.99,8.3,2.25)
	prop(508,12.5,0,10.5,180)
	prop(512,5.6,0,10.36)
	prop(512,6.6,0,10.36)
	prop(524,5.6,1,10.36)
	lamp(5.6,1.3,10.36,1.2)
	for frame in 8:
		await RenderingServer.frame_post_draw
	var path := "res://artifacts/fittings_inn.png"
	if root.get_texture().get_image().save_png(path) != OK:
		quit(1)
		return
	print("CAPTURE_OK ",path)
	quit()
