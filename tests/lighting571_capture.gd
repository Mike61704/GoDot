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
		["bakery",base+live.Street.center(3)+Vector3(1,1.65,0),Vector3(3,0,1),.712],
		["chapel",base+live.Street.center(4)+Vector3(-.8,1.65,.4),Vector3(-3,0,1),.288],
		["window",inn+Vector3(1,1.65,0),Vector3(-4,0,1),.298]]
	var references := {}
	var previous := {}
	var ok := true
	for mode in ["base","detail","subtle","full","dramatic"]:
		settings["graphics/shaft_strength"] = {"subtle":1,"dramatic":3}.get(mode,2)
		settings["graphics/enhanced_lighting"] = mode != "base"
		settings["graphics/shafts"] = mode not in ["base","detail"]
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
			if mode == "detail":
				references[view[0]] = image
			elif settings["graphics/shafts"]:
				var delta := brightness_delta(image, references[view[0]])
				print(out, " luma lift vs off (median/p95): ", delta)
				if view[0] in ["forest", "window"]:
					ok = ok and delta.y > previous.get(view[0], 0.0) + 4.0 and delta.x < 12.0
					previous[view[0]] = delta.y
				elif view[0] == "night":
					ok = ok and delta.y < 1.0
			if image.save_png("user://"+out+".png") != OK:
				quit(1)
				return
			print(out," ",image.get_size()," median/p95 ms: ",times[20],"/",times[37])
		lights.free()
		w.free()
	await process_frame
	town.free()
	await process_frame
	print("LIGHTING571_CAPTURE_OK" if ok else "LIGHTING571_CAPTURE_FAIL")
	quit(int(not ok))

# Sample identical pixels on a grid. A uniform veil lifts the median along with the beams.
func brightness_delta(image: Image, reference: Image) -> Vector2:
	var samples := PackedFloat32Array()
	for y in range(0, image.get_height(), 4):
		for x in range(0, image.get_width(), 4):
			var diff := image.get_pixel(x, y) - reference.get_pixel(x, y)
			samples.append(255.0 * diff.get_luminance())
	samples.sort()
	return Vector2(samples[samples.size() >> 1], samples[int(samples.size() * .95)])