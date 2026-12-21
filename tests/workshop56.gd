extends "res://tests/craft_menu522.gd"

class Session:
	var world: WorldRoot
	var decor := preload("res://scripts/furnishings.gd").new()

func run() -> void:
	var groups := preload("res://scripts/craft_groups.gd")
	var rows := {}
	for r in groups.ordered():
		var id := int(r.output.id)
		assert(not rows.has(id), str(id))
		rows[id] = r
	if not rows.has(205):
		print("WORKSHOP_FAIL Bow missing from menu")
		quit(1)
		return
	var inv := PlayerInventory.new()
	root.add_child(inv)
	inv.ensure_ready()
	inv.set_creative(false)
	var empty_pack := inv.snapshot_slots()
	for cost in rows[205].inputs:
		inv.add(cost.id, cost.count)
	var before := inv.snapshot_slots()
	assert(Crafting.craft(inv, rows[205]) == "REFUSED_STATION")
	assert(before == inv.snapshot_slots())
	var malformed: Dictionary = rows[205].duplicate(true)
	malformed.erase("requires")
	assert(not Crafting.can_craft(inv, malformed), "Missing station metadata must fail closed")
	print("WORKSHOP_LOCK_OK")
	var world := WorldRoot.new()
	world._inventory = inv
	world.player = CharacterBody3D.new()
	root.add_child(world.player)
	var cam := Camera3D.new()
	cam.name = "Camera3D"
	world.player.add_child(cam)
	var live := Session.new()
	live.world = world
	world._living = live
	var decor := live.decor
	root.add_child(decor)
	var station_x := {504:0, 506:8, 610:16, 616:24}
	decor.setup(world, {"furniture":{"table":[504,0,0,-2,0], "forge":[506,8,0,-2,0],
		"market":[610,16,0,-2,0], "well":[616,24,0,-2,0]}})
	for station in decor.records:
		decor.mount(station)
	cam.position.y = 0.4
	assert(Crafting.can_craft(inv, rows[205], world))
	var wall := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	collider.shape = BoxShape3D.new()
	wall.add_child(collider)
	wall.position.z = -0.8
	root.add_child(wall)
	await physics_frame
	await physics_frame
	assert(not Crafting.can_craft(inv, rows[205], world), "Through wall")
	wall.free()
	await physics_frame
	var hud := GameHUD.new()
	root.add_child(hud)
	hud.attach_inventory(inv)
	hud.world = world
	world.hud = hud
	var panel := hud._craft
	world.player.position.x = 8
	key(KEY_C)
	await process_frame
	panel._filter.text = "bow"
	panel._apply_filter("bow")
	assert(205 in visible_ids(panel), "Bow hidden")
	assert(panel._craft_btn.disabled and "Crafting Table" in panel._hint.text)
	key(KEY_ESCAPE)
	world.player.position.x = 0
	preload("res://scripts/homestead.gd").hint(live, "table", true)
	await process_frame
	assert(panel.is_open() and 205 in visible_ids(panel))
	panel._filter.text = "bow"
	panel._apply_filter("bow")
	assert(not panel._craft_btn.disabled and int(panel._cards[panel._sel].r.output.id) == 205)
	world.player.position.z = 9
	click(panel._craft_btn)
	assert(inv.snapshot_slots() == before and panel._craft_btn.disabled)
	world.player.position.z = 0
	panel._apply_filter("bow")
	click(panel._craft_btn)
	assert(inv.has(205) and not inv.has(311))
	print("WORKSHOP_UI_OK")
	var missing := []
	for id in Items.catalog_ids():
		if not rows.has(id): missing.append(id)
	if missing:
		print("WORKSHOP_MISSING ", missing)
		world.free()
		quit(1)
		return
	var counts := {}
	var reachable := {}
	var kiln := preload("res://scripts/kiln.gd")
	for id in rows:
		var r: Dictionary = rows[id]
		counts[r.station] = counts.get(r.station, 0) + 1
		if r.has("source"):
			assert(not r.source.is_empty() and not Crafting.can_craft(inv, r, world))
			assert(Crafting.craft(inv, r, world) != "CRAFTED")
			if r.station in ["gather", "trade", "hunt"]: reachable[id] = true
			continue
		assert(Recipes.error_for(r) == "", str(id))
		if not r.has("requires"): continue
		inv.restore_slots(empty_pack)
		for cost in r.inputs: inv.add(cost.id, cost.count)
		world.player.position.x = 8 if r.requires == 504 else 0
		var packed := inv.snapshot_slots()
		assert(Crafting.craft(inv, r, world) == "REFUSED_STATION" and packed == inv.snapshot_slots())
		world.player.position.x = station_x[r.requires]
		var prior := inv.count_of(id)
		var remaining := {}
		for cost in r.inputs:
			assert(cost.count > 0 and cost.id != id)
			remaining[cost.id] = inv.count_of(cost.id) - cost.count
		assert(Crafting.craft(inv, r, world) == "CRAFTED", str(id))
		assert(inv.count_of(id) == prior + r.output.count)
		for mat in remaining: assert(inv.count_of(mat) == remaining[mat], str(id))
		var paid := inv.snapshot_slots()
		assert(Crafting.craft(inv, r, world) == "REFUSED_INPUT" and paid == inv.snapshot_slots(), str(id))
	for id in kiln.PRODUCTS.values(): assert(rows[id].station == "kiln")
	assert(rows[206].output.count >= 4 and rows[506].station == "hand")
	for id in [580,581]:
		assert(rows[id].inputs.size() >= 3 and rows[id].requires == 504)
		assert(rows[id].inputs.any(func(cost): return cost.id == 304 and cost.count >= 3))
	# Fixed point from external supplies, not fabricated inventory. Count a kiln output
	# only after its input, separate fuel and the first furnace are available.
	var last := -1
	while last != reachable.size():
		last = reachable.size()
		for ingredient in kiln.PRODUCTS:
			if reachable.has_all([505, Blocks.Id.LOG, ingredient]): reachable[kiln.PRODUCTS[ingredient]] = true
		for id in rows:
			var r: Dictionary = rows[id]
			if r.has("source") or (r.has("requires") and not reachable.has(r.requires)): continue
			var ok := true
			for cost in r.inputs:
				var options: Array = cost.get("any_of", [cost])
				if not options.any(func(o): return reachable.has(int(o.id))): ok = false
			if ok: reachable[id] = true
	for id in rows:
		if not reachable.has(id): missing.append(Items.item_name(id))
	if missing:
		print("WORKSHOP_SURVIVAL_UNREACHABLE ", missing)
		hud.world = null
		world.free()
		quit(1)
		return
	print("WORKSHOP_COVERAGE ", rows.size(), " reachable=", reachable.size(), " ", counts)
	click(panel._tabs.get_node("Tab_all"))
	world.player.position.x = 8
	panel._filter.text = "ice moon"
	panel._apply_filter("ice moon")
	assert(panel._craft_btn.disabled and "Ice" in panel._guide.text)
	if OS.has_environment("WORKSHOP_VIEW"):
		for size in [Vector2i(577,360), Vector2i(1280,720), Vector2i(1920,1080)]:
			root.size = size
			for i in 5: await process_frame
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			assert(image.get_size() == size)
			var path := OS.get_environment("WORKSHOP_VIEW").path_join("moon_%d.png" % size.x)
			assert(image.save_png(path) == OK)
			print("CAPTURE_OK ", path)
	click(panel._tabs.get_node("Tab_sources"))
	panel._filter.text = "glass"
	panel._apply_filter("glass")
	assert(panel._craft_btn.disabled and "fuel" in panel._guide.text)
	print("WORKSHOP56_OK")
	hud.world = null
	world.free()
	await create_timer(0.3).timeout
	quit()
