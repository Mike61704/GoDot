extends "res://tests/craft_input.gd"
## Drive the real panel; no direct calls to quantity or purchase handlers.

func run() -> void:
	var inv := PlayerInventory.new()
	root.add_child(inv)
	inv.ensure_ready()
	inv.add(Blocks.Id.LOG, 10)
	var hud := GameHUD.new()
	root.add_child(hud)
	hud.attach_inventory(inv)
	for i in 3: await process_frame
	push_key(KEY_C)
	await process_frame
	var panel: CraftPanel = hud._craft
	set_filter(panel, "oak planks")
	await process_frame
	var maximum := panel._panel.get_node_or_null("BatchMax") as Button
	if not maximum:
		print("CRAFT_BULK_FAIL main crafting window lacks Max")
		quit(1)
		return
	var r: Dictionary = panel._cards[panel._sel].r
	_chk(r.output.id == Blocks.Id.PLANKS, "planks not selected")
	var start := inv.snapshot_slots()
	inv.take_dirty()
	click(panel._panel.get_node("BatchPlus"))
	_chk(panel._detail_rows[0].need == 2, "plus")
	click(panel._panel.get_node("BatchMinus"))
	_chk(panel._detail_rows[0].need == 1, "minus")
	click(maximum)
	await process_frame
	_chk(panel._detail_rows[0].need == 10 and panel._craft_btn.text == "Craft 40", "total cost and yield")
	_check_contrast(panel._craft_btn)
	_chk("10 logs" in panel._guide.text and "40 oak planks" in panel._guide.text, "conversion preview")
	_chk("walls" in panel._benefit.text and panel._panel.get_node("DescriptionCaption").is_visible_in_tree(), "description")
	_chk(inv.snapshot_slots() == start and not inv.take_dirty(), "preview mutated pack")
	if "--proof" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		_chk(root.get_texture().get_image().save_png("user://bulk.png") == OK, "proof")
	click(panel._craft_btn)
	_chk(inv.count_of(Blocks.Id.LOG) == 0 and inv.count_of(Blocks.Id.PLANKS) == 40, "one-click batch")
	_check_contrast(panel._craft_btn)
	_chk("40" in panel._hint.text and panel._detail_rows[0].need == 1, "receipt or reset")
	inv.add(Blocks.Id.LOG, 70)
	set_filter(panel, "oak planks")
	click(panel._panel.get_node("BatchTen"))
	_chk(panel._detail_rows[0].need == 11, "+10")
	set_filter(panel, "sticks")
	set_filter(panel, "oak planks")
	_chk(panel._detail_rows[0].need == 1, "carried batch between recipes")
	click(maximum)
	inv.remove(Blocks.Id.LOG, 1)
	var before := inv.snapshot_slots()
	click(panel._craft_btn)
	_chk(before == inv.snapshot_slots() and panel._hint.text == "Not enough materials", "stale batch partly crafted")
	click(maximum)
	click(panel._craft_btn)
	_chk(inv.count_of(Blocks.Id.PLANKS) == 316, "multi-stack output")
	_check_pack_limits(r)
	await create_timer(0.8).timeout
	print("CRAFT_BULK_OK" if not _fails else "CRAFT_BULK_FAIL", " checks=", _checks, " touch=", panel._touch)
	quit(1 if _fails else 0)


func _check_contrast(button: Button) -> void:
	# Mouse hover after the plank batch must not wash out the next craft's yield.
	for state in ["normal", "hover", "pressed"]:
		var box := button.get_theme_stylebox(state) as StyleBoxFlat
		var ink := button.get_theme_color("font_color" if state == "normal" else "font_%s_color" % state)
		var a := ink.srgb_to_linear().get_luminance()
		var b := box.bg_color.srgb_to_linear().get_luminance()
		_chk((maxf(a, b) + .05) / (minf(a, b) + .05) >= 4.5, "low contrast %s %s" % [state, button.text])


func _check_pack_limits(planks: Dictionary) -> void:
	var bag := PlayerInventory.new()
	bag.ensure_ready()
	bag.add(Blocks.Id.LOG, 2)
	bag.add(Blocks.Id.STONE, Crafting.CAPACITY)
	var start := bag.snapshot_slots()
	_chk(Crafting.max_batches(bag, planks, 0) == 2, "spending both logs frees the only slot")
	_chk(Crafting.craft(bag, planks) == "NO_SPACE" and bag.snapshot_slots() == start, "failed single changed pack")
	_chk(Crafting.craft(bag, planks, null, 2) == "CRAFTED" and bag.count_of(15) == 8, "freed slot unused")
	bag.remove(15, 8)
	bag.add(Blocks.Id.LOG, 20)
	start = bag.snapshot_slots()
	_chk(Crafting.max_batches(bag, planks, 0) == 0, "partial result advertised")
	_chk(Crafting.craft(bag, planks, null, 20) == "NO_SPACE" and bag.snapshot_slots() == start, "partial output charged")
	bag.set_creative(true)
	_chk(Crafting.max_batches(bag, planks, 0) == 0, "Creative still needs room")
	bag.remove(Blocks.Id.STONE, PlayerInventory.MAX_STACK)
	_chk(Crafting.max_batches(bag, planks, 0) == 16 and Crafting.craft(bag, planks, null, 16) == "CRAFTED"
		and bag.count_of(Blocks.Id.LOG) == 20, "Creative paid for batch")
	bag.free()
	bag = PlayerInventory.new()
	bag.ensure_ready()
	bag.add(Blocks.Id.STONE, 5)
	bag.add(Blocks.Id.COBBLESTONE, 1)
	bag.add(100, 4)
	var pick: Dictionary = Recipes.hand_recipes().filter(func(recipe): return recipe.recipe == "stone_pickaxe")[0]
	_chk(Crafting.max_batches(bag, pick, 0) == 2 and Crafting.craft(bag, pick, null, 2) == "CRAFTED"
		and bag.count_of(102) == 2 and bag.count_of(100) == 0, "mixed stone payment")
	bag.free()
