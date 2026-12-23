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


func fauna(species: String, x: float, z: float, yaw: float, feed := 0.0, height := 0.0) -> void:
	var animal := preload("res://scripts/fauna.gd").create(species)
	root.add_child(animal)
	animal.position = Vector3(x,height,z)
	animal.rotation_degrees.y = yaw
	preload("res://scripts/fauna.gd").pose(animal,1.1,.85 if species == "robin" else 0.0,feed)


func run() -> void:
	root.size = Vector2i(1440,960)
	root.msaa_3d = Viewport.MSAA_4X
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(6,9,25)
	cam.look_at(Vector3(0,1.1,0))
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 8.8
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
	slab(Vector3(0,-.32,0),Vector3(11,.54,8),"63462e")
	slab(Vector3(0,-.065,0),Vector3(11.02,.13,8.02),"849c4b")
	for i in range(-5,6):
		prop(512,i,0,-3.75)
		if abs(i)>2:
			prop(512,i,0,3.75)
	for i in range(-3,4):
		prop(512,-5.35,0,i,90)
		prop(512,5.35,0,i,90)
	prop(623,-3.35,0,-2)
	prop(626,-3.6,0,-2.65)
	prop(625,-2.18,0,.25,-12)
	prop(539,4.4,0,-2.8)
	prop(539,3.6,0,-2.95,22)
	prop(539,4,.85,-2.8)
	prop(624,1,0,-3.15)
	prop(540,4.4,0,-2.06)
	fauna("horse",-3.48,-.45,-32,.8)
	fauna("cow",.25,-.95,-135,.35)
	fauna("sheep",2.54,-.7,-34)
	fauna("sheep",3.75,.23,-135,.56)
	fauna("pig",1.4,1.14,-32,.2)
	fauna("pig",2.63,1.62,-140)
	fauna("dog",-2.05,2.07,-14)
	fauna("chicken",-.3,1.3,-135)
	fauna("chicken",.38,2.49,-26,.62)
	fauna("rabbit",-1.2,2.98,-35)
	fauna("robin",1.97,-1.52,-130,0,2.68)
	var rng := RandomNumberGenerator.new()
	rng.seed = 117
	for i in 105:
		var x := rng.randf_range(-5.1,5.1)
		var z := rng.randf_range(-3.65,3.65)
		if absf(x)<3.8 and absf(z)<2.8:
			continue
		for j in 3:
			slab(Vector3(x+.065*j,.05,z),Vector3(.055,rng.randf_range(.12,.28),.065),"607e39")
		if i%4 == 0:
			slab(Vector3(x,.18,z),Vector3(.11,.08,.11),"ffdb58" if i%8 == 0 else "fff3db")
	for frame in 8:
		await RenderingServer.frame_post_draw
	var path := "res://artifacts/fauna_pasture.png"
	if root.get_texture().get_image().save_png(path) != OK:
		quit(1)
		return
	print("CAPTURE_OK ",path)
	quit()
