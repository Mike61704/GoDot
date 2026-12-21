extends SceneTree
## Run with --resolution 1440x1296 --script res://tests/icon56_audit.gd -- <output stem>
## Without an output stem this also works headless.
func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var hud := GameHUD.new()
	var panel := Control.new()
	root.add_child(panel)
	var ids := Items.catalog_ids()
	var args := OS.get_cmdline_user_args()
	var failures := []
	var rows := []
	var pending := []
	for i in ids.size():
		var id: int = ids[i]
		var tex := hud.icon_for(id)
		if tex == null:
			failures.append(Items.item_name(id))
			continue
		var path := tex.resource_path
		if path.begins_with("res://assets/icons/") and path.ends_with(".png") and tex.get_width() < 64:
			failures.append(path.get_file())
		if id in [311, 312, 313, 634, 635, 636, 730, 731, 732, 733, 734, 735]:
			var replacement := "res://assets/icons/" + path.get_file().get_basename() + ".png"
			if not ResourceLoader.exists(replacement):
				failures.append(replacement)
			elif replacement != path:
				pending.append(id)
		# Thin bow limbs and strings used to disappear under nearest sampling.
		var ranged := path.get_file() in ["bow.png", "crossbow.png"]
		if ranged or id in [562, 563, 574, 575, 576]:
			var sample := tex.get_image()
			sample.resize(35, 35, Image.INTERPOLATE_NEAREST)
			var occupied := 0
			for y in 35:
				for x in 35:
					if sample.get_pixel(x, y).a > 0.5:
						occupied += 1
			if occupied < (230 if ranged else 110):
				failures.append("thin " + path.get_file())
		rows.append([id, Items.item_name(id), path, tex.get_width(), tex.get_height()])
		if not args.is_empty():
			var pos := Vector2(i % 30, floori(i / 30.0)) * 48
			var slot := hud._slot_widget(panel, pos, 48)
			hud._inv_paint_slot(slot, {"id": id, "count": 1}, false)
			if slot.sw.texture != tex:
				failures.append(id)
	if not args.is_empty():
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		if image.save_png(args[0] + ".png") != OK or rows.size() > 30 * floori(image.get_height() / 48.0) or image.get_width() < 1440:
			failures.append("capture")
		var file := FileAccess.open(args[0] + ".json", FileAccess.WRITE)
		file.store_string(JSON.stringify(rows))
	if hud.icon_for(Blocks.Id.LOG).region == hud.icon_for(Blocks.Id.HEWN_OAK).region:
		failures.append("duplicate oak faces")
	failures.append_array(pending)
	hud.free()
	panel.free()
	if not pending.is_empty():
		print("ICON56 pending JSON links: ", pending)
	print("ICON56 rows=", rows.size(), " failures=", failures)
	quit(int(not failures.is_empty()))
