extends SceneTree
## Art mockup. Props are staged in openings by this test, not game placement code.
const Models := preload("res://scripts/frontier_assets.gd")
const B := Blocks.Id
var data := preload("res://tests/mesher_test.gd")._blank_rd()


func _initialize() -> void:
	run.call_deferred()


func prop(id: int, pos: Vector3, yaw := 0.0) -> void:
	var node := MeshInstance3D.new()
	node.mesh = Models.model(id)
	node.position = pos
	node.rotation_degrees.y = yaw
	root.add_child(node)


func run() -> void:
	root.size = Vector2i(1280,800)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(17,9,23)
	cam.look_at(Vector3(8,4.7,8))
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 14.5
	root.msaa_3d = Viewport.MSAA_4X
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("253444")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("f6edd9")
	env.ambient_light_energy = .62
	cam.environment = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-49,-32,0)
	sun.shadow_enabled = true
	sun.light_color = Color("ffe8ce")
	root.add_child(sun)
	for x in 16:
		for z in 16:
			var tile := B.GRASS
			if x in range(6,9) and z >= 10:
				tile = B.GRAVEL
			elif x in range(2,14) and z in range(4,13):
				tile = B.COBBLESTONE
			WorldGen.set_block(data,x,0,z,tile)
	for x in range(3,12):
		for z in range(5,11):
			WorldGen.set_block(data,x,1,z,B.ASHLAR)
			if x not in [3,11] and z not in [5,10]:
				continue
			for y in range(2,5):
				var wall := B.LOG_WALL
				if (x in [3,6,8,11] and z in [5,10]) or (z == 7 and x == 11):
					wall = B.HEWN_OAK
				if z == 10 and ((x == 7 and y <= 3) or (x in [5,9] and y == 3)):
					continue
				WorldGen.set_block(data,x,y,z,wall)
	for step in 4:
		for x in range(2,13):
			for z in [4+step,11-step]:
				WorldGen.set_block(data,x,5+step,z,B.OAK_SHINGLES)
		for z in range(5+step,11-step):
			for x in [3,11]:
				WorldGen.set_block(data,x,5+step,z,B.TIMBER_FRAME if step == 0 else B.LIMEWASH)
	for y in range(5,10):
		WorldGen.set_block(data,5,y,7,B.BRICK)
	WorldGen.set_block(data,7,1,11,B.PLANKS)
	var house := MeshInstance3D.new()
	house.mesh = WorldRoot.build_column_geometry(data,0,0).mesh
	root.add_child(house)
	prop(500,Vector3(7,2,10.92))
	for x in [5,9]:
		prop(502,Vector3(x,3,10.92))
	prop(504,Vector3(4.1,1,11.6))
	prop(507,Vector3(5.5,1,11.5),-8)
	prop(505,Vector3(10.8,1,11.6))
	prop(506,Vector3(9.4,1,11.9),-25)
	for i in 8:
		await RenderingServer.frame_post_draw
	var path := "res://artifacts/frontier_house.png"
	if root.get_texture().get_image().save_png(path) != OK:
		quit(1)
		return
	print("CAPTURE_OK ",path)
	quit()
