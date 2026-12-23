extends SceneTree

# Keep the production weather parent and mounted geometry, without streaming a save.
class Room extends WorldRoot:
	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_DISABLED

const Homes = preload("res://scripts/village_homes.gd")
const Furnishings = preload("res://scripts/furnishings.gd")
var weather := WorldRoot.Weather.new()
var eye := Vector3(16.5, 6, 19.5)
var data := {Vector2i.ZERO: preload("res://tests/mesher_test.gd")._blank_rd()}

var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", message)

func _initialize() -> void:
	run.call_deferred()

func frame() -> Image:
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func run() -> void:
	var room := Room.new()
	root.add_child(room)
	var decor := Furnishings.new()
	room.add_child(decor)
	decor.setup(room, {})
	room._living = {"decor": decor, "homes": {}}
	room.add_child(weather)
	weather.setup(1337)
	weather.wet = 1
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = eye
	var light := DirectionalLight3D.new()
	root.add_child(light)
	light.rotation_degrees = Vector3(-35, 25, 0)
	for x in range(13,17):
		for z in range(13,21):
			var key := str(Vector2i(x,z))
			decor.records[key] = [824,x+.5,7, z+.5,PI/2]
			decor.mount(key)
	var original := weather.drops.duplicate()
	# Identical rows at eye level on either side of the roof edge.
	for i in weather.DROPS:
		weather.drops[i] = Vector3(14.0 + (i%10)*.5, 5.4 + (i/10%5)*.3, 15.5)
	weather.update(0, eye, 1, data)
	weather.rain.hide()
	await frame()
	var dry := await frame()
	weather.update(0, eye, 1, data)
	var wet := await frame()
	wet.save_png("user://shelter.png")
	if wet.save_png('res://artifacts/rain_shelter.png')==OK:
		print('CAPTURE_OK res://artifacts/rain_shelter.png')
	var half := wet.get_width()/2
	var changes := [0,0]
	for y in range(wet.get_height()/4,wet.get_height()*3/4):
		for x in wet.get_width():
			if wet.get_pixel(x,y).b - dry.get_pixel(x,y).b > .12:
				changes[int(x >= half)] += 1
	print("rain pixels inside/outside=", changes, " path=", OS.get_user_data_dir())
	var ok: bool = changes[0] == 0 and changes[1] > 25
	room.streaming = false
	room.rd = data[Vector2i.ZERO]
	room._inventory = PlayerInventory.new()
	room.add_child(room._inventory)
	room._inventory.ensure_ready()
	room._inventory.add(843)
	var cell := Vector3i(22, 8, 20)
	var under := Vector3(22.5, 6, 20.5)
	WorldRoot.apply_edit_static(room.rd, 23, 8, 20, Blocks.Id.PLANKS)
	check(weather.sheltered(eye, data), "player under slope")
	check(not weather.sheltered(eye + Vector3.UP * 4, data), "above roof")
	check(weather.sheltered(Vector3(22.98, 6, 20.5), data), "tilted tip at terrain edge")
	check(not weather.sheltered(under, data), "open side")
	weather.wet = 0
	weather.update(0, eye, 1, data)
	check(decor.place(843, cell, Vector3.RIGHT, eye, Vector3i.LEFT), "place eave")
	check(weather.sheltered(under, data), "new eave during clear weather")
	weather.wet = 1
	weather.update(0, under, 1, data)
	check(weather.sheltered(under, data), "rain restart")
	check(not weather.sheltered(under + Vector3.LEFT, data), "past eave")
	check(decor.take(str(cell)), "dismantle")
	check(not weather.sheltered(under, data), "removed eave")
	var village := Homes.new()
	room.add_child(village)
	village.position = Vector3(35, 4, 15)
	Homes.Kit.roof(village, Vector3.ZERO, 4, 4, 824, 876)
	room._living.homes["test"] = village
	var center := village.position + Vector3.UP * 2
	weather.update(0, center, 1, data)
	for x in range(-4, 5):
		check(weather.sheltered(center + Vector3.RIGHT * x, data), "village tile %d" % x)
	check(not weather.sheltered(center + Vector3.RIGHT * 5, data), "street")
	weather.drops = original
	camera.position = center
	camera.look_at(center + Vector3(0, .3, -5))
	var start := Time.get_ticks_usec()
	for i in 180:
		weather.update(1.0/60, center, 1, data)
	print("mean weather CPU us=", (Time.get_ticks_usec() - start)/180.0)
	var outside := await frame()
	outside.save_png("user://village.png")
	# A solid wall just inside the eave occludes exterior rain but would
	# leave every leaking streak between wall and camera visible.
	var wall := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(9, 6, .2)
	wall.mesh = box
	village.add_child(wall)
	wall.position = Vector3(0, 2, -3)
	var interior := await frame()
	weather.rain.hide()
	var reference := await frame()
	var leaks := 0
	for y in range(interior.get_height()/3, interior.get_height()*2/3):
		for x in range(interior.get_width()/4, interior.get_width()*3/4):
			if interior.get_pixel(x,y).b - reference.get_pixel(x,y).b > .06:
				leaks += 1
	print("village wall leaks=", leaks)
	check(leaks == 0, "rain between player and village wall")
	room._living.homes.clear()
	village.queue_free()
	weather.update(0, center, 1, data)
	check(not weather.sheltered(center, data), "village stream out")
	ok = ok and failures == 0
	room._living = null
	room.free()
	camera.free()
	light.free()
	print("RAIN_SHELTER_OK" if ok else "RAIN_SHELTER_FAIL")
	quit(int(not ok))
