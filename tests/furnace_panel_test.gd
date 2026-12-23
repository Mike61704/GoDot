extends SceneTree

const Kiln = preload("res://scripts/kiln.gd")

class Hearth:
	var world := {"_inventory": PlayerInventory.new()}
	var decor := {"records": {"a": [505,1,2,3,0]}}
	var field: Node
	func save(): pass
	func say(_text): pass

func _initialize():
	run.call_deferred()

func key(code: Key):
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event,true)

func click(control: Control):
	var point := control.get_global_transform_with_canvas() * (control.size/2)
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion,true)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event,true)

func capture(stage: String):
	var path := OS.get_environment("FURNACE_VIEW")
	if path.is_empty(): return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(path+"_"+stage+".png") == OK)

func run():
	var live := Hearth.new()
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
	var hud = GameHUD.new()
	root.add_child(hud)
	hud.player = player
	hud.attach_inventory(inv)
	live.world.hud = hud
	await process_frame
	assert(hud.has_method("open_furnace"), "Placed furnace has no HUD interaction")
	preload("res://scripts/homestead.gd").hint(live,"a",true)
	await process_frame
	assert(player.inventory_open and not player.captured() and not hud._hot_root.visible)
	var slot := inv.selected_index()
	var wheel := InputEventMouseButton.new()
	wheel.position = hud._furnace.card.get_global_rect().get_center()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	root.push_input(wheel,true)
	assert(inv.selected_index()==slot)
	key(Bindings.key("craft"))
	key(Bindings.key("inventory"))
	assert(not hud.is_inventory_open() and not hud._craft.is_open())
	key(KEY_ESCAPE)
	assert(not player.inventory_open and player.captured() and hud._hot_root.visible)
	await process_frame
	inv.add(Blocks.Id.LOG)
	hud.open_furnace(live,"a")
	await process_frame
	var panel = hud._furnace
	assert(panel.card.has_node("Action"), "No way to ignite a batch")
	click(panel.card.get_node("Fuel%d" % Blocks.Id.LOG))
	click(panel.card.get_node("Action"))
	assert(inv.count_of(Blocks.Id.LOG)==1 and inv.kilns.is_empty())
	assert("log" in panel.feedback.text.to_lower())
	await capture("short")
	click(panel.card.get_node("Close"))
	assert(player.captured() and not player.inventory_open)
	await process_frame
	inv.add(352,3)
	inv.add(300,4)
	inv.add(Blocks.Id.PLANKS,12)
	inv.set_creative(true)
	hud.open_furnace(live,"a")
	await process_frame
	click(hud._furnace.card.get_node("Action"))
	assert(inv.kilns.is_empty() and "Survival" in hud._furnace.feedback.text)
	key(KEY_ESCAPE)
	await process_frame
	inv.set_creative(false)
	hud.open_furnace(live,"a")
	await process_frame
	panel = hud._furnace
	assert(panel.card.get_node("Ingredient%d" % Blocks.Id.LOG).text.contains("Log"),"Use title case for wood alongside food")
	await capture("idle")
	click(panel.card.get_node("Ingredient352"))
	click(panel.card.get_node("Fuel300"))
	click(panel.card.get_node("Action"))
	assert(inv.count_of(352)==2 and inv.count_of(300)==3)
	key(KEY_ESCAPE)
	await process_frame
	Kiln.tick(live,4.0)
	hud.open_furnace(live,"a")
	await process_frame
	panel = hud._furnace
	assert(panel.action.disabled and "4 s" in panel.action.text,"Missing live countdown")
	assert(is_equal_approx(panel.progress.value,0.5))
	click(panel.card.get_node("Ingredient541"))
	click(panel.action)
	assert(inv.count_of(353)==0 and panel.ingredient==352)
	await capture("fire")
	for frame in 10: await process_frame
	await capture("fire2")
	Kiln.tick(live,5.0)
	await process_frame
	await process_frame
	assert(not panel.action.disabled and "Claim" in panel.action.text)
	await capture("ready")
	inv.add(Blocks.Id.STONE,9999)
	click(panel.action)
	assert("full" in panel.feedback.text and inv.kilns.has("a"))
	inv.remove(Blocks.Id.STONE,inv.count_of(Blocks.Id.STONE))
	click(panel.action)
	assert(inv.count_of(353)==1 and inv.kilns.is_empty())
	assert("Light" in panel.action.text)
	inv.add(Blocks.Id.LOG)
	click(panel.card.get_node("Ingredient%d" % Blocks.Id.LOG))
	click(panel.card.get_node("Fuel%d" % Blocks.Id.LOG))
	click(panel.action)
	assert(not inv.has(Blocks.Id.LOG) and inv.kilns.has("a"))
	Kiln.tick(live,13.0)
	await process_frame
	await process_frame
	inv.add(Blocks.Id.STONE,9999)
	click(panel.action)
	assert(panel.feedback.text == "Inventory full" and inv.kilns.has("a"), "Claim must not check logs already spent")
	inv.remove(Blocks.Id.STONE,inv.count_of(Blocks.Id.STONE))
	click(panel.action)
	assert(inv.count_of(301)==1 and inv.kilns.is_empty())
	inv.add(Blocks.Id.SAND)
	inv.add(313)
	inv.add(Blocks.Id.COBBLESTONE, 1024)
	var products := [[Blocks.Id.SAND, Blocks.Id.GLASS, "Glass"], [313, Blocks.Id.BRICK, "Brick"],
		[Blocks.Id.COBBLESTONE, Blocks.Id.SMOOTH_STONE, "Smooth Stone"]]
	for recipe in products:
		var choice: Button = panel.card.get_node("Ingredient%d" % recipe[0])
		assert(choice.get_rect().end.y < panel.feedback.position.y, "Ingredient overlaps footer")
		assert(choice.get_rect().end.x < panel.card.get_node("Fuel300").position.x, "Ingredient overlaps fuel")
		click(choice)
		assert(panel.result.text == recipe[2], "Expected readable result: " + recipe[2])
		assert(panel.icon.texture != null and panel.icon.texture == hud.icon_for(recipe[1]))
		click(panel.card.get_node("Fuel300"))
		click(panel.action)
		assert(panel.burning and panel.ingredient == recipe[0])
		Kiln.tick(live, 4.0)
		await process_frame
		await process_frame
		assert(not panel.icon.get_rect().intersects(panel.progress.get_rect()), "Output covers burn progress")
		await capture(recipe[2].to_snake_case())
		Kiln.tick(live, 4.0)
		await process_frame
		await process_frame
		assert(panel.action.text == "Claim " + recipe[2])
		click(panel.action)
		assert(inv.count_of(recipe[1]) == 1 and inv.kilns.is_empty())
	key(KEY_ESCAPE)
	print("FURNACE_PANEL_OK")
	quit()
