extends "res://tests/pad_menu.gd"
## Real world, pointer, controller and keyboard; run under disposable APPDATA.
var w := WorldRoot.new()
var touch := SettingsStore.touch_enabled()

func key(code: Key) -> void:
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code
		e.pressed=down
		root.push_input(e,true)

func press(id: String) -> void:
	var b:=w.find_child(id,true,false) as Button
	if not b or not b.is_visible_in_tree():
		check(false,"missing "+id)
		return
	var point := b.get_global_transform_with_canvas() * (b.size*.5)
	check(root.get_visible_rect().has_point(point),"offscreen "+id)
	for down in [true,false]:
		if touch:
			var finger:=InputEventScreenTouch.new()
			finger.position=root.get_final_transform()*point
			finger.pressed=down
			Input.parse_input_event(finger)
			Input.flush_buffered_events()
		else:
			var e:=InputEventMouseButton.new()
			e.button_index=MOUSE_BUTTON_LEFT
			e.position=point
			e.pressed=down
			root.push_input(e,true)
		await process_frame
	await settle()

func run() -> void:
	if FileAccess.file_exists(SettingsStore.DEFAULT_PATH) or not SettingsStore.list_world_saves().is_empty():
		push_error("Requires empty disposable user data")
		quit(1)
		return
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1280,720)
	print("PAUSE_VIEW ",root.size)
	w.streaming=true
	w.show_hud=true
	w.load_radius=0
	w.mesh_radius_blocks=48
	w.world_seed=1337
	w.save_root="user://paused_%d"%Time.get_ticks_usec()
	root.add_child(w)
	current_scene=w
	while w.player_held_by_stream or not w._inv_loaded: await physics_frame
	await settle(24)
	var hero:=w.player
	var original_day:=w._day_len
	await capture("before")
	w._lmb_held=true
	w._living.guarding=true
	key(KEY_ESCAPE)
	await settle()
	if not paused or not w.find_child("ResumeButton",true,false):
		print("PAUSE_FAIL Esc did not open pause menu")
		quit(1)
		return
	check(not hero.captured() and not w._lmb_held and not w._living.guarding,"release gameplay holds")
	var clock:float=w._living.clock
	await capture("paused")
	await press("SettingsButton")
	await press("KeyboardTab" if touch else "ControlsTab")
	await press("Bind_inventory")
	key(KEY_ESCAPE)
	check(paused and w.find_child("Bind_inventory",true,false).is_visible_in_tree(),"Esc cancels remap first")
	await press("UseTab")
	await press("Bind_call_horse")
	key(KEY_F6)
	check(Bindings.key("call_horse")==KEY_F6,"whistle rebound in pause menu")
	await press("ActionsTab")
	await press("Bind_inventory")
	key(KEY_I)
	check(Bindings.key("inventory")==KEY_I and w._living.clock==clock,"frozen during rebind")
	await press("HudTab")
	await press("Stats100")
	await press("HudReset")
	for part in SettingsStore.HUD_PARTS: check(SettingsStore.current()[part]==0,"reset "+part)
	await press("Compass150")
	await press("Stats175")
	await press("Minimap125")
	await press("Hotbar200")
	await capture("hudmenu")
	var saved:=SettingsStore.load_cfg()
	check(saved.get("hud/compass")==150 and saved.get("hud/stats")==175 and saved.get("hud/minimap")==125 and saved.get("hud/hotbar")==200,"persist independent HUD sizes")
	key(KEY_ESCAPE)
	await settle()
	check(paused and w.find_child("ResumeButton",true,false).is_visible_in_tree(),"Esc back from settings")
	key(KEY_ESCAPE)
	await settle()
	check(not paused and hero.captured() and not w.menu_return_pending and current_scene==w,"resume same world")
	check(w._day_len==original_day,"HUD and key changes must not change the day length")
	var slot:Rect2=w.hud._hot_slots[0].bg.get_global_rect()
	if not touch and root.size.x>=1280: check(slot.size.x>=95,"larger hotbar on resume")
	check(not slot.intersects(w.hud.get_node("MiniMap").get_global_rect()),"map and toolbar separate")
	check(w.hud.get_node("MiniMap").visible,"minimap restored after pause")
	await capture("after")
	key(KEY_F6)
	check("No horse" in w._living.message,"remapped whistle reaches the live world")
	key(KEY_I)
	await settle()
	check(w.hud.is_inventory_open(),"new key works immediately")
	w._living.message="inventory"
	key(KEY_F6)
	check(w._living.message=="inventory","inventory suppresses the whistle")
	key(KEY_ESCAPE)
	await settle()
	check(not paused and not w.hud.is_inventory_open(),"close inventory without pause")
	Input.joy_connection_changed.emit(DEVICE,true)
	tap(JOY_BUTTON_START)
	await settle()
	check(paused,"controller pause")
	await aim(w.find_child("SettingsButton",true,false))
	tap(JOY_BUTTON_A)
	await settle()
	check(w.find_child("GraphicsTab",true,false).is_visible_in_tree(),"controller opens settings")
	await press("HudTab")
	await press("Hotbar75")
	await press("Stats75")
	var original_size:=root.size
	root.size=Vector2i(1024,600)
	await settle()
	root.size=original_size
	await settle()
	check(w.hud._hot_slots[0].bg.get_global_rect().size.x < slot.size.x,"resize applies temporary scale")
	await press("Hotbar200")
	await press("Stats175")
	tap(JOY_BUTTON_B)
	await settle()
	check(paused,"B backs up one level")
	await press("ResumeButton")
	check(not paused and hero.captured(),"resume button")
	check(w.hud._hot_slots[0].bg.get_global_rect().is_equal_approx(slot),"restored HUD size after paused resize")
	key(KEY_ESCAPE)
	await settle()
	await press("SaveTitleButton")
	await settle(12)
	check(not paused and current_scene is GameMenu,"explicit return to title")
	if current_scene is GameMenu:
		current_scene.show_settings()
		await settle()
		var tab:=current_scene.find_child("HudTab",true,false) as Button
		check(tab!=null and tab.visible,"HUD on title")
		check(current_scene._choices["hud/stats"][175].button_pressed,"same size in title settings")
	await create_timer(.4).timeout
	print("PAUSE_SETTINGS_OK" if not failures else "PAUSE_SETTINGS_FAIL"," touch=",touch)
	quit(int(failures>0))
