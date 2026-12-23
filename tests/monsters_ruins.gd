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


func foe(kind: String, id: int, x: float, z: float, yaw: float, y := 0.0) -> void:
	var actor := preload("res://scripts/monsters.gd").create(kind,83,id)
	root.add_child(actor)
	actor.set_process(false)
	actor.pose(0)
	actor.position = Vector3(x,y,z)
	actor.rotation_degrees.y = yaw


func run() -> void:
	root.size = Vector2i(1440,960)
	root.msaa_3d = Viewport.MSAA_4X
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(4,9,26)
	cam.look_at(Vector3(0,2.3,-.25))
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 10.2
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("17182b")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("becfff")
	env.ambient_light_energy = .72
	cam.environment = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46,-35,0)
	sun.shadow_enabled = true
	sun.light_color = Color("ffcfab")
	sun.light_energy = 1.2
	root.add_child(sun)
	slab(Vector3(0,-.4,0),Vector3(12,.68,8),"403649")
	for i in 12:
		for j in 8:
			slab(Vector3(i-5.5,-.05,j-3.5),Vector3(.993,.1,.993),["625c68","696575","605c69"][(3*i+j+i*j)%3])
	for side in [-1,1]:
		for j in 3:
			for k in range(3-j):
				prop(586,side*(5.3-j),k,-3.1)
			prop(588,side*(5.3-j),3-j,-3.1)
		for level in 3:
			prop(586,side*2,level,-3)
			prop(586,side*2,level,-2)
		prop(590,side*2,2,-1.1)
		prop(607,side*3,0,-2.4)
		prop(530,side*3,2,-2.4)
		var flame := OmniLight3D.new()
		flame.light_color = Color("ff732e")
		flame.light_energy = 3
		flame.omni_range = 3
		flame.position = Vector3(side*3,3,-2.12)
		root.add_child(flame)
	prop(592,0,0,-3)
	prop(593,0,0,-3)
	for i in range(-2,3):
		prop(589,i,3,-3)
		prop(589,i,3,-2)
		prop(589,i,3,-1)
		prop(608,i,2.89,-.62)
	foe("dragon",2,0,-2.1,-32,3.375)
	foe("necromancer",0,-1.15,-1.6,-12)
	foe("troll",1,-4.48,-.75,26)
	foe("ghost",2,1.94,-.18,-22,1.08)
	foe("orc",2,4.78,.2,-27)
	foe("skeleton",0,-2.72,.14,18)
	foe("dark_knight",0,.75,.44,-20)
	foe("bandit",2,2.61,.73,-28)
	foe("goblin",0,-1.44,1.48,16)
	foe("giant_spider",0,-3.71,2.38,18)
	foe("slime",0,.22,2.91,-22)
	foe("zombie",1,4.57,2.75,-35)
	for frame in 8:
		await RenderingServer.frame_post_draw
	var path := "res://artifacts/monsters_ruins.png"
	if root.get_texture().get_image().save_png(path) != OK:
		quit(1)
		return
	print("CAPTURE_OK ",path)
	quit()
