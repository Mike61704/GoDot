extends SceneTree

var failed := false

func _initialize() -> void:
	_run.call_deferred()

func _box(parent: Node, pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collision.shape = box
	body.add_child(collision)
	body.position = pos
	parent.add_child(body)

func _run() -> void:
	for mode in ["walk", "sprint", "wall", "ceiling", "idle", "water", "off", "keyboard", "step", "manual"]:
		await _trial(mode)
	if not failed:
		print("TOUCH_JUMP_OK")
	quit(1 if failed else 0)

func _trial(mode: String) -> void:
	var arena := Node3D.new()
	root.add_child(arena)
	var height := 2.0 if mode == "wall" else (.5 if mode == "step" else 1.0)
	_box(arena, Vector3(0, -.5, 0), Vector3(6, 1, 32))
	_box(arena, Vector3(0, height / 2, -6), Vector3(6, height, 12))
	if mode == "ceiling":
		_box(arena, Vector3(0, 3, -2), Vector3(6, 1, 4))
	var player = load("res://scenes/player.tscn").instantiate()
	player.touch_mode = true
	player.position = Vector3(0, .86, .31 if mode == "idle" else 2.0)
	if mode not in ["off", "manual"]:
		player.touch_auto_jump = true
	if mode == "water":
		player.block_at = func(_x, y, _z): return Blocks.Id.WATER if y == 0 else Blocks.Id.AIR
	arena.add_child(player)
	for i in 6:
		await physics_frame
	if mode not in ["idle", "keyboard", "manual"]:
		player.touch_move = Vector2.UP
	if mode == "keyboard": Input.action_press("move_forward")
	if mode == "sprint": Input.action_press("sprint")
	if mode == "manual": Input.action_press("jump")
	var peak := 0.0
	var launches := 0
	var speed := 0.0
	for i in 90:
		await physics_frame
		if i == 1: Input.action_release("jump")
		peak = maxf(peak, player.position.y - player.FOOT)
		speed = maxf(speed, -player.velocity.z)
		if player.velocity.y >= player.jump_velocity - .01: launches += 1
	Input.action_release("sprint")
	Input.action_release("move_forward")
	var crossed: bool = player.position.z < -.4 and player.is_on_floor() and absf(player.position.y - player.FOOT - height) < .03
	var ok: bool = launches == 0 and peak < .05 and player.position.z > 0
	match mode:
		"walk", "sprint":
			ok = crossed and launches == 1 and peak > 1.2 and is_equal_approx(speed, player.run_speed if mode == "sprint" else player.walk_speed)
		"step": ok = crossed and launches == 0 and peak < .6
		"manual": ok = launches == 1 and peak > 1.2
		"idle": ok = ok and absf(player.position.z - .31) < .01
		_: ok = ok and player.position.z < .4
	if not ok:
		failed = true
		printerr(mode, " pos=", player.position, " peak=", peak, " launches=", launches, " speed=", speed)
	arena.queue_free()
	await process_frame
