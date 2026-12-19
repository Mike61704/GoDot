extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func snap(tag: String) -> void:
	for i in 5: await process_frame
	await RenderingServer.frame_post_draw
	var path := "res://artifacts/ui_"+tag+".png"
	if root.get_texture().get_image().save_png(path) != OK:
		quit(1)
		return
	print("CAPTURE_OK ",path)

func run() -> void:
	var m := GameMenu.new()
	m.freeze_backdrop = true
	root.add_child(m)
	await snap("title")
	m.show_single()
	await snap("worlds")
	m.show_settings()
	await snap("graphics")
	m.controls_tab.pressed.emit()
	await snap("keys")
	m.stage.hide()
	var inv := PlayerInventory.new()
	root.add_child(inv)
	inv.add(Blocks.Id.DIRT,32)
	inv.add(Blocks.Id.LOG,7)
	inv.add(Items.find_entity("torch"),5)
	for id in range(15,26): inv.add(id,18)
	var hud := GameHUD.new()
	root.add_child(hud)
	hud.attach_inventory(inv)
	hud._toggle_inv()
	await snap("inventory")
	hud._close_inv()
	inv.set_creative(true)
	hud._toggle_inv()
	hud._choose_group("Tools")
	await snap("creative")
	quit()
