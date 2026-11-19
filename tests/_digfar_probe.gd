extends SceneTree
## _digfar_probe.gd — reproduce Mike's playtest: walk/tp east, dig via the
## exact production chain (raycast_voxel from eye height + _apply_ray_edit
## logic), report every miss with full context. Headless.

func _init() -> void:
	var wr := load("res://scripts/world_root.gd")
	var blocks := load("res://scripts/blocks.gd")
	var root: Node = load("res://scenes/world.tscn").instantiate()
	get_root().add_child(root)
	for i in 2000:
		await process_frame
		if root.has_method("stream_stats") and bool(root.stream_stats().get("boot_done", false)):
			break
	print("BOOT stats=", root.stream_stats().get("boot_done"), " anchor=", root.stream_stats().get("anchor"))
	var player = root.player
	var fails := 0
	var oks := 0
	for x_target in [25, 60, 120, 200, 300, 500, 1000]:
		await _move_to(root, player, x_target)
		var eye: Vector3 = player.global_position + Vector3(0, 0.75, 0)
		print("POS x=%d y=%.1f floor=%s anchor=%s pending=%s/%s" % [x_target, player.global_position.y, str(player.is_on_floor()), str(root.stream_stats().get("anchor")), str(root.stream_stats().get("pending_gen")), str(root.stream_stats().get("pending_cols"))])
		for pitch in [-12.0, -35.0, -65.0]:
			var dir: Vector3 = Vector3(1.0, tan(deg_to_rad(pitch)), 0.0).normalized()
			var hit: Dictionary = wr.raycast_voxel(eye, dir, 7.0)
			var tag := "x=%d pitch=%.0f" % [x_target, pitch]
			if hit.is_empty():
				# widen: is it a reach problem or a blind-world problem?
				var wide: Dictionary = wr.raycast_voxel(eye, dir, 40.0)
				var deep: Dictionary = wr.raycast_voxel(eye, dir, 300.0)
				print("MISS  %s  reach5=miss reach40=%s reach300=%s" % [tag,
					str(not wide.is_empty()), str(not deep.is_empty())])
				fails += 1
				continue
			var b: Vector3i = hit["block"]
			var before := int(root.get_block_world(b.x, b.y, b.z))
			root.edit_block(b.x, b.y, b.z, blocks.Id.AIR)
			var after := int(root.get_block_world(b.x, b.y, b.z))
			if after == blocks.Id.AIR:
				oks += 1
				if oks % 5 == 1: print("OK    %s cell=%s d=%.1f" % [tag, str(b), hit["dist"]])
			else:
				print("EDITNOOP %s cell=%s before=%d after=%d" % [tag, str(b), before, after])
				fails += 1
	print("DIGFAR_PROBE_DONE fails=%d oks=%d" % [fails, oks])
	quit(0 if fails == 0 else 1)


func _move_to(root: Node, player: Node, tx: int) -> void:
	var p: Vector3 = player.global_position
	if absf(p.x - float(tx)) < 4.0:
		return
	player.global_position = Vector3(float(tx), 100.0, p.z)
	for i in 4000:
		await process_frame
		if root.has_method("stream_stats") and bool(root.stream_stats().get("boot_done", false)):
			var st: Dictionary = root.stream_stats()
			if float(st.get("pending_cols", 9)) == 0.0 and float(st.get("pending_gen", 9)) == 0.0:
				# let the player settle onto ground
				if player.is_on_floor() or i > 1200:
					break
		await process_frame
	await process_frame
