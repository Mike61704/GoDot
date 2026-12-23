extends "res://tests/frontier_review.gd"
const Foes := preload("res://scripts/monsters.gd")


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
	env.background_color = Color("202337")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff5ed")
	env.ambient_light_energy = .85
	cam.environment = env
	root.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-43,34,0)
	sun.light_energy = 1
	root.add_child(sun)
	label_at("BESTIARY    /    VARIANTS" if variants() else "THE FRONTIER    /    BESTIARY",Vector2(780,20),26,Color("ffcf86"))
	var live := "--live" in OS.get_cmdline_user_args()
	var cols := 4 if variants() else 6
	var width := 1560.0/cols
	for i in Foes.KINDS.size():
		var kind: String = Foes.KINDS[i]
		var x := (i%cols+.5)*width
		var y := (floori(i/float(cols))+.5)*(286 if variants() else 428)+32
		var seen := []
		for j in range(3 if variants() else 1):
			var actor = Foes.create(kind,83,j)
			# Show distinct available weapons for the multi-actor sheet.
			if variants() and Foes.LOADOUTS.has(kind):
				var candidate := j
				while actor.profile.weapon in seen and candidate < 64:
					actor.free()
					candidate += 1
					actor = Foes.create(kind,83,candidate)
				seen.append(actor.profile.weapon)
			root.add_child(actor)
			actor.set_process(live)
			actor.pose(0)
			actor.rotation_degrees = Vector3(9 if kind in ["dragon","giant_spider","slime"] else 3,-23 if kind=="dragon" else -14,0)
			var box := AABB()
			for mesh in actor.find_children("*","MeshInstance3D",true,false):
				box = box.merge(mesh.global_transform * mesh.get_aabb())
			var factor := minf((1.25 if variants() else 2.42)/box.size.x,(2.17 if variants() else 3.39)/box.size.y)
			actor.scale *= factor
			var dx := (j-1)*129 if variants() else 0
			actor.position = Vector3(x+dx-780,465-y,0)/100 - box.get_center()*factor
		label_at(kind.capitalize(),Vector2(x,y+(118 if variants() else 177)),19,Color("ffdeb3"))
	if live:
		while not Input.is_key_pressed(KEY_ESCAPE):
			await process_frame
		quit()
		return
	for frame in 6:
		await RenderingServer.frame_post_draw
	var path := "res://artifacts/monsters_variants.png" if variants() else "res://artifacts/monsters.png"
	if root.get_texture().get_image().save_png(path) != OK:
		quit(1)
		return
	print("CAPTURE_OK ",path)
	quit()
