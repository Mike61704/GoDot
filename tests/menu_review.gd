extends SceneTree

var _fails := 0

func _chk(cond: bool, msg: String) -> void:
	if not cond:
		_fails += 1
		print("MENU_LAYOUT_FAIL %s" % msg)

## Deterministic layout guards, same rules as craft_review._walk (Mike
## 12-19 x2: one pretty screenshot is not vetting; column collapse and
## panel overflow are MATH facts). Walks every visible Control under
## `c`: Labels/Buttons must have the width their text needs, children
## must stay inside their parent (ScrollContainer viewports exempt).
func _fits(ctrl) -> bool:          # Label or Button; untyped on purpose (Control has no .text)
	var txt: String = ctrl.text
	if txt.is_empty():
		return true
	var f: Font = ctrl.get_theme_font("font")
	var fs: int = ctrl.get_theme_font_size("font_size")
	# measure per LINE: get_string_size on a whole multi-line string
	# returns the one-line width and false-fails wrapped help blocks.
	var wmax := 0.0
	for ln in txt.split("\n"):
		wmax = maxf(wmax, f.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	return wmax <= ctrl.size.x + 0.5


func _escapes(p: Rect2, c: Rect2) -> bool:
	# FAIL only when the child is >1.5px OUTSIDE the parent: grow the
	# PARENT out. 1.5px absorbs container float rounding (theme button
	# rows are 40.8px tall while minimum math truncates to 316), but
	# Mike's real defects were columns at 1px and buttons 100+px past
	# the card — that class can never hide under this tolerance.
	return not p.grow(1.5).encloses(c)

func _walk(c: Control) -> void:
	for ch in c.get_children():
		if not (ch is Control):
			continue
		var k := ch as Control
		if not k.is_visible_in_tree():
			continue
		if k is Label or k is Button:
			_chk(_fits(k), "text overruns its box: '%s' (%s width %.0fpx)"
				% [k.text, k.name, k.size.x])
		if not (c is ScrollContainer) and _escapes(c.get_global_rect(), k.get_global_rect()):
			_chk(false, "%s '%s' escapes parent %s" % [k.get_class(), k.name, c.name])
		_walk(k)

func _initialize() -> void:
	run.call_deferred()

var _walk_root: Control = null

func snap(tag: String) -> void:
	for i in 5: await process_frame
	# audit the EXACT layout the snapshot is about to bake: containers
	# sort children one frame after becoming visible, so walking before
	# the settle sees stale rects (the 12-19 false "escapes parent" wave).
	if _walk_root != null:
		_walk(_walk_root)
		_walk_root = null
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
	m.audio_tab.pressed.emit()
	_walk_root = m.pages
	await snap("audio")
	m.controls_tab.pressed.emit()
	_walk_root = m.pages   # keys page — the 12-18 overflow + 12-19 collapsed-description regressions
	await snap("keys")     # (walked inside snap, after layout settles)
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
	hud._collection.select(2)
	hud._collection.item_selected.emit(2)
	await snap("expansion")
	quit(1 if _fails > 0 else 0)
