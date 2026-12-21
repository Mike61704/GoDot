extends "res://tests/kiln_world.gd"
## -- --capture writes matched cold and burning views under user://.
const ID := 637
const Gear := preload("res://scripts/frontier_assets.gd")
const Kiln := preload("res://scripts/kiln.gd")
const EYE := Vector3(9.55,10.6,8.72)

func run():
	var mesh := Gear.model(ID)
	if not mesh or ID not in preload("res://scripts/furnishings.gd").IDS:
		push_error("Bloomery must provide a placeable model")
		quit(1)
		return
	assert(mesh != Gear.model(505) and mesh.get_surface_count() == 1)
	w.streaming = false
	w._save_base = "user://bloomery_%s" % Time.get_ticks_usec()
	w.rd = preload("res://tests/mesher_test.gd")._blank_rd()
	WorldRoot.set_ray_world(w.rd)
	root.add_child(w)
	var inv := PlayerInventory.new()
	inv.save_path_override = w._seed_save_dir().path_join("player_save.json")
	w.add_child(inv)
	w._inventory = inv
	w._inv_loaded = true
	inv.ensure_ready()
	inv.set_creative(false)
	var live := preload("res://scripts/living_world.gd").new()
	w._living = live
	w.add_child(live)
	live.set_physics_process(false)
	live.set_process(false)
	var d := live.decor
	var key := str(Cell)
	WorldGen.set_block(w.rd,8,8,6,Blocks.Id.STONE)
	var cam := Camera3D.new()
	cam.position = EYE
	cam.fov = 45
	w.add_child(cam)
	cam.look_at(Vector3(8.5,9.77,6.5))
	var arm := ArmView.new()
	cam.add_child(arm)
	arm.setup()
	inv.add(ID)
	inv.select_item(ID)
	arm.set_held_item(ID)
	assert(arm._held.visible and arm._held.get_child(0).mesh == mesh)
	arm.hide()
	await physics_frame
	WorldGen.set_block(w.rd,8,10,6,Blocks.Id.STONE)
	assert(not d.preview(ID,Cell,Vector3.FORWARD,EYE) and d.ghost.visible)
	assert(not d.place(ID,Cell,Vector3.FORWARD,EYE) and inv.has(ID))
	WorldGen.set_block(w.rd,8,10,6,Blocks.Id.AIR)
	d.turns = 1
	assert(d.preview(ID,Cell,Vector3.FORWARD,EYE))
	assert(d.ghost.mesh == mesh and d.ghost.get_child_count() == 0)
	d.turns = 0
	assert(d.preview(ID,Cell,Vector3.FORWARD,EYE))
	assert(d.place(ID,Cell,Vector3.FORWARD,EYE) and not inv.has(ID))
	var piece: MeshInstance3D = d.pieces[key]
	assert(piece.transform == d.ghost.transform and piece.mesh == mesh)
	assert(d.target(cam) == key and not piece.find_children("*","StaticBody3D",true,false).is_empty())
	inv.add(Blocks.Id.IRON_ORE)
	assert(Kiln.start(live,key,Blocks.Id.IRON_ORE,301) != "")
	live.tick_furnaces(.1)
	assert(not piece.has_node("FurnaceFX"))
	if "--capture" in OS.get_cmdline_user_args():
		_studio(cam)
		await _capture("cold")
		cam.fov = 75 # Default first-person projection, not the close-up lens.
		arm.show()
		await _capture("held")
		arm.hide()
		cam.fov = 45
	inv.add(301)
	assert(Kiln.start(live,key,Blocks.Id.IRON_ORE,301) == "")
	live.tick_furnaces(.1)
	assert(piece.has_node("FurnaceFX/Glow") and not d.take(key))
	d.stream(Vector3(200,0,0))
	await process_frame
	d.stream(EYE)
	live.tick_furnaces(.1)
	piece = d.pieces[key]
	assert(piece.mesh == mesh and piece.has_node("FurnaceFX/Smoke"))
	assert(is_equal_approx(piece.get_node("FurnaceFX/Smoke").position.y,mesh.get_aabb().end.y))
	if "--capture" in OS.get_cmdline_user_args(): await _capture("hot")
	live.tick_furnaces(100)
	assert(not piece.has_node("FurnaceFX") and not d.take(key))
	assert(Kiln.claim(live,key) == "" and inv.has(302))
	assert(d.take(key) and inv.has(ID) and not d.records.has(key))
	for path in [live.path,inv.save_path_override,w._seed_save_dir(),w._save_base]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	w.free()
	print("BLOOMERY_MODEL_OK")
	quit()

func _studio(cam: Camera3D) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("34303a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("deddf5")
	env.ambient_light_energy = .52
	cam.environment = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48,-28,0)
	sun.shadow_enabled = true
	sun.light_energy = 1.65
	w.add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = preload("res://scripts/block_model.gd").cube(Blocks.Id.STONE)
	floor_mesh.position = Vector3(Cell)+Vector3(.5,-.5,.5)
	w.add_child(floor_mesh)

func _capture(label: String) -> void:
	await create_timer(.75).timeout
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path("user://bloomery_"+label+".png")
	assert(root.get_texture().get_image().save_png(path) == OK)
	print(path)
