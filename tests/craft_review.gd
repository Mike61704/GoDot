extends SceneTree
# Issue #31 visual review: the crafting browser over the real menu
# backdrop with a real pack — same harness shape as menu_review's
# ui_inventory shot (Mike's condition: Way B must match the menu design
# Codex built; this capture is the side-by-side proof). Two frames:
#   craft_review.png         stone pickaxe selected, materials present
#   craft_review_denied.png  after REAL clicks the stick supply is
#                            gone: card dims, red "Need" line, and the
#                            hint states why the last click was refused
# Clicks go through root.push_input (accursive), i.e. the actual
# Control pipeline — not direct method calls (ui_test's proven idiom).

var _fails := 0


func _chk(cond: bool, msg: String) -> void:
	if not cond:
		_fails += 1
		print("CRAFT_REVIEW_FAIL %s" % msg)


func _initialize() -> void:
	run.call_deferred()


func snap(path: String) -> void:
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(path) != OK:
		quit(1)
		return
	print("CAPTURE_OK %s" % path)


func click(c: Control) -> void:
	var pt := c.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = pt
	root.push_input(motion, true)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = pt
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		root.push_input(e, true)


func run() -> void:
	root.size = Vector2i(1280, 720)
	var m := GameMenu.new()
	m.freeze_backdrop = true
	root.add_child(m)
	for i in 5:
		await process_frame
	var inv := PlayerInventory.new()
	root.add_child(inv)
	inv.ensure_ready()
	inv.add(Blocks.Id.STONE, 12)
	inv.add(Blocks.Id.COAL_ORE, 2)
	inv.add(Blocks.Id.LOG, 3)
	inv.add(100, 4)          # Sticks
	inv.add(15, 8)           # planks
	var hud := GameHUD.new()
	root.add_child(hud)
	hud.attach_inventory(inv)
	hud._toggle_craft()
	# ScrollContainer lays out rows on its first child-sort pass;
	# clicking before that frame sees all rows stacked at origin (the
	# 12-18 sel=10 flake). Real clicks always come a frame later.
	for i in 5:
		await process_frame
	# Select the stone pickaxe card BY CLICKING its card control — the
	# selection path itself runs through the real input pipeline.
	var idx := 0
	for i in hud._craft._cards.size():
		if String(hud._craft._cards[i]["r"]["recipe"]) == "stone_pickaxe":
			idx = i
	click(hud._craft._cards[idx]["bg"])
	await process_frame
	await process_frame
	_chk(hud._craft._sel == idx, "card click did not select (sel=%d want %d)" % [hud._craft._sel, idx])
	await snap("res://artifacts/craft_review.png")
	# Three real Craft-button clicks: two succeed (6 stone + 4 sticks),
	# the third is refused (sticks gone) and must SAY so.
	for i in 3:
		click(hud._craft._craft_btn)
		await process_frame
		await process_frame
	_chk(inv.count_of(102) == 2, "clicks crafted %d picks, want 2" % inv.count_of(102))
	_chk(String(hud._craft._hint.text) == "Not enough materials",
		"refused click hint says '%s'" % hud._craft._hint.text)
	_chk(hud.held_total() == 0, "craft panel strands a held stack")
	_chk(inv.count_of(Blocks.Id.LOG) == 3 and inv.count_of(15) == 8, "craft touched non-ingredients")
	await snap("res://artifacts/craft_review_denied.png")
	if _fails == 0:
		print("CRAFT_REVIEW_OK")
		quit(0)
	else:
		print("CRAFT_REVIEW_FAILS n=%d" % _fails)
		quit(1)
