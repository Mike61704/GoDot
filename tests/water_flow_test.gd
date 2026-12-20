extends SceneTree
## Real mining, streaming tick, region IO and column mesher; no menu or live save.
const MT := preload("res://tests/mesher_test.gd")
const I := Blocks.Id
const PLUG := Vector3i(15, 10, 8)

class Fixture extends WorldRoot:
	func _ready() -> void:
		process_mode = PROCESS_MODE_DISABLED
		streaming = true
		show_hud = false
		_anchor = Vector2i.ZERO
		_save_base = "user://water_flow_%d" % OS.get_process_id()
		WorldRoot.worlds_ref = regions

var world := Fixture.new()
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print(label, " ok=", ok)
	failed = failed or not ok

func tick(count: int) -> void:
	for i in count:
		world._physics_process(0.1)

func capture(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var path := OS.get_user_data_dir().path_join("water_flow_" + label + ".png")
	check(root.get_texture().get_image().save_png(path) == OK, path)

func check_source_support() -> void:
	var source := Vector3i(10, 10, 8)
	for side: Vector3i in world._flow.SIDES:
		var q := source + side
		world.edit_block(q.x, q.y, q.z, I.AIR)
	world.edit_block(10, 10, 8, I.WATER)
	tick(3)
	check(world._flow.levels.size() == 4, "supported source spreads four ways")
	world._break_mine(source + Vector3i.DOWN, I.SAND)
	tick(1)
	check(world.get_block_world(10, 9, 8) == I.WATER and world._flow.levels.size() == 1, "mined support diverts flow downward")
	tick(3)
	for side: Vector3i in world._flow.SIDES:
		check(world._flow.levels.has(source + side), "water refill restarts flow %s" % side)
	world.edit_block(10, 9, 8, I.SAND)
	tick(3)
	for side: Vector3i in world._flow.SIDES:
		check(world._flow.levels.has(source + side), "restored support restarts flow %s" % side)
	world.edit_block(10, 10, 8, I.SAND)
	tick(3)

func run() -> void:
	root.add_child(world)
	var data := MT._blank_rd()
	data.seed = world._cfg_seed
	for x in range(5, 26):
		for z in range(0, 17):
			WorldGen.set_block(data, x, 3, z, I.STONE)
			if x <= 15:
				for y in range(4, 11):
					WorldGen.set_block(data, x, y, z, I.SAND)
	WorldGen.set_block(data, 14, 10, 8, I.WATER)
	world._register_region(Vector2i.ZERO, data, "given")
	world._build_or_rebuild(Vector2i(1, 0))
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(24, 14, 17)
	camera.look_at(Vector3(16, 7, 8), Vector3.UP)
	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	sun.rotation_degrees = Vector3(-50, 38, 0)
	world._build_or_rebuild(Vector2i.ZERO)
	world.edit_block(8, 10, 8, I.AIR)
	check(world._flow.pending.is_empty(), "dry edits leave simulation idle")
	world.edit_block(8, 10, 8, I.SAND)
	await capture("before")
	world._break_mine(PLUG, I.SAND)
	tick(2)
	check(world.get_block_world(15, 10, 8) == I.WATER, "mined shore fills")
	check(world.get_block_world(16, 4, 8) == I.AIR, "not an instant flood")
	check(WorldGen.column_height(data, 16, 8) == 10, "flow raises column height")
	tick(3)
	await capture("falling")
	check(world.flush_dirty() == 1, "flush mid-fall")
	world.free()
	world = Fixture.new()
	root.add_child(world)
	var restored := world._load_or_gen_cell(0, 0)
	world._register_region(Vector2i.ZERO, restored, world._last_src)
	world._build_or_rebuild(Vector2i.ZERO)
	world._build_or_rebuild(Vector2i(1, 0))
	check(world._last_src == "disk" and world.get_block_world(16, 8, 8) == I.WATER, "resume mid-fall")
	check(WorldGen.column_height(restored, 16, 8) == 10, "reload preserves waterfall height")
	tick(30)
	for y in range(4, 11):
		check(world.get_block_world(16, y, 8) == I.WATER, "fall y=%d" % y)
	check(world.get_block_world(17, 7, 8) == I.AIR, "no airborne spread")
	check(world.get_block_world(21, 4, 8) == I.WATER, "pool reaches seven")
	check(world.get_block_world(22, 4, 8) == I.AIR, "bounded pool")
	await capture("pool")
	# Real placement ray through water onto the sand immediately underneath.
	world.player = CharacterBody3D.new()
	world.add_child(world.player)
	world.player.position = Vector3(15.5, 14, 8.5)
	var aim := Camera3D.new()
	aim.name = "Camera3D"
	world.player.add_child(aim)
	aim.rotation.x = -PI / 2
	world._apply_ray_edit(I.STONE)
	check(world.get_block_world(15, 10, 8) == I.STONE, "placement displaces flowing water")
	world.player.free()
	world.player = null
	tick(50)
	check(world.get_block_world(14, 10, 8) == I.WATER, "dam preserves source")
	check(world._flow.levels.is_empty() and world._flow.pending.is_empty(), "dam drains to idle")
	check(world.get_block_world(16, 8, 8) == I.AIR, "reload did not promote flow to source")
	check(WorldGen.column_height(restored, 16, 8) == 3, "recession restores floor height")
	await capture("dam")
	check_source_support()
	# Source is across an unloaded region edge. Don't generate the neighbor.
	world.edit_block(0, 4, 8, I.SAND)
	world._break_mine(Vector3i(0, 4, 8), I.SAND)
	tick(3)
	check(world.regions.size() == 1, "front does not load terrain")
	var west := MT._blank_rd()
	west.rx = -1
	west.seed = world._cfg_seed
	WorldGen.set_block(west, 255, 4, 8, I.WATER)
	WorldGen.set_block(west, 255, 3, 8, I.STONE)
	world._register_region(Vector2i.LEFT, west, "given")
	tick(12)
	check(world.get_block_world(0, 4, 8) == I.WATER, "late seam resumes")
	world.load_radius = 0
	world.unload_margin = 0
	world.mesh_radius_blocks = 18
	world.position.x = -1
	world._queue_region_cols(Vector2i.ZERO)
	tick(1)
	check(not world._flow.levels.has(Vector3i(0, 4, 8)) and not world.regions.has(Vector2i.ZERO), "evict flow on unload")
	world.edit_block(-1, 4, 8, I.STONE)
	tick(2)
	world.position.x = 0
	world._anchor = Vector2i.ZERO
	world.mesh_radius_blocks = 0
	var returned := world._load_or_gen_cell(0, 0)
	world._register_region(Vector2i.ZERO, returned, world._last_src)
	check(WorldGen.column_height(returned, 16, 8) == 3, "reload preserves drained height")
	check(world._last_src == "disk" and world.get_block_world(0, 4, 8) == I.WATER, "unloaded snapshot restored")
	tick(12)
	check(world.get_block_world(0, 4, 8) == I.AIR, "cross-region source cutoff")
	# Off-screen updates must not synchronously mount terrain. An in-flight
	# first mount invalidated by a wave must still converge, not leave a hole.
	var far := Vector2i(5, 5)
	var stale := {"wk": far, "cell": Vector2i.ZERO, "stamp": 0, "ec": world._edit_counter, "slot": {}}
	WorldGen.set_block(returned, 84, 4, 84, I.WATER)
	world._flow.edited(world, Vector3i(84, 4, 84), I.AIR, I.WATER)
	tick(1)
	check(not world._cols.has(far), "flow avoids remote mount")
	world._apply_col(stale)
	check(world._colq_set.has(far), "stale first mesh retried")
	tick(30)
	var initial := world._cols.size()
	for i in 500:
		world._flow.pending[Vector3i(100, i % 100, 100 + i / 100)] = true
	var start := Time.get_ticks_usec()
	tick(1)
	print("FLOW_STEP_US ", Time.get_ticks_usec() - start)
	check(world._flow.pending.size() == 500 - world._flow.BUDGET, "bounded step")
	tick(6)
	check(world._flow.pending.is_empty() and world._cols.size() == initial, "idle without extra mounts")
	world.free()
	WorldRoot.worlds_ref = {}
	if not failed:
		print("WATER_FLOW_OK")
	quit(int(failed))