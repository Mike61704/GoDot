extends SceneTree
## Check all three torch mounts against the actual shaded voxel material.
const MT := preload("res://tests/mesher_test.gd")


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var world := WorldRoot.new()
	world.rd = MT._blank_rd()
	for z in range(2,14):
		for x in range(2,14):
			for y in range(3,10):
				if y == 3 or z == 2 or x == 2 or x == 13:
					WorldGen.set_block(world.rd,x,y,z,Blocks.Id.STONE)
	var geo := WorldRoot.build_column_geometry(world.rd,0,0)
	var mesh := MeshInstance3D.new()
	mesh.mesh = geo.mesh
	root.add_child(mesh)
	var cam := Camera3D.new()
	root.add_child(cam)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("202337")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("777c9a")
	env.ambient_light_energy = .2
	cam.environment = env
	cam.position = Vector3(8.2,5.4,6.25)
	cam.rotation.x = -.22
	var av := ArmView.new()
	av.setup()
	cam.add_child(av)
	av.set_held_item(116)
	av.tick_swing(.75,0,false)
	var wall := Vector3i(7,5,3)
	var floor_cell := Vector3i(7,4,4)
	world._make_torch_entity(wall)
	world._make_torch_entity(floor_cell)
	var holder := world._torch_root
	world.remove_child(holder)
	root.add_child(holder)
	var mounted = world._torch_entities[wall]
	var standing = world._torch_entities[floor_cell]
	var ok := is_equal_approx(mounted.position.z,3.0) and is_equal_approx(standing.position.y,4.0)
	ok = ok and (mounted.basis * mounted.fire.basis).is_equal_approx(Basis.IDENTITY)
	ok = ok and av._torch.visible and av._torch_light.light_energy > 0
	var start: float = mounted.light.light_energy
	mounted.animate(.45,mounted.basis)
	ok = ok and not is_equal_approx(start,mounted.light.light_energy)
	if DisplayServer.get_name() != "headless":
		for i in 10:
			await RenderingServer.frame_post_draw
		var path := "res://artifacts/torch_rig.png"
		if root.get_texture().get_image().save_png(path) != OK:
			ok = false
		else:
			print("CAPTURE_OK ",path)
	world.free()
	print("TORCH_RIG_OK" if ok else "TORCH_RIG_FAIL")
	quit(0 if ok else 1)
