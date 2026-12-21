extends "res://tests/build_preview_test.gd"
## Synthetic stepped oak end walls; require automatic furnishing updates.
## Windowed: --resolution 1280x720 -- <output folder>

const EDGES := [Vector2i(72,127), Vector2i(72,129), Vector2i(73,130), Vector2i(74,129),
	Vector2i(75,131), Vector2i(76,130), Vector2i(77,125), Vector2i(78,129), Vector2i(78,126)]
const CENTER := Vector3(76,99,128.5)
var decor := preload("res://scripts/furnishings.gd").new()


func fixture() -> void:
	for x in range(72,80):
		for z in range(125,132):
			var top := 100 - absi(z-128)
			for y in range(94 if x in [72,79] else top, top+1):
				WorldGen.set_block(w.rd,x,y,z,36 if top == 97 and y == 97 and x in [72,79] else 15)
			var yaw := PI if z < 128 else (TAU if x%2 else 0.0)
			var data := [839,x+.5,top+1,z+.5,yaw]
			if z == 128: data = [842,x+.5,101,z+.5,PI if x%2 else 0.0]
			if Vector2i(x,z) in EDGES: data.append("roof_edge")
			decor.records[str(Vector3i(x,top+1,z))] = data

func ends(panel: Node) -> int:
	return int(panel.has_node("GableFront")) + int(panel.has_node("GableBack"))

func verify_wall() -> void:
	check(decor.pieces.size() == 56, "all slopes and caps mounted")
	for key in decor.pieces:
		var panel: MeshInstance3D = decor.pieces[key]
		var pos := Vector3i(panel.position.floor())
		var expected := pos.x in [72,79]
		check(ends(panel) == int(expected), "only wall ends close " + key)
		for node in panel.find_children("Gable*","MeshInstance3D",false,false):
			var box: AABB = node.global_transform * node.mesh.get_aabb()
			check(absf(box.get_center().x - (72 if pos.x==72 else 80)) < .1, "outward " + key)
			if pos.z == 128:
				check(box.size.x < .15 and box.size.y > .23 and box.size.z > .65, "ridge boards " + key)
			else:
				check(box.size.x < .15 and box.size.y > .7 and box.size.z > .72, "thin cut boards " + key)

func proof() -> void:
	if DisplayServer.get_name() == "headless" or OS.get_cmdline_user_args().is_empty(): return
	for y in [5,6]:
		for z in [7,8]:
			var chunk := MeshInstance3D.new()
			chunk.mesh = Mesher.build_chunk_mesh(w.rd,4,y,z)
			chunk.position = Vector3(4,y,z)*16
			w.add_child(chunk)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42,-62,0)
	sun.shadow_enabled = true
	w.add_child(sun)
	var cam := Camera3D.new()
	cam.environment = Environment.new()
	cam.environment.background_mode = Environment.BG_COLOR
	cam.environment.background_color = Color("a0c4e0")
	cam.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	cam.environment.ambient_light_color = Color("afbfd1")
	w.add_child(cam)
	var poses := {"end":Vector3(66,95.6,128.5), "angled":Vector3(67,95.6,135)}
	poses["peak"] = Vector3(70,100.7,128.5)
	for angle in poses:
		cam.position = poses[angle]
		cam.look_at(Vector3(72,101.1,128.5) if angle=="peak" else Vector3(72 if angle=="end" else 74,98.6,128.5))
		for phase in ["before","after"]:
			for fill in decor.find_children("Gable*","MeshInstance3D",true,false):
				fill.visible = phase == "after"
			for frame in 4: await RenderingServer.frame_post_draw
			var path := OS.get_cmdline_user_args()[0].path_join("fish_gables_%s_%s.png" % [angle,phase])
			check(root.get_texture().get_image().save_png(path) == OK, path)

