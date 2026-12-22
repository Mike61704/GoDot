extends SceneTree
## Run windowed to compare an existing travel item, Bone and the fitted miniature.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	root.size = Vector2i(640,360)
	var cam := Camera3D.new()
	root.add_child(cam)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = .72
	cam.environment = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48,-38,0)
	root.add_child(sun)
	var av := ArmView.new()
	av.setup()
	cam.add_child(av)
	var inv := PlayerInventory.new()
	root.add_child(inv)
	inv.ensure_ready()
	var ids := [640,312,644]
	for id in ids: inv.add(id)
	var hud := GameHUD.new()
	root.add_child(hud)
	hud.attach_inventory(inv)
	inv.set_creative(true)
	assert(644 in hud._groups.Armor and 312 in hud._groups.Supplies)
	hud._browse("wolf")
	assert(hud._visible_ids().has(312) and hud._visible_ids().has(644))
	inv.set_creative(false)
	var sheet := Image.create(1280,720,false,Image.FORMAT_RGB8)
	ids.append(644)
	for i in ids.size():
		inv.select_item(ids[i])
		av.set_held_item(ids[i])
		env.background_color = Color("354451" if i == 3 else "acc9dc")
		if ids[i] == 644:
			var model := preload("res://scripts/frontier_assets.gd").model(644)
			assert(model != null and av._held.get_child(0).mesh == model)
			var drop := ItemDrop.new()
			drop.setup(644,1,Vector3.ZERO)
			assert(drop._mesh.get_child(0).mesh == model)
			drop.free()
		if DisplayServer.get_name() == "headless": continue
		for frame in 6:
			av.tick_swing(1.0/60,0,false)
			await RenderingServer.frame_post_draw
		var view := root.get_texture().get_image()
		view.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(view,Rect2i(0,0,640,360),Vector2i(i%2*640,(i>>1)*360))
	if DisplayServer.get_name() != "headless":
		assert(sheet.save_png("user://travel_held513.png") == OK)
		print(ProjectSettings.globalize_path("user://travel_held513.png"))
	print("TRAVEL_HELD_OK")
	quit()
