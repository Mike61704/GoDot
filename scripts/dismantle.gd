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

# The tool sets mining speed and impact audio, not what the piece is made of.
func _chip_material(id: int) -> int:
	for recipe in Recipes.all_recipes():
		if int(recipe.output.id) != id: continue
		for ingredient in recipe.inputs:
			var block := int(ingredient.id)
			if block > 0 and block < Blocks.COUNT and Blocks.is_solid(block):
				return block
	return Blocks.Id.PLANKS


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
	# Refusals consume the hold immediately, including when the state changes
	# mid-swing. Never crack an occupied container or mine through it.
	var refusal := ""
	if Home.has_contents(live, key):
		refusal = "Collect furnace output before pickup" if inv.kilns.has(key) else "Empty storage before pickup"
	elif item.has_meta("moving"):
		refusal = "Wait until it stops moving"
	elif not inv.is_creative() and not inv.fits(id,1):
		refusal = "Inventory full"
	progress += delta / Items.mining_seconds(profile, tool)
	if refusal.is_empty() and not inv.is_creative() and progress < .999999:
		if world._crack:
			world._crack.cover(item)
			world._crack.set_progress(progress)
		if world._swing.struck:
			Audio.emit(world, world._mine_sound(profile, false), hit.point)
		return
	finished = true
	progress = 0
	if world._crack: world._crack.set_progress(0)
	if not refusal.is_empty():
		live.say(refusal)
	elif live.decor.take(key):
		if world._particles:
			world._particles.burst_at(hit.point, Vector3.UP, _chip_material(id), 18)
		live.save()
		live.say("Picked up " + Items.item_name(id))
		Audio.emit(world, world._mine_sound(profile, true), hit.point)
	else:
		live.say("Inventory full")
