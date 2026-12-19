extends SceneTree
## Real voxel column and player, no saves, deterministic fixed-step inputs.
const MT := preload("res://tests/mesher_test.gd")
var world := WorldRoot.new()
var player = preload("res://scenes/player.tscn").instantiate()
var failed := false


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print(label, " pos=", player.position, " vel=", player.velocity, " ok=", ok)
	if not ok:
		failed = true


func run() -> void:
	world.rd = MT._blank_rd()
	for z in 16:
		for x in 16:
			var rim := mini(mini(x,15-x),mini(z,15-z))
			var top := 9 if rim < 2 else (7 if x < 5 else 3)
			for y in range(2,10):
				var id := Blocks.Id.SAND if y <= top else Blocks.Id.WATER
				if top == 9 and y == 9:
					id = Blocks.Id.GRASS
				if y <= 8 or top == 9:
					WorldGen.set_block(world.rd,x,y,z,id)
	var geo := WorldRoot.build_column_geometry(world.rd,0,0)
	var mesh := MeshInstance3D.new()
	mesh.mesh = geo.mesh
	root.add_child(mesh)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = geo.shape
	body.add_child(shape)
	root.add_child(body)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55,32,0)
	root.add_child(sun)
	player.external_drive = true
	player.block_at = world.get_block_world
	player.position = Vector3(8,14,8)
	root.add_child(player)
	var cam: Camera3D = player.camera()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("9bd2eb")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = .65
	cam.environment = env
	await capture("pool",Vector3(5.1,12,13),Vector3(6,9,7))
	cam.position = Vector3(0,.75,0)
	cam.rotation = Vector3.ZERO
	await steps(150)
	check(absf(player.position.y - 8.57) < .03 and not player.underwater,"float")
	await steps(30,Vector2.ZERO,false,false,-1.25)
	check(not player.underwater, "looking down without moving stays afloat")
	await steps(60,Vector2.DOWN,false,false,-1.25)
	check(player.underwater and player.position.y < 6.6 and player.position.z < 7.6, "aim dive")
	await steps(100,Vector2.DOWN,false,false,1.25)
	check(not player.underwater and absf(player.position.y - 8.89) < .05, "aim ascent")
	player.position = Vector3(8,8.57,8)
	player.velocity = Vector3.ZERO
	await steps(60,Vector2.ZERO,false,true)
	check(player.underwater and player.position.y < 6.3 and cam.environment.fog_enabled,"dive")
	await capture("underwater",cam.global_position,Vector3(5,6,2))
	cam.rotation = Vector3.ZERO
	await steps(90,Vector2.ZERO,true)
	check(not player.underwater and cam.environment == env and player.position.y > 8.7,"surface")
	await steps(90,Vector2.ZERO,true)
	check(absf(player.velocity.y) < .05 and player.position.y < 9,"no bouncing")
	await steps(60,Vector2.RIGHT)
	check(player.velocity.x > 2.6 and player.velocity.x < 2.9,"swim")
	await steps(90,Vector2.RIGHT,true)
	await steps(12,Vector2.RIGHT)
	check(player.position.x > 14.25 and player.position.y > 10.7,"bank")
	# Mirror the same pool across a negative streaming region boundary.
	world.streaming = true
	WorldRoot.worlds_ref = {Vector2i(-1,-1): world.rd}
	player.position = Vector3(-248,7,-248)
	player.velocity = Vector3.ZERO
	await steps(100)
	check(absf(player.position.y - 8.57) < .03, "streamed passive ascent")
	world.streaming = false
	WorldRoot.worlds_ref = {}
	player.position = Vector3(3,8.86,8)
	player.velocity = Vector3.ZERO
	await steps(30)
	check(player.is_on_floor() and not player.underwater,"shallow")
	player.position = Vector3(1,10.86,8)
	await steps(10)
	await steps(1,Vector2.ZERO,true)
	check(player.velocity.y > 7.9,"land jump")
	world.free()
	print("WATER_FAIL" if failed else "WATER_OK")
	quit(1 if failed else 0)


func steps(count: int, dir := Vector2.ZERO, rise := false, dive := false, pitch := 0.0) -> void:
	for i in count:
		await physics_frame
		player.move_and_turn(1.0/60,dir,0,pitch,rise,false,dive)


func capture(label: String, eye: Vector3, aim: Vector3) -> void:
	if DisplayServer.get_name() == "headless":
		return
	player.camera().look_at_from_position(eye,aim)
	for i in 8:
		await RenderingServer.frame_post_draw
	var path := "res://artifacts/water_" + label + ".png"
	if root.get_texture().get_image().save_png(path) != OK:
		failed = true
	else:
		print("CAPTURE_OK ",path)
