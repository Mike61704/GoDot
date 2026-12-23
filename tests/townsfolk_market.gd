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


func resident(role: String, id: int, x: float, z: float, yaw: float) -> void:
	var actor := preload("res://scripts/townsfolk.gd").create(role,514,id)
	actor.position = Vector3(x,0,z)
	actor.rotation_degrees.y = yaw
	root.add_child(actor)
	actor.set_process(false)
	actor.pose(0)


func run() -> void:
	root.size = Vector2i(1440,960)
	root.msaa_3d = Viewport.MSAA_4X
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(5,9,26)
	cam.look_at(Vector3(0,1.12,0))
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 8.1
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
	slab(Vector3(0,-.28,0),Vector3(9.96,.5,7.96),"584632")
	for i in 10:
		for j in 8:
			slab(Vector3(i-4.5,-.045,j-3.5),Vector3(.997,.09,.997),["b69773","b99c7e","c5a986"][(5*i+7*j)%3])
	for i in range(-4,5):
		prop(512,i,0,-3.55)
	prop(610,-2.6,0,-1.93)
	prop(612,-2.6,.91,-1.93)
	prop(611,.2,0,-1.93)
	prop(613,.2,.91,-1.93)
	prop(628,3.8,0,-2.5)
	prop(506,3.55,0,-.47)
	prop(629,4.42,0,-.9)
	prop(617,-4.68,0,-2.89)
	prop(521,4.42,0,2.32)
	prop(521,-4.25,0,-2.7)
	prop(539,-4.26,0,-2.06)
	prop(540,-4.69,0,-1.52)
	resident("farmer",3,-3.99,-1.22,15)
	resident("merchant",11,1.86,-1.66,-14)
	resident("blacksmith",7,3.39,-1.44,10)
	resident("villager",2,-2.53,-.56,33)
	resident("innkeeper",20,-1.28,-.3,-28)
	resident("healer",26,.45,-.35,-38)
	resident("guard",13,-3.85,2.45,25)
	resident("bard",34,-1.34,1.97,33)
	resident("villager",1,.23,2.63,-29)
	resident("hunter",16,3.34,1.64,-43)
	for frame in 8:
		await RenderingServer.frame_post_draw
	var path := "res://artifacts/townsfolk_market.png"
	if root.get_texture().get_image().save_png(path) != OK:
		quit(1)
		return
	print("CAPTURE_OK ",path)
	quit()
