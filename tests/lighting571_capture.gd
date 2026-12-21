extends SceneTree
## Windowed --disable-vsync --resolution 1280x720. Use disposable APPDATA.
const Realms = preload("res://tests/realms_test.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var settings := SettingsStore.current()
	SettingsStore._file_existed = true
	settings["graphics/fog"] = true
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.fov = 68
	var town := Realms.Fixture.new()
	root.add_child(town)
	town.setup()
	var region: Dictionary = town.regions[Vector2i.ZERO]
	for z in range(2,13):
		for x in range(2,14):
			var part := MeshInstance3D.new()
			part.mesh = WorldRoot.build_column_geometry(region,x,z).mesh
			root.add_child(part)
	var live := Realms.Living.new()
	town.add_child(live)
	live.set_physics_process(false)
	live.label.hide()
	var base := Vector3(Realms.Sites.plan(live.gen,0,0).center)+Vector3(.5,1,.5)
	var inn := base+live.Street.center(1)
	town.player.position = inn+Vector3.UP
	live.populate(inn)
	var lane := base+Vector3(0,1.65,3)
	var wood := Vector3(55.5,WorldGen.column_height(region,55,53)+2.6,53.5)
	print("base=",base," inn=",inn," forest=",wood," output=",OS.get_user_data_dir())
	town.process_mode = Node.PROCESS_MODE_DISABLED
	var views := [
		["street",lane,Vector3(-12,0,-7),.4],
		["forest",wood,Vector3(-9,1,7),.32],
		["night",lane,Vector3(-12,0,-7),.0],
		["inn",inn+Vector3(0,1.65,-.64),Vector3(-3,-.4,2),.0],
		["window",inn+Vector3(1,1.65,0),Vector3(-4,0,1),.298]]
	for mode in ["base","detail","full"]:
		settings["graphics/enhanced_lighting"] = mode != "base"
		settings["graphics/shafts"] = mode == "full"
		var w := WorldRoot.new()
		w.scripted_drive = true
		w._build_environment()
		var lights := Node3D.new()
		root.add_child(lights)
		for node in w.get_children():
			w.remove_child(node)
			lights.add_child(node)
		for view in views:
			camera.position = view[1]
			camera.look_at(camera.position+view[2])
			w._time = view[3]
			w._apply_daylight()
			for i in 24: await RenderingServer.frame_post_draw
			var times := PackedFloat64Array()
			var last := Time.get_ticks_usec()
			for i in 40:
				await RenderingServer.frame_post_draw
				var now := Time.get_ticks_usec()
				times.append((now-last)/1000.0)
				last = now
			times.sort()
			var out := "%s_%s" % [mode,view[0]]
			var image := root.get_texture().get_image()
			if image.save_png("user://"+out+".png") != OK:
				quit(1)
				return
			print(out," ",image.get_size()," median/p95 ms: ",times[20],"/",times[37])
		lights.free()
		w.free()
	await process_frame
	town.free()
	await process_frame
	print("LIGHTING571_CAPTURE_OK")
	quit()