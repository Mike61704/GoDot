extends "res://tests/furnace_panel_test.gd"

class Workshop:
	var world := {"_inventory": PlayerInventory.new()}
	var decor := preload("res://scripts/furnishings.gd").new()
	var field: Node
	func save(): pass

func run():
	var live := Workshop.new()
	var inv: PlayerInventory = live.world._inventory
	root.add_child(inv)
	inv.ensure_ready()
	var player = preload("res://scripts/player.gd").new()
	var camera := Camera3D.new()
	camera.name = "Camera3D"
	player.add_child(camera)
	root.add_child(player)
	player.set_physics_process(false)
	player.resume_capture()
	var hud := GameHUD.new()
	root.add_child(hud)
	hud.player = player
	hud.attach_inventory(inv)
	live.world.hud = hud
	live.world.player = player
	root.add_child(live.decor)
	var piece := MeshInstance3D.new()
	piece.mesh = BoxMesh.new()
	piece.position = camera.global_position + Vector3.FORWARD * 2
	piece.hide()
	live.decor.add_child(piece)
	live.decor.pieces.a = piece
	live.decor.records.a = [505,0,0,-2,0]
	assert(live.decor.target(camera) == "a")
	inv.add(352, 70)
	inv.add(300, 100)
	await process_frame
	hud.open_furnace(live, "a")
	await process_frame
	var panel = hud._furnace
	var audio = preload("res://scripts/play_audio.gd")
	set_meta("audio_probe",true)
	for choice in ["Ingredient352","Fuel300"]:
		audio.deadlines.erase("ui.select")
		click(panel.card.get_node(choice))
		assert(audio.deadlines.has("ui.select"),choice)
	audio.deadlines.erase("ui.select")
	await capture("furnace")
	assert(panel.card.has_node("Max"), "No way to price a full batch")
	click(panel.card.get_node("Max"))
	assert(panel.count == 64 and "64" in panel.price.text)
	click(panel.card.get_node("Minus"))
	assert(panel.count == 63)
	click(panel.card.get_node("One"))
	click(panel.card.get_node("Plus"))
	assert(panel.count == 2)
	assert(not audio.deadlines.has("ui.select"),"Quantity controls should be silent")
	remove_meta("audio_probe")
	await create_timer(0.5).timeout
	player.position.x += 8
	click(panel.action)
	assert(inv.kilns.is_empty() and inv.count_of(352) == 70, "Moved out of reach before lighting")
	assert(hud._furnace == null and player.captured())
	player.position.x -= 8
	await process_frame
	hud.open_furnace(live,"a")
	await process_frame
	panel = hud._furnace
	click(panel.card.get_node("Max"))
	click(panel.action)
	assert(inv.count_of(352) == 6 and inv.count_of(300) == 36)
	Kiln.tick(live, 512.0)
	await process_frame
	await process_frame
	click(panel.action)
	assert(inv.count_of(353) == 64 and inv.kilns.is_empty())
	live.decor.records.a[0] = 637
	await process_frame
	await process_frame
	assert(not player.inventory_open and hud._station == null, "Stale station remains open")
	inv.add(Blocks.Id.IRON_ORE, 5)
	inv.add(307, 64)
	inv.add(638, 9)
	inv.add(Blocks.Id.COAL_ORE, 16)
	var homes = preload("res://scripts/homestead.gd")
	homes.hint(live,"a",true)
	await process_frame
	panel = hud._furnace
	assert(not player.captured() and player.inventory_open and not hud._hot_root.visible)
	assert(panel.station_name == "Bloomery" and not panel.card.has_node("Ingredient352"))
	assert(not panel.card.has_node("Fuel%d" % Blocks.Id.LOG))
	var mined := "Ingredient%d" % Blocks.Id.IRON_ORE
	assert("Mined" in panel.card.get_node(mined).text and "Loose" in panel.card.get_node("Ingredient307").text)
	for pair in [[Blocks.Id.GOLD_ORE,303],[308,303],[638,309],[302,310],[307,302]]:
		click(panel.card.get_node("Ingredient%d" % pair[0]))
		assert(panel.result.text == Items.item_name(pair[1]).capitalize())
	click(panel.card.get_node("Fuel%d" % Blocks.Id.COAL_ORE))
	click(panel.card.get_node("Max"))
	assert(panel.count == 64 and "16 Coal Ore" in panel.price.text)
	await capture("bloomery")
	for button: Button in panel.choices:
		var font := button.get_theme_font("font")
		var px := button.get_theme_font_size("font_size")
		var width := font.get_string_size(button.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
		assert(button.size.x - width >= 44, "No space for the icon: " + button.text)
	assert("Mined" in panel.card.get_node("Ingredient638").text)
	click(panel.card.get_node(mined))
	click(panel.card.get_node("Fuel300"))
	click(panel.card.get_node("Max"))
	assert(panel.price.text == "5 Iron Ore  +  2 Coal" and panel.result.text == "Iron Ingot ×5")
	click(panel.action)
	assert(inv.count_of(300) == 34 and not inv.has(Blocks.Id.IRON_ORE) and inv.has(307,64))
	key(KEY_ESCAPE)
	assert(player.captured() and hud._station == null)
	await process_frame
	Kiln.tick(live, 5.0)
	homes.hint(live,"a",true)
	await process_frame
	panel = hud._furnace
	assert(panel.count == 5 and panel.burning and is_equal_approx(panel.progress.value,0.5))
	click(panel.card.get_node("Minus"))
	assert(panel.count == 5)
	await capture("burn")
	Kiln.tick(live, 5.0)
	await process_frame
	await process_frame
	assert(panel.action.text == "Claim Iron Ingot ×5")
	player.position.x += 8
	click(panel.action)
	assert(inv.kilns.has("a") and not inv.has(302) and player.captured())
	player.position.x -= 8
	await process_frame
	homes.hint(live,"a",true)
	await process_frame
	panel = hud._furnace
	click(panel.action)
	assert(inv.count_of(302) == 5 and inv.kilns.is_empty())
	click(panel.card.get_node("Ingredient302"))
	click(panel.card.get_node("Fuel300"))
	click(panel.card.get_node("Max"))
	assert(panel.count == 5 and "5 Coal" in panel.price.text and "Steel" in panel.result.text)
	await capture("steel")
	live.decor.records.a = live.decor.records.a.duplicate()
	click(panel.action)
	assert(inv.kilns.is_empty() and player.captured() and hud._hot_root.visible)
	await process_frame
	hud.open_furnace(live,"missing")
	await process_frame
	await process_frame
	assert(hud._station == null and player.captured())
	# A station replacement on disk must not present a different recipe's output.
	assert(Kiln.start(live,"a",302,300,5).is_empty())
	live.decor.records.a[0] = 505
	hud.open_furnace(live,"a")
	await process_frame
	await process_frame
	assert(hud._station == null and inv.kilns.has("a") and player.captured())
	print("BLOOMERY_PANEL_OK")
	quit()
