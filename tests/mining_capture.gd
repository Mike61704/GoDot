extends SceneTree
## Render production terrain, cracks, debris and pickups in a disposable column.
const MT := preload("res://tests/mesher_test.gd")
const Chips := preload("res://scripts/break_chips.gd")

func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(8,6.35,10.1)
	cam.fov = 67.0
	cam.rotation.x = -.16
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("98c7dc")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = .64
	cam.environment = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40,-32,0)
	root.add_child(sun)
	var rd := MT._blank_rd()
	var ids := [Blocks.Id.COAL_ORE,Blocks.Id.IRON_ORE,Blocks.Id.GOLD_ORE,Blocks.Id.DIAMOND_ORE]
	for x in 16:
		for z in range(4,13):
			WorldGen.set_block(rd,x,3,z,Blocks.Id.STONE)
		for y in range(4,10):
			var id := Blocks.Id.STONE
			if y == 6 and x in [5,7,8,10]:
				id = ids[[5,7,8,10].find(x)]
			if y == 7:
				id = Blocks.Id.DIRT
			if y == 8:
				id = Blocks.Id.GRASS
			if y < 9:
				WorldGen.set_block(rd,x,y,5,id)
	var terrain := MeshInstance3D.new()
	terrain.mesh = WorldRoot.build_column_geometry(rd,0,0).mesh
	root.add_child(terrain)
	for i in 4:
		var crack := CrackOverlay.new()
		root.add_child(crack)
		crack.place_at(Vector3i(6+i,5,5),Vector3i.BACK)
		crack.set_progress([.24,.46,.70,.96][i])
		crack.visible = true
	ids.push_front(Blocks.Id.DIRT)
	ids.push_front(Blocks.Id.STONE)
	for i in ids.size():
		var drop := ItemDrop.new()
		drop.setup(ids[i],1,Vector3(5.75+i*.9,4.32,7.25))
		root.add_child(drop)
		drop.tick(.25,Vector3.ZERO)
	var chips := Chips.new()
	root.add_child(chips)
	chips.burst(Vector3i(10,5,5),Vector3i.BACK,Blocks.Id.STONE,20)
	chips._process(.24)
	chips.set_process(false)
	for i in 10:
		await RenderingServer.frame_post_draw
	var path := "res://artifacts/mining.png"
	if root.get_texture().get_image().save_png(path) != OK:
		quit(1)
		return
	print("CAPTURE_OK ",path)
	quit()
