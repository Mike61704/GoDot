extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	root.size = Vector2i(2880,1920)
	var world := WorldRoot.new()
	world.streaming = true
	world.show_hud = true
	world.world_seed = 1337
	world.save_root = "user://hud_scale_" + str(Time.get_ticks_usec())
	world.load_radius = 0
	world.threaded_streaming = false
	root.add_child(world)
	world.process_mode = Node.PROCESS_MODE_DISABLED
	world.player_held_by_stream = false
	var hud = world.hud
	hud._update_loading()
	var slot: Rect2 = hud._hot_slots[0].bg.get_global_rect()
	var touch := SettingsStore.touch_enabled()
	# Mobile already scales the entire canvas to 900 logical pixels wide.
	if not is_equal_approx(slot.size.x,48 if touch else 96):
		push_error("Incorrect Auto hotbar for this canvas: %s" % slot)
		quit(1)
		return
	var live = world._living
	var chart = hud.get_node("MiniMap")
	hud._update_top_hud()
	chart._process(.016)
	if not touch and (hud._compass.get_global_rect().size.y != 130 or live.hud.scale.x != 2 or chart.get_global_rect().size.x < 320):
		push_error("Auto should enlarge compass, stats, and minimap at high resolution")
		quit(1)
		return
	hud._toggle_inv()
	paused = true
	var panel = hud._panel
	SettingsStore.current().merge({"hud/stats":125,"hud/compass":150,"hud/minimap":75,"hud/hotbar":175},true)
	hud.refresh_scale()
	check(hud._inv_open and hud._panel == panel and not hud._hot_root.visible, "Inventory survived live reflow")
	check(hud._hot_slots[0].bg.get_global_rect().size.x > slot.size.x if touch else hud._hot_slots[0].bg.get_global_rect().size.x == 84, "Hotbar 175%")
	check(hud._compass.get_global_rect().size.y > 65 if touch else hud._compass.get_global_rect().size.y == 97.5, "Compass 150%")
	if not touch: check(live.hud.scale.x == 1.25, "Stats 125%")
	check(chart.get_global_rect().size.x == 129, "Map 75%")
	paused = false
	hud._close_inv()
	world._day = 123
	var player := world.player
	var height := WorldGen.column_height(world.rd,128,128) + 1
	player.position = Vector3(119.5,height+.84,128.5)
	player.view_yaw = 0
	player.rotation.y = 0
	live.populate(player.position)
	var pin: String = live.wayfinder.add_pin(live, Vector2(149.5,168.5), "Southwatch iron mine")
	live.wayfinder.track(live,pin)
	if DisplayServer.get_name() != "headless":
		for z in range(5,10):
			for x in range(6,11): world._mount_col(Vector2i.ZERO,x,z)
		player.reset_physics_interpolation()
		world._m9_tick(.016)
		world._apply_daylight()
	live.label.text = "12 gold    Trade with merchant"
	live.hud.last = [4,16,20,90,20,100,100,75,100,68,false,"Dark Knight",6,9,Vector2.ZERO,false,"",3]
	for i in 32: chart._process(.016)
	var controls = world.get_node_or_null("TouchControls")
	var sizes := [Vector2i(577,360),Vector2i(1280,720),Vector2i(1920,1080),Vector2i(2880,1920)]
	if controls: sizes.append_array([Vector2i(1013,450),Vector2i(900,1150)])
	for percent in [0,200]:
		for key in ["hud/hotbar","hud/minimap","hud/compass","hud/stats"]:
			SettingsStore.current()[key] = percent
		hud.refresh_scale()
		for dims in sizes:
			root.size = dims
			for frame in 3:
				hud._update_top_hud()
				chart._process(.016)
				await process_frame
			var areas := {"map":chart.get_global_rect(), "compass":hud._compass.get_global_rect(),
				"stats":live.hud.get_global_rect(), "combat":live.hud.combat_rect,
				"bar":hud._hot_root.get_global_rect().grow(2), "prompt":live.label.get_global_rect()}
			check(chart.visible, "Missing map")
			check((controls != null) == touch, "Expected touch layout matches input mode")
			if controls:
				check(controls.zones.jump.size.x >= controls.zones.jump.size.y, "Touch actions too narrow at %s" % dims)
			for a in areas:
				check(root.get_visible_rect().encloses(areas[a]), "%s offscreen %s" % [a, areas[a]])
				for b in areas:
					if a < b: check(not areas[a].intersects(areas[b]), "%s/%s %s %s overlap %s %s" % [dims,percent,a,areas[a],b,areas[b]])
				if controls:
					for action in controls.zones:
						if action not in ["back","exit"]: check(not areas[a].intersects(controls.zones[action]), "%s/%s %s covers %s" % [dims,percent,a,action])
			if DisplayServer.get_name() != "headless" and OS.has_environment("HUD_VIEW"):
				await RenderingServer.frame_post_draw
				var file := "hud-%s-%d-%d.png" % ["touch" if controls else "desktop",dims.x,percent]
				var image := root.get_texture().get_image()
				check(image.get_size() == dims and image.save_png(OS.get_environment("HUD_VIEW").path_join(file)) == OK,file)
	if failed:
		quit(1)
		return
	print("HUD_SCALE_OK")
	quit()

var failed := false
func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)
