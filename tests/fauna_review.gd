extends "res://tests/frontier_review.gd"
const Animals := preload("res://scripts/fauna.gd")


func run() -> void:
	root.size = Vector2i(1500,800)
	root.msaa_3d = Viewport.MSAA_4X
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 8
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
	label_at("THE FRONTIER    /    FIELD & FOREST",Vector2(750,25),26,Color("ffcf86"))
	var actors: Array[Node3D] = []
	for i in Animals.SPECIES.size():
		var species: String = Animals.SPECIES[i]
		var animal := Animals.create(species)
		root.add_child(animal)
		actors.append(animal)
		animal.rotation_degrees = Vector3(12,-33,0)
		var box := AABB()
		for mesh in animal.find_children("*","MeshInstance3D",true,false):
			box = box.merge(mesh.global_transform * mesh.get_aabb())
		var x := 150 + i%5*300
		var y := 204 + floori(i/5.0)*350
		var factor := 2.53/maxf(box.size.x,box.size.y)
		animal.scale = Vector3.ONE*factor
		animal.position = Vector3(x-750,400-y,0)/100 - box.get_center()*factor
		label_at(species.capitalize(),Vector2(x,y+141),21,Color("f3e0c2"))
	# Optional real-time joint inspection. Default mode captures neutral silhouettes.
	if "--live" in OS.get_cmdline_user_args():
		while not Input.is_key_pressed(KEY_ESCAPE):
			var seconds := Time.get_ticks_msec()/1000.0
			var cycle := fmod(seconds,8.0)
			var stride := smoothstep(0.0,.5,cycle)*(1.0-smoothstep(3.5,4.0,cycle))
			var feed := smoothstep(4.0,5.4,cycle)*(1.0-smoothstep(6.4,7.9,cycle))
			for i in actors.size():
				Animals.pose(actors[i],seconds*(5.0+.55*i),stride,.75*feed)
			await process_frame
		quit()
		return
	for frame in 6:
		await RenderingServer.frame_post_draw
	var path := "res://artifacts/fauna.png"
	if root.get_texture().get_image().save_png(path) != OK:
		quit(1)
		return
	print("CAPTURE_OK ",path)
	quit()
