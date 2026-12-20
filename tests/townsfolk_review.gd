extends "res://tests/frontier_review.gd"
const Folk := preload("res://scripts/townsfolk.gd")


func variants() -> bool:
	return false


func run() -> void:
	root.size = Vector2i(1560,930)
	root.msaa_3d = Viewport.MSAA_4X
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 9.3
	cam.position.z = 15
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("192938")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff5ed")
	env.ambient_light_energy = .85
	cam.environment = env
	root.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-43,34,0)
	sun.light_energy = 1
	root.add_child(sun)
	label_at("RESIDENTS    /    THREE PER TRADE" if variants() else "THE FRONTIER    /    TOWNSFOLK",Vector2(780,22),26,Color("ffcf86"))
	var live := "--live" in OS.get_cmdline_user_args()
	for i in Folk.ROLES.size():
		var role: String = Folk.ROLES[i]
		if variants():
			for j in 3:
				var resident = Folk.create(role,514,i*3+j)
				root.add_child(resident)
				resident.set_process(live)
				resident.pose(0)
				resident.rotation_degrees.y = (j-1)*-12
				resident.position = Vector3((i%4-1.5)*3.88+(j-1)*1.18,1.51-floori(i/4.0)*2.86,0)
				resident.scale *= .95
			label_at(role.capitalize(),Vector2(198+i%4*388,320+floori(i/4.0)*286),18,Color("ffdeb3"))
			continue
		var actor = Folk.create(role,721,i)
		root.add_child(actor)
		actor.set_process(live)
		actor.pose(0)
		actor.rotation_degrees.y = -18
		var x := 130 + i%6*260
		var y := 418 + floori(i/6.0)*428
		actor.position = Vector3(x-780,465-y,0)/100
		actor.scale *= 1.61
		label_at(role.capitalize(),Vector2(x,y+9),20,Color("ffdeb3"))
	if live:
		while not Input.is_key_pressed(KEY_ESCAPE):
			await process_frame
		quit()
		return
	for frame in 6:
		await RenderingServer.frame_post_draw
	var path := "res://artifacts/townsfolk_variants.png" if variants() else "res://artifacts/townsfolk.png"
	if root.get_texture().get_image().save_png(path) != OK:
		quit(1)
		return
	print("CAPTURE_OK ",path)
	quit()
