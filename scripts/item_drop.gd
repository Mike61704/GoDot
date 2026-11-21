class_name ItemDrop
extends Node3D
## M10 (t_3fe67ef6): Dropped item entity — tiny spinning cube that bobs,
## is attracted to the player within 1.5 m, and is picked up on contact.
##
## Visual: a 0.25 m BoxMesh with the block's atlas tile as its texture.
## Motion: simple bob (sin) + gravity-less float. Within 1.5 m of the
## player, the item lerps toward the player position at a fixed speed.
## Pickup: when within 0.3 m, call WorldRoot.pickup_item() which adds
## to the inventory and frees this node. Plays M8 pickup sound.
##
## Created by WorldRoot.spawn_drop(cell, item_id, count) — NOT instantiated
## from a scene file (code-built like ArmView, CrackOverlay).

const PICKUP_RADIUS := 0.3
const ATTRACT_RADIUS := 1.5
const ATTRACT_SPEED := 8.0
const CUBE_SIZE := Vector3(0.25, 0.25, 0.25)
const BOB_AMP := 0.05
const BOB_FREQ := 2.0
const SPIN_SPEED := 2.5  # rad/s around Y

var item_id := 0
var count := 1
var _age := 0.0
var _mesh: MeshInstance3D = null
var _mat: StandardMaterial3D = null


func setup(block_id: int, drop_count: int) -> void:
	item_id = block_id
	count = drop_count
	_build_mesh()


func _ready() -> void:
	pass  # setup() is called before add_child


func _build_mesh() -> void:
	_mesh = MeshInstance3D.new()
	_mesh.name = "ItemMesh"
	var box := BoxMesh.new()
	box.size = CUBE_SIZE
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Use the block's palette color as albedo (the atlas tile is a texture
	# on the world meshes; for a tiny floating cube, a flat color from the
	# palette reads well enough and avoids texture UV setup on the box).
	_mat.albedo_color = Blocks.color(item_id)
	_mat.roughness = 0.8
	box.material = _mat
	_mesh.mesh = box
	add_child(_mesh)


func _process(delta: float) -> void:
	_age += delta
	if _mesh == null:
		return
	# Spin around Y + bob.
	_mesh.rotation.y = _age * SPIN_SPEED
	_mesh.position.y = BOB_AMP * sin(_age * TAU * BOB_FREQ)


## Called by WorldRoot each physics tick. Returns true if picked up
## (WorldRoot frees this node).
func tick(player_pos: Vector3, player: Node) -> bool:
	var dist := global_position.distance_to(player_pos)
	if dist > ATTRACT_RADIUS:
		return false
	# Within attract range: move toward player.
	var dir := (player_pos - global_position).normalized()
	global_position += dir * ATTRACT_SPEED * 0.016  # ~60 fps step
	if dist < PICKUP_RADIUS:
		return true
	return false
