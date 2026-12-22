extends RefCounted
## Stable-yard conversions. Existing inventory slots own all the state.
const Audio = preload("res://scripts/play_audio.gd")
const JOBS := {
	625: {"held":401, "cost":{401:1}, "give":{Blocks.Id.WATER:1,400:1},
		"action":"Empty Water Bucket", "result":"Loose water + Bucket", "cue":"water.splash"},
	626: {"held":539, "cost":{539:1}, "give":{642:2},
		"action":"Split Hay Bale", "result":"2 Horse Feed", "cue":"trail.lasso"},
	627: {"held":311, "cost":{311:2,100:2}, "give":{640:1},
		"action":"Bind 2 Leather + 2 Sticks", "result":"Saddle", "cue":"trail.saddle"},
}

static func hint(live, p: Vector3, use: bool) -> String:
	var decor = live.decor
	if decor.pieces.is_empty() or Input.is_key_pressed(KEY_SHIFT): return ""
	var world = live.world
	var cam := world.player.get_node_or_null("Camera3D") as Camera3D
	if not cam or not cam.is_inside_tree(): return ""
	var reach: float = WorldRoot.raycast_voxel(cam.global_position, -cam.global_basis.z, 4).get("dist", 4.0)
	var hit: Dictionary = world._dismantle.aim(decor, cam, reach)
	if not hit.has("key") or p.distance_to(hit.point) > 6: return ""
	var record: Array = decor.records.get(hit.key, [])
	if record.is_empty(): return ""
	var id = record[0]
	if not (id is int or id is float) or not is_finite(id) or floor(id) != id or not JOBS.has(int(id)): return ""
	if world._inventory.kilns.has(hit.key): return "" # Preserve paid batch recovery.
	var job: Dictionary = JOBS[int(id)]
	var inv: PlayerInventory = world._inventory
	var touch: bool = world.player.touch_mode
	var bind := "Interact" if touch else OS.get_keycode_string(Bindings.key("interact"))
	var pickup := "" if touch else "   Shift+%s   Pick up" % bind
	var refusal := ""
	if inv.selected_id() != job.held:
		refusal = "Hold %s for %s" % [Items.item_name(job.held), job.result]
	elif not inv.is_creative():
		for mat in job.cost:
			if not inv.has(mat, job.cost[mat]):
				refusal = "Need %d × %s" % [job.cost[mat], Items.item_name(mat)]
				break
	if not refusal.is_empty():
		if use: live.say(refusal)
		return refusal + pickup
	if use:
		if not _exchange(inv, job):
			live.say("Inventory full")
		else:
			live.save()
			live.say(job.result)
			Audio.emit(live.field, job.cue, hit.point)
	return "%s   %s → %s%s" % [bind, job.action, job.result, pickup]

static func _exchange(inv: PlayerInventory, job: Dictionary) -> bool:
	var before := inv.snapshot_slots()
	if not inv.is_creative():
		for mat in job.cost:
			if not inv.remove(mat, job.cost[mat]):
				inv.restore_slots(before)
				return false
	for product in job.give:
		if inv.add(product, job.give[product]) != job.give[product]:
			inv.restore_slots(before)
			return false
	return true
