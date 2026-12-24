class_name ItemDrop
extends Node3D
const Frontier := preload("res://scripts/frontier_assets.gd")
## M10 (t_3fe67ef6): dropped-item entity — tiny spinning cube that bobs,
## gets attracted to the player within 1.5 m, collected on contact.
## Worker WIP re-surfaced by the orchestrator hand-finish (11-20 21:1x;
## worker original preserved at artifacts/m10_worker_wip_item_drop.gd.orig):
##   FIX 1: setup() took (block_id, count) with NO position and NO
##     `collected` member — the host contract (spawn-at-cell, poll-until-
##     picked) was unimplementable; the worker's docstring references
##     WorldRoot.spawn_drop/pickup_item which never existed.
##   FIX 2: _process drove the spin/bob — in headless (gates/probes)
##     _process never ticks => frozen visuals; motion now advances inside
##     tick() so any host drives it explicitly. Windowed look identical
##     (the interactive host ticks at the 60 Hz physics rate anyway).
##   FIX 3: attract step hardcoded 0.016 per call; real delta now
##     (ATTRACT_SPEED is a m/s law).
## Block pickups reuse the actual six terrain faces, including top and bottom.
const Model := preload("res://scripts/block_model.gd")

##
## Contract pinned by tests/inventory_test.gd section 8:
##   setup(item_id, count, pos); tick(delta, player_pos) -> bool collected
## Host (WorldRoot._tick_drops) owns lifetime: collected => grant + free.

const PICKUP_RADIUS := 0.3
const ATTRACT_RADIUS := 1.5
const ATTRACT_SPEED := 8.0        # m/s toward the player
const CUBE_SIZE := Vector3(0.25, 0.25, 0.25)
const BOB_AMP := 0.05
const BOB_FREQ := 2.0
const SPIN_SPEED := 2.5           # rad/s around Y
const GRAVITY := 22.0             # M13e (Mike 11-23: "the smaller block just
                                  # hovers in the air ... everything should
                                  # have gravity"): m/s^2 downward fall
const REST_OFFSET := 0.18         # drop center rests this far above the solid

var item_id := 0
var count := 1
var collected := false            # host polls, then grants + queue_free
var _age := 0.0
var record: Dictionary = {}
var _launch: Vector3
const FLIGHT := .33

func setup_toss(row: Dictionary, start: Vector3) -> void:
	record = row
	_launch = start
	setup(row.id, row.count, start)

var _mesh: MeshInstance3D = null
var _vy := 0.0                    # M13e fall velocity (m/s, downward positive)
var _resting := false             # M13e true once landed on a solid surface


## Call BEFORE add_child (house pattern: mesh parents to this node; the
## position set here is authoritative at mount).
func setup(p_item_id: int, p_count: int, pos: Vector3) -> void:
	item_id = p_item_id
	count = maxi(1, p_count)
	# LOCAL position (not global): reads/writes of global_position on an
	# OFF-TREE node throw "Condition !is_inside_tree()" every call (proven
	# 11-20 21:24 gate run). Hosts mount drops under world_root AT ORIGIN,
	# where local == world by the M9 origin law; the headless probe node
	# has no parent and treats local == world directly.
	position = pos
	_build_mesh()


func _build_mesh() -> void:
	_mesh = MeshInstance3D.new()
	_mesh.name = "ItemMesh"
	if Items.is_block(item_id):
		_mesh.mesh = Model.cube(item_id)
		_mesh.scale = CUBE_SIZE
		_mesh.rotation.x = .06
	elif Frontier.model(item_id):
		var part := MeshInstance3D.new()
		part.mesh = Frontier.model(item_id)
		Frontier.fit(part, .32)
		_mesh.add_child(part)
	else:
		var icon := QuadMesh.new()
		icon.size = Vector2(.32,.32)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_texture = Items.icon(item_id)
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		icon.material = mat
		_mesh.mesh = icon
	add_child(_mesh)


## Host-driven per physics tick (NO _process: interactive drops are ticked
## from WorldRoot._m9_tick; headless probes call this directly). Spin +
## bob + attract + pickup in one place so sim == visuals == collection
## under ANY host.
func tick(delta: float, player_pos: Vector3, ground_top: float = -1.0e9) -> bool:
	if collected:
		return true
	_age += delta
	if _mesh != null:
		_mesh.rotation.y = _age * SPIN_SPEED
		_mesh.position.y = BOB_AMP * sin(_age * TAU * BOB_FREQ)
	var host := get_parent() as WorldRoot
	var inv := host._inventory if host != null else null
	if not record.is_empty():
		if _age - delta < FLIGHT:
			var t := minf(1.0, _age / FLIGHT)
			position = _launch.lerp(Vector3(record.x,record.y,record.z), t)
			position.y += .18 * sin(PI*t)
			return false
		# An unloaded chunk has no ground sample. Never recycle saved loot.
		if ground_top == -1000.0: return false
	# M13e gravity: fall until the solid surface below is reached, then rest.
	# ground_top is the world Y of the top face of the first solid under the
	# drop (host computes it via raycast_voxel). Default -1e9 => no world
	# sample (headless probes) => no fall, preserving the pinned 2-arg
	# contract (inventory_test section 8 calls tick(delta, player_pos)).
	# A landing is temporary: mining the next layer down can remove the
	# support under every earlier pickup in this column.
	if ground_top > -1.0e8 and position.y > ground_top + REST_OFFSET + 0.001:
		_resting = false
	if not _resting and ground_top > -1.0e8:
		_vy += GRAVITY * delta
		var rest_y: float = ground_top + REST_OFFSET
		var ny: float = position.y - _vy * delta
		if ny <= rest_y:
			position.y = rest_y
			_vy = 0.0
			_resting = true
		else:
			position.y = ny
	var dist := position.distance_to(player_pos)
	if dist <= ATTRACT_RADIUS:
		# Host grants the entire stack and frees immediately on collected.
		if inv != null and not inv.fits(item_id, count): return false
		if not record.is_empty() and (_age < 1.25 or inv == null or inv.is_creative() or host.player.inventory_open): return false
		if dist <= PICKUP_RADIUS:
			if not record.is_empty():
				inv.ground_stacks.erase(record)

			collected = true
			return true
		var dir := (player_pos - position).normalized()
		position += dir * ATTRACT_SPEED * delta
	return collected