func reload_fixture() -> void:
	var path := "user://fish_gables_%s.json" % Time.get_ticks_usec()
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify({"furniture":decor.records,"mounts":decor.supports_by_key}))
	file.close()
	decor.stream(Vector3.ZERO)
	await process_frame
	check(decor.pieces.is_empty(), "unloaded")
	decor.setup(w,JSON.parse_string(FileAccess.get_file_as_string(path)))
	decor.stream(CENTER)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func extensions() -> void:
	var edge := Vector3i(71,98,131)
	var parent := str(edge + Vector3i.RIGHT)
	var key := str(edge)
	var inv := PlayerInventory.new()
	inv.save_path_override = "user://fish_inv_%s.json" % Time.get_ticks_usec()
	w.add_child(inv)
	w._inventory = inv
	w._inv_loaded = true
	inv.ensure_ready()
	inv.add(839,1)
	check(decor.place(839,edge,Vector3.FORWARD,Vector3.ZERO,Vector3i.LEFT), "snap free overhang")
	if not decor.pieces.has(key): return
	check(ends(decor.pieces[key]) == 0 and ends(decor.pieces[parent]) == 1, "no floating trim")
	await reload_fixture()
	check(ends(decor.pieces[key]) == 0 and ends(decor.pieces[parent]) == 1, "overhang reload")
	check(inv.count_of(839)==0 and decor.take(key), "one item spent")
	await physics_frame
	await physics_frame
	WorldGen.set_block(w.rd,71,97,131,15)
	check(decor.place(839,edge,Vector3.FORWARD,Vector3.ZERO), "extend wall")
	if not decor.pieces.has(key): return
	check(ends(decor.pieces[key]) == 1 and ends(decor.pieces[parent]) == 0, "move trim outward")
	check(decor.take(key) and inv.count_of(839)==1, "recover only placed tile")
	verify_wall()

func rotated() -> void:
	# Different covers but the same pitch, including wrapped and negative yaws.
	for x in [90,91]:
		for i in 6:
			var z := 125+i
			var yaw := PI*.5 if x==90 else -PI*.5
			WorldGen.set_block(w.rd,x,97,z,15)
			decor.records[str(Vector3i(x,98,z))] = [[710,711,824,829,834,839][i],x+.5,98,z+.5,yaw+TAU*(i%2)]
	decor.stream(CENTER)
	for x in [90,91]:
		for z in range(125,131):
			var panel: MeshInstance3D = decor.pieces[str(Vector3i(x,98,z))]
			check(ends(panel)==int(z in [125,130]), "mixed pitch run %s" % panel.position)
			for node in panel.find_children("Gable*","MeshInstance3D",false,false):
				var box: AABB = node.global_transform * node.mesh.get_aabb()
				check(absf(box.get_center().z - (125 if z==125 else 131)) < .1, "rotated outward")
	w._living = {"decor":decor}
	w._inventory = null
	w.edit_block(90,97,125,0)
	w._living = null
	check(ends(decor.pieces[str(Vector3i(90,98,125))])==0, "lost support, no floating boards")
	check(ends(decor.pieces[str(Vector3i(90,98,126))])==1, "new end after support removed")

func ridges() -> void:
	var x := 78
	for id: int in [600,716,717,827,832,837,842]:
		x += 2
		for i in 3:
			WorldGen.set_block(w.rd,x,97,140+i,15)
			var yaw := (0.0 if id == 600 else PI*.5) + i*PI
			decor.records[str(Vector3i(x,98,140+i))] = [id,x+.5,98,140.5+i,yaw]
		decor.stream(CENTER)
		for i in 3:
			var panel = decor.pieces[str(Vector3i(x,98,140+i))]
			check(ends(panel)==int(i!=1 and id not in [716,717]), "ridge end %d/%d" % [id,i])
			for node in panel.find_children("Gable*","MeshInstance3D",false,false):
				var bounds: AABB = node.global_transform * node.mesh.get_aabb()
				check(absf(bounds.get_center().z - (140 if i==0 else 143)) < .1, "ridge orientation")

func run() -> void:
	w.streaming = false
	w.rd = preload("res://tests/mesher_test.gd")._blank_rd()
	root.add_child(w)
	w.add_child(decor)
	decor.setup(w,{})
	fixture()
	decor.stream(CENTER)
	verify_wall()
	await proof()
	await reload_fixture()
	verify_wall()
	await extensions()
	rotated()
	ridges()
	w.free()
	if not failed: print("FISH_GABLES_OK")
	quit(1 if failed else 0)