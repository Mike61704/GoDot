extends SceneTree
# Windowed, disposable APPDATA. Compare each deposit to the same face in solid stone.
const ORES := [Blocks.Id.COAL_ORE, Blocks.Id.IRON_ORE, Blocks.Id.GOLD_ORE, Blocks.Id.DIAMOND_ORE]
const TORCH := Vector3i(24, 13, 20)
var world := WorldRoot.new()
var terrain := MeshInstance3D.new()
var camera: Camera3D
var failures := 0

func _init() -> void:
	start.call_deferred()

func start() -> void:
	print("ORE_DATA ", OS.get_user_data_dir())
	var blocks := PackedByteArray()
	blocks.resize(256 * 256 * WorldGen.REGION_HEIGHT)
	blocks.fill(Blocks.Id.STONE)
	var heights := PackedByteArray()
	heights.resize(256 * 256)
	heights.fill(40)
	world.rd = {"blocks": blocks, "heightmap": heights, "rx":0, "rz":0}
	for x in range(18,31):
		for z in range(20,31):
			for y in range(11,16):
				WorldGen.set_block(world.rd,x,y,z,Blocks.Id.AIR)
	world.scripted_drive = true
	world._build_environment()
	world._time = 0.0
	world._apply_daylight()
	world._make_torch_entity(TORCH)
	# Use real environment and torch children, without booting streaming or saves.
	for child in world.get_children():
		world.remove_child(child)
		root.add_child(child)
	root.add_child(terrain)
	var player := WorldRoot.PLAYER_SCENE.instantiate()
	player.process_mode = Node.PROCESS_MODE_DISABLED
	player.position = Vector3(24.5,11.85,24.5)
	root.add_child(player)
	camera = player.camera()
	camera.rotation_degrees.x = -12
	camera.current = true
	var torch: Node3D = world._torch_entities[TORCH]
	assert(not torch.basis.is_equal_approx(Basis.IDENTITY))
	if '--belt' in OS.get_cmdline_user_args():
		torch.hide()
		remesh(true,true)
		await capture('without_belt')
		world.player = player
		world._inventory = PlayerInventory.new()
		root.add_child(world._inventory)
		world._inventory.set_creative(false)
		world._inventory.add(524)
		assert(world._inventory.wear('belt',524))
		var lamp = preload('res://scripts/belt_lantern.gd').new()
		lamp.tick({'world':world},player.position-Vector3.UP*.84,1)
		await capture('with_belt')
		world.free()
		print('BELT_RENDER_OK')
		quit()
		return
	for percent in [100,70]:
		SettingsStore.current()["graphics/render_percent"] = percent
		preload("res://scripts/graphics_boot.gd").apply_scale(root)
		for textured in [true,false]:
			SettingsStore.current()["graphics/textures"] = textured
			WorldRoot._sync_gfx_materials()
			var tag := "ore_%d_%s_" % [percent,"pbr" if textured else "flat"]
			print(tag, root.scaling_3d_scale)
			remesh(false,false)
			var stone := await capture(tag+"stone")
			remesh(false,true)
			var hidden := await capture(tag+"hidden")
			if hidden.get_data() != stone.get_data():
				print("HIDDEN DIFFERENCE")
				failures += 1
			remesh(true,true)
			var ore := await capture(tag+"torch")
			for floor_face in [false,true]:
				var masks := []
				for i in 4:
					var mask := measure(ore,stone,floor_face,i)
					for other in masks:
						var different := 0
						for j in mask.size():
							if mask[j] != other[j]: different += 1
						if different < 100: failures += 1
					masks.append(mask)
			torch.hide()
			await compare_original(tag+"dark")
			torch.show()
			await set_roof(false)
			await compare_original(tag+"day")
			await set_roof(true)
	world.free()
	print("ORE_LIGHT failures=",failures)
	quit(int(failures>0))

func set_roof(closed:bool) -> void:
	for x in range(18,31):
		for z in range(20,31):
			for y in range(16,WorldGen.REGION_HEIGHT):
				world.rd.blocks[(z << 16)+(x << 8)+y] = Blocks.Id.STONE if closed else Blocks.Id.AIR
			world.rd.heightmap[x+256*z] = 40 if closed else 10
	world._time = 0.0 if closed else 0.5
	world._apply_daylight()
	remesh(true,true)
	# Procedural sky radiance settles incrementally after time changes.
	for frame in 20:
		await RenderingServer.frame_post_draw

func compare_original(tag:String) -> void:
	var actual := await capture(tag)
	var original := terrain.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
	original.next_pass = null
	terrain.material_override = original
	var reference := await capture(tag+"_reference")
	terrain.material_override = null
	if actual.get_data() != reference.get_data():
		print("UNEXPECTED LIGHT ",tag)
		failures += 1

func remesh(exposed:bool, buried:bool) -> void:
	for i in 4:
		for depth in 2:
			var id:int = ORES[i] if (exposed if depth==0 else buried) else Blocks.Id.STONE
			WorldGen.set_block(world.rd,22+i,12,19-depth,id)
			WorldGen.set_block(world.rd,22+i,10-depth,21,id)
	var arrays := WorldRoot.build_column_arrays(world.rd,1,1)
	terrain.mesh = WorldRoot.commit_column_arrays(arrays).mesh
	if not exposed and terrain.mesh.surface_get_material(0).next_pass != null:
		print("Unnecessary mineral pass on plain stone")
		failures += 1

func capture(tag:String) -> Image:
	for frame in 5:
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	assert(image.save_png("user://"+tag+".png")==OK)
	if tag == "ore_70_pbr_torch" and OS.has_feature("editor"):
		var path := "res://artifacts/ore_light_render.png"
		if image.save_png(path) == OK: print("CAPTURE_OK ",path)
	return image

func measure(ore:Image, stone:Image, floor_face:bool, i:int) -> PackedByteArray:
	var mask := PackedByteArray()
	var changed := 0
	var delta := Vector3.ZERO
	for y in 40:
		for x in 40:
			var v := (y+.5)/40.0
			var pos := Vector3(22+i+(x+.5)/40.0,11 if floor_face else 12+v,21+v if floor_face else 20)
			var uv := Vector2i(camera.unproject_position(pos))
			var c := ore.get_pixelv(uv)-stone.get_pixelv(uv)
			var rgb := Vector3(c.r,c.g,c.b)*255
			mask.append(int(rgb.length() > 20))
			if rgb.length() > 20:
				changed += 1
				delta += rgb
	print("floor=",floor_face," id=",ORES[i]," coverage=",changed/16.0," delta=",delta/maxi(changed,1))
	var mean := delta/maxi(changed,1)
	var color_ok := [mean.z > mean.x and mean.y < 65, mean.x > mean.y*2,
		mean.y > mean.x*.55 and mean.x > mean.z+40, mean.z > mean.x+45 and mean.y > mean.x+45]
	if changed < 128 or changed > 480 or not color_ok[i]:
		failures += 1
	return mask
