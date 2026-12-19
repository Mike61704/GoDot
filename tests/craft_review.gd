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


## Deterministic layout guards (Mike 12-19 x2: one pretty screenshot is
## not vetting; column collapse is a MATH fact the engine can assert).
## 1) every visible Label/Button must have the width its text needs —
##    catches clip_text collapsing a column to ellipsis at ANY window
##    size, not just the one a capture happens to render;
## 2) every visible child must be enclosed by its parent's global rect —
##    catches "buttons floating onto the terrain" forever.
func _fits(c) -> bool:             # Label or Button; untyped on purpose (Control has no .text)
	var txt: String = c.text
	if txt.is_empty():
		return true
	var f: Font = c.get_theme_font("font")
	var fs: int = c.get_theme_font_size("font_size")
	# measure per LINE: get_string_size on a whole multi-line string
	# returns the one-line width and false-fails wrapped help blocks.
	var wmax := 0.0
	for ln in txt.split("\n"):
		wmax = maxf(wmax, f.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	return wmax <= c.size.x + 0.5


func _escapes(p: Rect2, ch: Rect2) -> bool:
	# FAIL only when the child is >1.5px OUTSIDE the parent: grow the
	# PARENT out. 1.5px absorbs container float rounding (theme button
	# rows are 40.8px tall while minimum math truncates), but the real
	# defect class (columns at 1px, buttons 100+px off-card) can never
	# hide under it.
	return not p.grow(1.5).encloses(ch)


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


func snap(path: String, walk: Control = null) -> void:
	for i in 5:
		await process_frame
	if walk != null:
		# audit the exact settled layout the snapshot is about to bake
		_walk(walk)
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
	# Codex QA 12-19 asked for before/after at 577x360, 1280x720 AND
	# 1920x1080. The old harness hard-coded 1280x720 below, which made
	# --resolution a lie: all three "sizes" captured the same forced
	# viewport and were byte-identical. The viewport the panel fits to
	# is now an explicit input (CAPTURE_SIZE env), not a flag the
	# harness ignores.
	var want := OS.get_environment("CAPTURE_SIZE")
	if want == "":
		want = "1280x720"
	var parts := want.split("x")
	root.size = Vector2i(int(parts[0]), int(parts[1]))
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
	# QA: "prominent when usable" must be MEASURED both directions —
	# lit brass for a craftable selection, dead walnut for the torch
	# case asserted later (Qwen-critic 12-19: one negative state alone
	# lets a style regression pass).
	var lit_sb = hud._craft._craft_btn.get_theme_stylebox("normal")
	_chk(lit_sb.bg_color == Color("c9a15a"),
		"craftable Craft button is not lit brass (got %s)" % lit_sb.bg_color)
	# QA #40 round 3: PROPERTY ACCURACY. Every detail-pane line is checked
	# against the shipping engine's own answers for every recipe output.
	# The three misses this section exists to prevent, all from real QA:
	# "Stacks to 1" while the inventory enforces 64; "Mining speed 4.0x"
	# while mining_seconds() delivers ~2.3x; and a Durability line for a
	# feature nothing in gameplay consumes.
	for ci in hud._craft._cards.size():
		var uid := int(hud._craft._cards[ci]["r"]["output"]["id"])
		var joined := " ".join(hud._craft._property_lines(uid))
		_chk(not joined.contains("Durability"),
			"recipe %d shows Durability but no gameplay path consumes it" % ci)
		_chk(joined.contains("Stacks to %d" % PlayerInventory.MAX_STACK),
			"recipe %d stack line is not the enforced cap (line: %s)" % [ci, joined])
		_chk(not joined.contains("Stacks to 1"),
			"recipe %d shows a DECLARED stack size the inventory ignores" % ci)
		if Items.is_item(uid) and not Items.prop(uid, "tool", {}).is_empty():
			var tool: Dictionary = Items.prop(uid, "tool", {})
			var rating := float(tool.get("speed", 1.0))
			var target := String(tool.get("target", "hand"))
			# Mirror the panel's representative-block walk exactly, then
			# assert the label matches the live-computed effective number.
			for b in range(1, Blocks.COUNT):
				if String(Blocks.required_tool(b)) != target:
					continue
				var base := Blocks.break_time(b)
				var t := Items.mining_seconds(b, uid)
				if base > 0.0 and t > 0.0:
					var eff := base / t
					_chk(eff < rating - 0.05,
						"tool %d effective multiplier not below raw rating (%0.2f vs %0.2f): diminishing returns bypassed?" % [uid, eff, rating])
					_chk(joined.contains("(%0.1fx on" % [eff]),
						"tool %d label lacks effective %0.1fx from mining_seconds" % [uid, eff])
				else:
					_chk(joined.contains("Speed rating %0.1fx" % [rating]),
						"tool %d unminable representative must show rating label" % uid)
				break
	await snap("res://artifacts/craft_review.png", hud._craft._panel)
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
	# Codex QA 12-19 hidden-recipe guard: a filter that hides the
	# current selection must clamp it into the visible set, never
	# leave an invisible recipe selected or craftable. classref fact
	# (4.7.2 LineEdit.text): programmatic assignment does NOT emit
	# text_changed, so we set the text AND invoke the signal's own
	# handler — real typing itself is covered by craft_input's bug-1
	# section, which pushes key events.
	hud._craft._filter.text = "torch"
	hud._craft._apply_filter("torch")
	await process_frame
	await process_frame
	_chk(hud._craft._is_visible_sel(), "filter left an invisible recipe selected")
	_chk(String(hud._craft._cards[hud._craft._sel]["r"]["recipe"]) == "torch",
		"filter did not clamp selection onto the visible match")
	# Sticks are gone (the pickaxe clicks spent them), so torch cannot
	# be crafted. New semantics (QA 12-19): short materials = dead
	# brass STYLE but still clickable, and the click must EXPLAIN
	# itself in red. Only no-match/hidden states swallow clicks.
	_chk(not hud._craft._craft_btn.disabled,
		"torch short on materials got the click-swallowing disabled flag")
	var btn_sb = hud._craft._craft_btn.get_theme_stylebox("normal")
	_chk(btn_sb.bg_color == Color("351f0d"),
		"uncraftable Craft button is not in dead-brass style")
	click(hud._craft._craft_btn)
	await process_frame
	await process_frame
	_chk(String(hud._craft._hint.text) == "Not enough materials",
		"uncraftable torch click did not explain itself ('%s')" % hud._craft._hint.text)
	_chk(inv.count_of(116) == 0, "an uncraftable selection still crafted a hidden recipe")
	await snap("res://artifacts/craft_review_filter.png")
	if _fails == 0:
		print("CRAFT_REVIEW_OK")
		quit(0)
	else:
		print("CRAFT_REVIEW_FAILS n=%d" % _fails)
		quit(1)
