extends "res://tests/pad_menu.gd"
## Run with an isolated APPDATA; repeat with --rendering-method mobile -- --touch.
var world := WorldRoot.new()
var seen := []

class Witness extends Node:
	var keys: Array
	func _input(event: InputEvent) -> void:
		if event is InputEventKey and event.pressed: keys.append(event.keycode)

func run() -> void:
	if DisplayServer.get_name() == "headless": root.size = Vector2i(1280,720)
	world.show_hud = true
	world.streaming = true
	world.load_radius = 0
	world.world_seed = 1337
	world.save_root = "user://pad_arena_%d" % Time.get_ticks_usec()
	world.mesh_radius_blocks = 48
	root.add_child(world)
	current_scene = world
	var witness := Witness.new()
	witness.process_mode = Node.PROCESS_MODE_ALWAYS
	witness.keys = seen
	root.add_child(witness)
	while world.player_held_by_stream or not world._inv_loaded: await physics_frame
	await settle(50)
	var player := world.player
	var inv := world._inventory
	inv.set_creative(false)
	Input.joy_connection_changed.emit(DEVICE,true)
	var yaw: float = player.view_yaw
	var pitch: float = player.view_pitch
	axis(JOY_AXIS_LEFT_X,.10)
	axis(JOY_AXIS_RIGHT_Y,-.15)
	axis(JOY_AXIS_TRIGGER_RIGHT,.15)
	await settle()
	check(player.view_pitch == pitch and player.touch_move.is_zero_approx() and not world._lmb_held,"idle drift")
	axis(JOY_AXIS_LEFT_Y,-.72)
	axis(JOY_AXIS_RIGHT_X,.7)
	axis(JOY_AXIS_RIGHT_Y,-.45)
	axis(JOY_AXIS_TRIGGER_RIGHT,.9)
	button(JOY_BUTTON_LEFT_STICK,true)
	await settle(5)
	check(player.view_yaw < yaw and player.view_pitch > pitch and player.touch_move.y < -.4 and player.touch_move.y > -.9,"analog walk and aim")
	check(Vector2(player.velocity.x,player.velocity.z).length() > 0 and world._lmb_held and world._swing.is_swinging(),"attack in motion")
	check(Input.is_action_pressed("sprint"),"sprint")
	axis(JOY_AXIS_TRIGGER_RIGHT,.4)
	check(world._lmb_held,"trigger hysteresis")
	button(JOY_BUTTON_A,true)
	await settle()
	check(Input.is_action_pressed("jump") and player.velocity.y > 0,"jump")
	Input.joy_connection_changed.emit(DEVICE,false)
	await settle()
	check(not world._lmb_held and not Input.is_action_pressed("jump") and not Input.is_action_pressed("sprint") and player.touch_move.is_zero_approx(),"disconnect while held")
	yaw = player.view_yaw
	await settle()
	check(player.view_yaw == yaw,"no stale look")
	Input.joy_connection_changed.emit(DEVICE,true)
	axis(JOY_AXIS_TRIGGER_LEFT,.8)
	check(world._rmb_held,"LT goes to world use")
	axis(JOY_AXIS_TRIGGER_LEFT,.1)
	check(not world._rmb_held,"LT released")
	inv.select_slot(0)
	tap(JOY_BUTTON_RIGHT_SHOULDER)
	check(inv.selected_index() == 1,"RB advances once")
	tap(JOY_BUTTON_LEFT_SHOULDER)
	check(inv.selected_index() == 0,"LB goes back")
	var cfg := SettingsStore.current()
	cfg["keys/guard"] = KEY_J
	cfg["keys/interact"] = KEY_U
	cfg["keys/eat"] = KEY_O
	cfg["keys/inventory"] = KEY_I
	Bindings.reconcile(cfg)
	inv.equipped["shield"] = Items.find_entity("round_shield")
	button(JOY_BUTTON_B,true)
	await settle()
	check(world._living.guarding and Input.is_key_pressed(KEY_J),"remapped guard")
	root.focus_exited.emit()
	axis(JOY_AXIS_TRIGGER_RIGHT,.8)
	await settle()
	check(not Input.is_key_pressed(KEY_J) and not world._lmb_held,"blur cancels and blocks")
	root.focus_entered.emit()
	button(JOY_BUTTON_B,false)
	seen.clear()
	tap(JOY_BUTTON_X)
	tap(JOY_BUTTON_RIGHT_STICK)
	tap(JOY_BUTTON_DPAD_DOWN)
	check(seen == [KEY_U,KEY_O,KEY_V],"interact, consume, summon sent once: " + str(seen))
	cfg["keys/summon"] = KEY_H
	Bindings.reconcile(cfg)
	seen.clear()
	tap(JOY_BUTTON_DPAD_DOWN)
	check(seen == [KEY_H],"summon follows remapped key")
	await down_gestures()
	var adapter := root.get_node("GraphicsBoot/PadInput")
	check(adapter.has_method("prompt"), "controller prompt translation")
	if adapter.has_method("prompt"):
		check(adapter.prompt("U   Open   Shift+U   Pick up") == "X   Open   View+X   Pick up", "pickup prompt")
		check(adapter.prompt("RMB   Lasso") == "LT   Lasso", "gear prompt")
		check(adapter.prompt("Use   Lasso") == "LT   Lasso", "touch controller prompt")
		for bind in ["RMB","Use"]:
			check(adapter.prompt("Ash • Follow    %s   Stay" % bind) == "Ash • Follow    LT   Stay", "wolf order: " + bind)
		var message := "Ash bonded • Follow • Use empty hand or Bone for orders"
		check(adapter.prompt(message) == message, "preserve ordinary Use in wolf text")
	seen.clear()
	button(JOY_BUTTON_BACK,true)
	tap(JOY_BUTTON_X)
	button(JOY_BUTTON_BACK,false)
	await settle()
	check(seen == [KEY_SHIFT,KEY_U] and not Input.is_key_pressed(KEY_SHIFT), "pickup combo releases Shift")
	await panels()
	await create_timer(1.5).timeout
	world.queue_free()
	await settle()
	if not failures: print("PAD_GAMEPLAY_OK touch=",SettingsStore.touch_enabled())
	quit(int(failures > 0))

