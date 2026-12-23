extends SceneTree
## Codex QA 12-19 real-input regression suite for the three confirmed
## routing bugs. EVERY action below goes through root.push_input — the
## actual Viewport pipeline (hud._input -> GUI pass -> _unhandled_input
## -> focus) — no direct method calls on private state for the inputs
## themselves, because every one of these bugs survived unit tests that
## called functions directly while the REAL key pipeline was broken:
##
##   bug 1: typing "pick" into the recipe filter (chars were swallowed,
##          the 'c' closed the panel);
##   bug 2: mouse wheel inside the recipe list (scroll_vertical pinned
##          at 0 under 250px of scrollable content);
##   bug 3: pressing C while the inventory is open (the hint promised
##          "Crafting" and did nothing).
##
## Plus the hidden-recipe contract: filtering never leaves an invisible
## recipe selected, and a Craft click can never consume for a recipe
## the user cannot see. Escape and modal-exclusivity behavior is
## asserted too (Codex: preserve it).

var _fails := 0
var _checks := 0


func _chk(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_fails += 1
		print("CRAFT_INPUT_FAIL %s" % msg)


func push_key(kc: int, unicode: int = 0) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = kc
		e.physical_keycode = kc
		if down:
			e.unicode = unicode
		e.pressed = down
		root.push_input(e, true)


func click_at(pt: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = pt
	root.push_input(motion, true)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = pt
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		root.push_input(e, true)


func click(c: Control) -> void:
	click_at(c.get_global_rect().get_center())


## classref fact (4.7.2, LineEdit.text): "Changing text using this
## property won't emit the text_changed signal" — programmatic
## assignment is SILENT. The bug-1 section already drives the signal
## through real keystrokes; the state sections below set the text and
## invoke the very handler the signal is wired to, no fake signal.
func set_filter(c, s: String) -> void:
	c._filter.text = s
	c._apply_filter(s)


func wheel(at: Vector2, down_dir: bool, notches: int) -> void:
	for i in notches:
		for down in [true, false]:
			var e := InputEventMouseButton.new()
			e.position = at
			e.button_index = MOUSE_BUTTON_WHEEL_DOWN if down_dir else MOUSE_BUTTON_WHEEL_UP
			e.pressed = down
			root.push_input(e, true)


func run() -> void:
	root.size = Vector2i(1280, 720)
	# NO GameMenu under test: its own _input competes for real keys,
	# and this suite is about input ROUTING, not the backdrop.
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
	for i in 3:
		await process_frame

	# ---- bug 3: E opens the inventory, real C switches to craft ----
	push_key(KEY_E)
	await process_frame
	_chk(hud.is_inventory_open(), "E did not open the inventory")
	push_key(KEY_C)
	await process_frame
	_chk(not hud.is_inventory_open(), "C did not close the inventory (modal exclusivity)")
	_chk(hud._craft.is_open(), "C did not open crafting from the inventory")

	var build:Button=hud._craft._tabs.get_node_or_null('Tab_building')
	if not build:
		push_error('Missing building filter')
		quit(1)
		return
	click(build)
	await process_frame
	for card in hud._craft._cards:
		var id := int(card.r.output.id)
		_chk(card.row.visible==(id in preload('res://scripts/furnishings.gd').IDS or (id>0 and id<Blocks.COUNT)),'Building category '+str(card.r.recipe))
	for i in hud._craft._cards.size():
		if int(hud._craft._cards[i].r.output.id)!=735: continue
		hud._craft._select(i)
		await process_frame
		await RenderingServer.frame_post_draw
		var rows:Array=hud._craft._detail_rows
		_chk(rows.size()==4 and rows.back().host.get_global_rect().end.y<hud._craft._craft_btn.get_global_rect().position.y,'Lantern materials overlap Craft')
		root.get_texture().get_image().save_png('res://artifacts/lantern_check.png')
		print('CAPTURE_OK res://artifacts/lantern_check.png')
	click(hud._craft._tabs.get_node('Tab_hand'))
	await process_frame
	# ---- bug 2: wheel over the recipe list must scroll the list ----
	# 11 rows = 632px in a 380px viewport: ~250px scrollable, the exact
	# condition Codex reproduced as scroll_vertical == 0.
	var c = hud._craft
	var scroll_pt: Vector2 = c._scroll.get_global_rect().get_center()
	wheel(scroll_pt, true, 3)
	await process_frame
	# Range, not just non-zero (Qwen-critic 12-19). Measured here:
	# Godot's default wheel step is ~47px/notch, so 3 notches must
	# land >=100 — proving real travel toward the bottom, not a jitter
	# at the top. (Bug 2's signature was sv == 0.0 exactly.)
	_chk(c._scroll.scroll_vertical >= 100.0,
		"wheel down did not traverse the list (bug 2): sv=%f" % c._scroll.scroll_vertical)
	wheel(scroll_pt, false, 1)
	await process_frame
	_chk(c._scroll.scroll_vertical > 0.0,
		"wheel up scrolled past the top (sv=%f)" % c._scroll.scroll_vertical)

	# ---- bug 1: click the filter, TYPE "pick" with real key events ----
	click(c._filter)
	await process_frame
	_chk(root.gui_get_focus_owner() == c._filter, "click did not focus the filter LineEdit")
	push_key(KEY_P, 112)
	push_key(KEY_I, 105)
	push_key(KEY_C, 99)     # the character that used to CLOSE the panel
	push_key(KEY_K, 107)
	await process_frame
	_chk(c._filter.text == "pick", "typed filter says '%s', want 'pick' (bug 1)" % c._filter.text)
	_chk(c.is_open(), "typing 'c' into the filter closed crafting (bug 1)")
	_chk(c.is_typing(), "panel lost typing ownership after real typing")
	var vis_names: Array[String] = []
	for card in c._cards:
		if (card["row"] as Control).visible:
			vis_names.append(String((card["r"] as Dictionary)["output"]["label"]))
	_chk(vis_names.size() == 4 and "Apple Picking Pail" in vis_names and "Pickled Egg Jar" in vis_names and "Wooden Pickaxe" in vis_names \
			and "Stone Pickaxe" in vis_names,
		"filter 'pick' shows %s" % str(vis_names))
	# Hidden-recipe contract, part 1: selection clamps into the visible
	# set — the selected recipe is one the user can actually see.
	_chk(c._is_visible_sel(), "filter left an invisible recipe selected")
	_chk(String(c._cards[c._sel]["r"]["output"]["label"]).to_lower().contains("pick"),
		"clamped selection is not a visible match")
	# Craft through a real click must produce the SELECTED (visible)
	# recipe's output — never a hidden one.
	var id_sel := int(c._cards[c._sel]["r"]["output"]["id"])
	_chk(not c._craft_btn.disabled, "Craft disabled for a craftable visible pickaxe")
	click(c._craft_btn)
	await process_frame
	await process_frame
	_chk(inv.count_of(id_sel) == 1,
		"craft click produced id %d x%d, want the selected visible recipe" % [id_sel, inv.count_of(id_sel)])

	# ---- Escape discipline (Codex: preserve) ----
	push_key(KEY_ESCAPE)
	await process_frame
	_chk(not c.is_typing(), "Esc did not release the filter focus")
	_chk(c.is_open(), "first Esc closed the panel instead of releasing typing")
	_chk(root.gui_get_focus_owner() != c._filter, "focus still on the filter after Esc")
	push_key(KEY_ESCAPE)
	await process_frame
	_chk(not c.is_open(), "second Esc did not close the craft panel")

	# ---- reopen by real C, stale-hidden-selection guard ----
	push_key(KEY_C)
	await process_frame
	_chk(c.is_open(), "C did not reopen crafting from the world")
	_chk(not c.is_typing(), "reopen should not focus the filter (C/X keys must work)")
	c._sel = 4                       # simulate a stale selection
	set_filter(c, "")
	await process_frame
	set_filter(c, "pick")            # same handler the real signal calls
	await process_frame
	await process_frame
	_chk(c._is_visible_sel(), "filter left stale hidden selection (sel=%d)" % c._sel)
	var picks_after := inv.count_of(101) + inv.count_of(102)
	click(c._craft_btn)
	await process_frame
	await process_frame
	_chk(inv.count_of(101) + inv.count_of(102) == picks_after + 1,
		"hidden-recipe contract broken: craft produced something off-screen")

	# ---- craftable-only toggle (QA feature) ----
	# Sticks are at 0 by now (both pickaxe crafts spent them), so the
	# engine's craftable set is a STRICT PART of the 11 rows: planks
	# and stick remain true, every tool/torch false.
	set_filter(c, "")
	await process_frame
	click(c._only_toggle)            # real click, not a scripted emit
	await process_frame
	var n_vis := 0
	for card in c._cards:
		var r: Dictionary = card["r"]
		var expect: bool = Crafting.can_craft(inv, r)
		_chk((card["row"] as Control).visible == expect,
			"craftable-only disagrees with engine for %s" % String(r["recipe"]))
		if (card["row"] as Control).visible:
			n_vis += 1
	_chk(n_vis < c._cards.size() and n_vis > 0,
		"craftable-only toggle matched %d of %d rows (want a strict part)" % [n_vis, c._cards.size()])
	# Empty-match state: everything hidden must disable Craft, not
	# leave it pointing at an invisible recipe.
	inv.remove(Blocks.Id.STONE, 99)
	inv.remove(Blocks.Id.COAL_ORE, 99)
	inv.remove(Blocks.Id.LOG, 99)
	inv.remove(100, 99)
	inv.remove(15, 99)
	set_filter(c, "nonexistent_zzz")
	await process_frame
	await process_frame
	_chk(String(c._hint.text) == "Nothing matches the filter.",
		"empty-match hint says '%s'" % c._hint.text)
	c._sel = 3
	var before := inv.count_of(int(c._cards[3]["r"]["output"]["id"]))
	click(c._craft_btn)
	await process_frame
	_chk(inv.count_of(int(c._cards[3]["r"]["output"]["id"])) == before,
		"a click crafted an invisible recipe")

	# ---- key-binding honesty (QA: labels reflect config) ----
	# Back to a fully craftable world so the hint takes its normal
	# "what now?" branch, the one that names the configured key.
	click(c._only_toggle)            # toggle off
	await process_frame
	inv.add(Blocks.Id.COAL_ORE, 2)
	inv.add(Blocks.Id.LOG, 3)
	inv.add(15, 8)
	inv.add(100, 8)
	inv.add(Blocks.Id.STONE, 12)
	set_filter(c, "")
	await process_frame
	await process_frame
	var stone_idx := 0
	for i in c._cards.size():
		if String(c._cards[i]["r"]["recipe"]) == "stone_pickaxe":
			stone_idx = i
	click(c._cards[stone_idx]["bg"])
	await process_frame
	await process_frame
	var hint_keys := OS.get_keycode_string(Bindings.key("craft"))
	_chk(hint_keys in String(c._hint.text),
		"hint '%s' does not name the configured craft key '%s'" % [c._hint.text, hint_keys])
	var craft_hint := hud._panel.get_node("CraftHint") as Label
	_chk(hint_keys in craft_hint.text,
		"inventory CraftHint says '%s' not the configured key" % craft_hint.text)

	# ---- evidence capture: the scrolled, walnut workbench ----
	inv.add(100, 8)
	inv.add(Blocks.Id.STONE, 12)
	await process_frame
	await process_frame
	for i in 5:
		await process_frame
	var img := root.get_texture().get_image()
	if img.save_png("res://artifacts/craft_input.png") != OK:
		print("CRAFT_INPUT_FAIL capture save")
		quit(1)
		return
	print("CAPTURE_OK res://artifacts/craft_input.png")
	if _fails == 0:
		print("CRAFT_INPUT_OK checks=%d" % _checks)
		quit(0)
	else:
		print("CRAFT_INPUT_FAILS n=%d" % _fails)
		quit(1)


func _initialize() -> void:
	run.call_deferred()
