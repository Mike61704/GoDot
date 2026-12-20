extends RefCounted
## Player-built meshes only. Never claim generated village props or the preview.
const Audio = preload("res://scripts/play_audio.gd")
const Home = preload("res://scripts/homestead.gd")
var target: MeshInstance3D
var progress := 0.0
var finished := false

func reset() -> void:
	target = null
	progress = 0.0
	finished = false

# Like Shift+F, include pieces without physics bodies (rugs, plants, etc.).
# Clip against the mining ray, which also stops at plants and torches.
func aim(decor, cam: Camera3D, limit: float) -> Dictionary:
	var eye := cam.global_position
	var direction := -cam.global_basis.z
	var found := {}
	for key in decor.pieces:
		var item: MeshInstance3D = decor.pieces[key]
		var box := item.global_transform * item.mesh.get_aabb()
		var hit = eye if box.has_point(eye) else box.intersects_ray(eye, direction)
		if hit != null and eye.distance_to(hit) < limit:
			limit = eye.distance_to(hit)
			found = {"key":key, "dist":limit, "point":hit}
	if not found.is_empty() and limit > .001:
		# Voxel DDA cannot see a scene collider such as a village wall.
		var ray := PhysicsRayQueryParameters3D.create(eye, found.point)
		ray.exclude = [decor.world.player.get_rid()]
		var obstacle := cam.get_world_3d().direct_space_state.intersect_ray(ray)
		if not obstacle.is_empty() and not decor.pieces[found.key].is_ancestor_of(obstacle.collider):
			found = {"dist": eye.distance_to(obstacle.position)}
	return found

func mine(live, hit: Dictionary, delta: float) -> void:
	var world = live.world
	var inv: PlayerInventory = world._inventory
	var key: String = hit.key
	var item: MeshInstance3D = live.decor.pieces[key]
	if target != item:
		target = item
		progress = 0.0
	var id := int(live.decor.records[key][0])
	# Either prying with a pick or chopping with an axe speeds disassembly.
	var tool := inv.selected_id()
	var profile := Blocks.Id.STONE if Items.prop(tool, "tool", {}).get("target") == "pickaxe" else Blocks.Id.PLANKS
	progress += delta / Items.mining_seconds(profile, tool)
	if not inv.is_creative() and progress < .999999:
		if world._swing.struck:
			Audio.emit(world, world._mine_sound(profile, false), hit.point)
		return
	# Consume this hold even on refusal: don't spam messages or mine behind it.
	finished = true
	if Home.has_contents(live, key):
		live.say("Collect furnace output before pickup" if inv.kilns.has(key) else "Empty storage before pickup")
	elif item.has_meta("moving"):
		live.say("Wait until it stops moving")
	elif live.decor.take(key):
		live.save()
		live.say("Picked up " + Items.item_name(id))
		Audio.emit(world, world._mine_sound(profile, true), hit.point)
	else:
		live.say("Inventory full")
