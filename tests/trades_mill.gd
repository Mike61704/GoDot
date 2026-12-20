extends SceneTree
## Staged mill and demonstration field, with each crop shown from sprout to harvest.
const Models := preload("res://scripts/frontier_assets.gd")
const B := Blocks.Id
var data := preload("res://tests/mesher_test.gd")._blank_rd()


func _initialize() -> void:
	run.call_deferred()


func prop(id: int, x: float, y: float, z: float, yaw := 0.0) -> void:
	var part := MeshInstance3D.new()
	part.mesh = Models.model(id)
	part.position = Vector3(x,y,z)
	part.rotation_degrees.y = yaw
	root.add_child(part)


func cell(x: int, y: int, z: int, id: int) -> void:
	WorldGen.set_block(data,x,y,z,id)


func run() -> void:
	root.size = Vector2i(1440,960)
	root.msaa_3d = Viewport.MSAA_4X
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(16,16,28)
	cam.look_at(Vector3(8,4.62,8))
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 18.65
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("203143")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff1de")
	env.ambient_light_energy = .73
	cam.environment = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50,-36,0)
	sun.shadow_enabled = true
	sun.light_color = Color("fff1da")
	root.add_child(sun)
	for x in 16:
		for z in 16:
			var channel := z in [8,9] or (z==10 and x<8)
			cell(x,0,z,B.WATER if channel else B.DIRT)
			if not channel:
				var path := x in [8,9] and z>=6 or z in [6,7] and x>=9
				cell(x,1,z,B.GRAVEL if path else B.GRASS)
			elif x in [8,9]:
				cell(x,1,z,B.PLANKS)
	for x in range(2,9):
		for z in range(3,8):
			for y in range(2,6):
				if x not in [2,8] and z not in [3,7]:
					continue
				if z == 7 and x == 8 and y < 4:
					continue
				if z == 7 and x in [3,6] and y == 4:
					prop(502,x,y,7.95)
					continue
				var wall := B.ASHLAR if y == 2 else B.LIMEWASH
				if x in [2,5,8] or y==3:
					wall = B.HEWN_OAK if y!=3 else B.LOG_WALL
				if y==5 and z==7 and x not in [2,5,8]:
					wall = B.TIMBER_FRAME
				cell(x,y,z,wall)
	for step in range(5):
		for z in range(2,9):
			for x in [1+step,9-step]:
				cell(x,6+step,z,B.THATCH)
		for x in range(2+step,9-step):
			for z in [3,7]:
				cell(x,6+step,z,B.LOG_WALL if step==0 else B.LIMEWASH)
	for y in range(6,11):
		cell(7,y,4,B.BRICK)
	prop(500,8,2,7.96)
	prop(537,5.1,2.82,8.8)
	prop(536,9.85,2,5.52)
	prop(538,11.95,2,7.05,10)
	prop(540,11.83,2.54,7.05,12)
	prop(541,10.24,2,6.56)
	prop(539,12,2,5.25)
	prop(539,13.1,2,5.25)
	prop(539,12.53,2.88,5.25)
	prop(542,11.16,2,5.5,17)
	prop(535,10.2,2,3.66,-10)
	prop(534,14.6,2,5.8,-17)
	for x in range(2,4):
		prop(512,x+.5,2,11.45)
		if x == 3:
			prop(524,x+.5,3,11.45)
	for z in range(11,15):
		prop(512,15.4,2,z+.5,90)
	for x in range(10,16):
		prop(512,x+.5,2,14.95)
	for i in 3:
		var crop: String = ["wheat","flax","carrot"][i]
		for stage in 4:
			var source := load("res://assets/models/crop_%s_%d.glb" % [crop,stage]) as PackedScene
			for row in 2:
				var x := 10+stage
				var z := 11+i
				cell(x,1,z,B.DIRT)
				var plant := source.instantiate() as Node3D
				plant.position = Vector3(x+.28+row*.46,2,z+.5)
				plant.rotation_degrees.y = row*90
				root.add_child(plant)
	prop(538,5.1,2,13.45,-25)
	prop(539,5.1,2.54,13.45,-25)
	prop(542,4.1,2,13.7)
	for loc in [Vector2i(1,12),Vector2i(14,2)]:
		for y in range(2,5):
			cell(loc.x,y,loc.y,B.LOG)
		for x in range(-1,2):
			for z in range(-1,2):
				cell(loc.x+x,5,loc.y+z,B.LEAF)
				if abs(x)+abs(z)<=1:
					cell(loc.x+x,6,loc.y+z,B.LEAF)
		cell(loc.x,7,loc.y,B.LEAF)
	for x in [1,3,4,6,7,10,13,14]:
		cell(x,2,12 if x<8 else 1,B.FLOWER_RED if x%2 else B.GRASS_TUFT)
	var terrain := MeshInstance3D.new()
	terrain.mesh = WorldRoot.build_column_geometry(data,0,0).mesh
	root.add_child(terrain)
	for frame in 8:
		await RenderingServer.frame_post_draw
	var path := "res://artifacts/trades_mill.png"
	if root.get_texture().get_image().save_png(path) != OK:
		quit(1)
		return
	print("CAPTURE_OK ",path)
	quit()
