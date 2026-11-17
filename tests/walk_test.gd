extends SceneTree
## W3 headless walk test (no rendering). Builds the staircase+pit fixture
## from plain BoxMesh StaticBodies, then script-drives the player through
## move_and_turn(): settle -> walk -> climb 5x0.5 m steps -> run -> jump a
## 2.5 m pit -> land -> walk off. Prints WALK_OK with measured values and
## quit(0), or WALK_FAIL with reasons and quit(1).
##
## Run: <editor> --headless --path <repo> --script res://tests/walk_test.gd

const PLAYER_SCENE := preload("res://scenes/player.tscn")
const TEST_LEVEL := preload("res://scripts/test_level.gd")


func _initialize() -> void:
	var world := Node3D.new()
	world.name = "TestWorld"
	root.add_child(world)
	world.add_child(TEST_LEVEL.new())
	var player: CharacterBody3D = PLAYER_SCENE.instantiate()
	player.external_drive = true
	player.position = TEST_LEVEL.SPAWN
	world.add_child(player)
	var driver := WalkDriver.new()
	driver.player = player
	driver.L = TEST_LEVEL
	world.add_child(driver)


class WalkDriver extends Node:
	var player: CharacterBody3D
	var L: GDScript  # TEST_LEVEL; holds layout constants
	var tick := 0
	var phase := 0  # 0 settle, 1 stairs, 2 run, 3 air, 4 landed, 5 done
	var failures: PackedStringArray = []
	var y0 := 0.0
	var x0 := 0.0
	var dy_stairs := -99.0
	var takeoff_x := 0.0
	var air_ticks := 0
	var min_y_in_pit := 1e20
	var landing_x := 0.0
	var land_ticks := 0
	var yaw := 0.0

	func _ready() -> void:
		yaw = -PI / 2.0  # face +X

	func _physics_process(delta: float) -> void:
		if phase >= 5:
			return
		tick += 1
		if tick > 1500:
			print("WALK_FAIL reason=timeout phase=", phase, " x=%.2f y=%.2f" % [player.position.x, player.position.y])
			get_tree().quit(1)
			return
		var jump := false
		var mv := Vector2.ZERO
		var p := player.position
		match phase:
			0:
				if tick > 45:  # 0.75 s to drop onto the floor and settle
					x0 = p.x
					y0 = p.y
					if absf(p.y - 0.85) > 0.25:
						failures.append("did not settle on floor: y=%.3f" % p.y)
					phase = 1
			1:
				mv = Vector2(0, 1)
				if p.x >= L.UPPER_ENTER_X:
					dy_stairs = p.y - y0
					if dy_stairs < 2.4:
						failures.append("dy_stairs=%.3f < 2.4 (climb failed)" % dy_stairs)
					print("PHASE1 stairs done x=%.2f dy_stairs=%.3f" % [p.x, dy_stairs])
					phase = 2
			2:
				mv = Vector2(0, 1)
				if p.x >= L.JUMP_TRIGGER_X:
					jump = true
					takeoff_x = p.x
					air_ticks = 0
					print("PHASE2 takeoff x=%.3f y=%.3f" % [p.x, p.y])
					phase = 3
			3:
				mv = Vector2(0, 1)  # keep steering forward in the air
				air_ticks += 1
				if p.x > L.PIT_X0 and p.x < L.PIT_X1:
					min_y_in_pit = minf(min_y_in_pit, p.y)
				if air_ticks > 8 and player.is_on_floor():
					landing_x = p.x
					var gap := landing_x - takeoff_x
					if min_y_in_pit > 1e19:
						failures.append("pit region never sampled")
					elif min_y_in_pit < y0 + L.UPPER_TOP - 0.05:
						failures.append("fell into pit: min_y_in_pit=%.3f" % min_y_in_pit)
					if gap < 2.8:
						failures.append("jump_gap=%.3f < 2.8 (pit is 2.5 wide)" % gap)
					if landing_x < L.PIT_X1 + 0.3:
						failures.append("landed short: landing_x=%.3f" % landing_x)
					print("PHASE3 landed x=%.3f gap=%.3f min_y_in_pit=%.3f air_ticks=%d" % [landing_x, gap, min_y_in_pit, air_ticks])
					land_ticks = 0
					phase = 4
			4:
				mv = Vector2(0, 1)  # walk off the landing to prove stability
				land_ticks += 1
				if land_ticks >= 40:
					_finish()
					return
		player.move_and_turn(delta, mv, yaw, 0.0, jump)

	func _finish() -> void:
		phase = 5
		var p := player.position
		var dx := p.x - x0
		var dy_final := p.y - y0
		var gap := landing_x - takeoff_x
		if dy_final < 2.35 or dy_final > 2.65:
			failures.append("ended off the upper level: dy_final=%.3f" % dy_final)
		if dx < 20.0:
			failures.append("dx=%.3f < 20 (walked less than 20 m total)" % dx)
		if not player.is_on_floor():
			failures.append("not grounded at finish")
		if failures.is_empty():
			print("WALK_OK dx=%.2f dy_stairs=%.2f jump_gap=%.2f land_x=%.2f min_y_in_pit=%.2f ticks=%d" % [dx, dy_stairs, gap, landing_x, min_y_in_pit, tick])
			get_tree().quit(0)
		else:
			print("WALK_FAIL x=%.2f y=%.2f phase=%d reasons=[%s]" % [p.x, p.y, phase, ", ".join(failures)])
			get_tree().quit(1)