func down_gestures() -> void:
	seen.clear()
	button(JOY_BUTTON_DPAD_DOWN,true)
	check(seen.is_empty(),"Down must not summon before release")
	button(JOY_BUTTON_DPAD_DOWN,false)
	check(seen == [KEY_H],"short Down summons once on release")
	for reason in ["resize", "focus", "disconnect", "pause", "guide"]:
		seen.clear()
		button(JOY_BUTTON_DPAD_DOWN,true)
		match reason:
			"resize": root.size_changed.emit()
			"focus":
				root.focus_exited.emit()
				root.focus_entered.emit()
			"disconnect":
				Input.joy_connection_changed.emit(DEVICE,false)
				Input.joy_connection_changed.emit(DEVICE,true)
			"pause":
				tap(JOY_BUTTON_START)
				await settle()
				tap(JOY_BUTTON_B)
				await settle()
			"guide": tap(JOY_BUTTON_BACK)
		button(JOY_BUTTON_DPAD_DOWN,false)
		check(seen.is_empty(),reason + " cancels Down without summon or Grimoire: " + str(seen))
	# A resize can swallow the release. A fresh press must still work.
	button(JOY_BUTTON_DPAD_DOWN,true)
	root.size_changed.emit()
	tap(JOY_BUTTON_DPAD_DOWN)
	check(seen == [KEY_H],"Down still works after a lost release")
	var cursor := root.get_node("GraphicsBoot/PadInput/Pointer") as Node2D
	for code in [KEY_P, KEY_F6]:
		if code == KEY_F6: SettingsStore.current()["keys/grimoire"] = code
		seen.clear()
		button(JOY_BUTTON_DPAD_DOWN,true)
		await create_timer(.65).timeout
		var book = world._living.get_node_or_null("Grimoire")
		check(seen == [code] and book and paused and cursor.visible,"hold opens Grimoire with pointer before release: " + str(seen))
		button(JOY_BUTTON_DPAD_DOWN,false)
		await settle()
		check(seen == [code],"release after hold never summons: " + str(seen))
		if not book: continue
		if code == KEY_P:
			await capture("grimoire")
			await aim(book.card.get_node("Binding"))
			tap(JOY_BUTTON_A)
			await settle()
			check(book.selected != "summon" and paused,"pointer selects a school instead of jumping")
		else:
			tap(JOY_BUTTON_DPAD_DOWN)
			check(seen == [code] and paused,"Down in Grimoire stays in the menu")
		tap(JOY_BUTTON_B)
		await settle()
		check(not paused and world.player.captured() and not cursor.visible,"B closes Grimoire and restores play")

func panels() -> void:
	var player := world.player
	var inv := world._inventory
	var hud = world.hud
	var slots := inv.snapshot_slots()
	slots[0] = {"id":Blocks.Id.LOG,"count":7}
	slots[9] = {}
	inv.restore_slots(slots)
	axis(JOY_AXIS_TRIGGER_RIGHT,.95)
	axis(JOY_AXIS_LEFT_Y,-1)
	await settle()
	tap(JOY_BUTTON_Y)
	await settle(6)
	check(hud.is_inventory_open() and not player.captured() and KEY_I in seen,"remapped inventory")
	check(not world._lmb_held and player.touch_move.is_zero_approx(),"bag cancels gameplay holds")
	axis(JOY_AXIS_TRIGGER_RIGHT,0)
	axis(JOY_AXIS_LEFT_Y,0)
	var source: Control = hud._panel_slots[27].bg
	var dest: Control = hud._panel_slots[0].bg
	await aim(source)
	button(JOY_BUTTON_A,true)
	await aim(dest)
	check(hud._drag_slot == 0 and inv.snapshot_slots()==slots,"A drag previews only")
	await capture("inventory")
	Input.joy_connection_changed.emit(DEVICE,false)
	await settle()
	check(hud._drag_slot == -1 and inv.snapshot_slots()==slots,"disconnect mid-drag must not commit")
	Input.joy_connection_changed.emit(DEVICE,true)
	await aim(source)
	button(JOY_BUTTON_A,true)
	await aim(dest)
	button(JOY_BUTTON_A,false)
	await settle()
	check(inv._slots[0].is_empty() and inv._slots[9]==slots[0],"drag hotbar to bag")
	button(JOY_BUTTON_A,true)
	await aim(source)
	button(JOY_BUTTON_A,false)
	await settle()
	check(inv.snapshot_slots()==slots,"drag back conserves inventory")
	tap(JOY_BUTTON_B)
	await settle()
	check(player.captured() and not world._lmb_held,"B closes bag without swinging")
	tap(JOY_BUTTON_DPAD_LEFT)
	await settle(5)
	var craft = hud._craft
	check(craft.is_open(),"craft opens")
	if craft.is_open():
		await aim(craft._tabs.get_node("Tab_hand"))
		tap(JOY_BUTTON_A)
		await settle()
		var logs := inv.count_of(Blocks.Id.LOG)
		var boards := inv.count_of(Blocks.Id.PLANKS)
		await aim(craft._craft_btn)
		tap(JOY_BUTTON_A)
		await settle()
		check(inv.count_of(Blocks.Id.LOG) == logs - 1 and inv.count_of(Blocks.Id.PLANKS) == boards + 4,"one A craft: one log to four planks")
		await aim(craft._scroll)
		var old: int = craft._scroll.scroll_vertical
		axis(JOY_AXIS_RIGHT_Y,1)
		await settle(22)
		axis(JOY_AXIS_RIGHT_Y,0)
		check(craft._scroll.scroll_vertical > old,"right stick scrolls recipes")
		await capture("craft")
		tap(JOY_BUTTON_B)
		await settle()
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	for id in [JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_UP,JOY_BUTTON_START]:
		if id == JOY_BUTTON_START:
			mouse.pressed = true
			root.push_input(mouse,true)
			check(world._lmb_held,"Mouse starts mining before Start")
		tap(id)
		await settle()
		check(paused or player.inventory_open,"modal opens " + str(id))
		if id == JOY_BUTTON_START:
			check(paused,"Start really pauses")
			check(not world._lmb_held,"Start cancels mining before mouse release")
			var cursor := root.get_node("GraphicsBoot/PadInput/Pointer") as Node2D
			check(cursor.visible,"Pause opens with a visible cursor")
			await capture("pause")
			mouse.pressed = false
			root.push_input(mouse,true)
			if not player.touch_mode:
				tap(JOY_BUTTON_A)
				await settle()
				check(not paused and player.captured(),"A resumes at initial pause pointer")
		if paused or player.inventory_open: tap(JOY_BUTTON_B)
		await settle()
		check(player.captured() and not player.inventory_open and not paused,"modal returns " + str(id))
		if id == JOY_BUTTON_START: check(not world._lmb_held,"No mining after releasing mouse during pause")
