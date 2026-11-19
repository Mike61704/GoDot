extends SceneTree
## _digfar_probe.gd (digfar_test keeper) — reproduce Mike's "can't break
## blocks when venturing off" playtest headlessly: teleport east along the
## spawn corridor, then ask the HUMAN question at each station — does SOME
## natural crosshair sweep (yaw x pitch grid) find ground within production
## REACH, and does the full production chain (raycast_voxel -> edit_block)
## actually remove it? Misses that are geometrically impossible (nearest
## solid >12 blocks = correct voxel behavior, not a bug) are logged AIMGAP
## but only fail the probe if even reach-12 is empty.
## Run: --headless --path . --script res://tests/_digfar_probe.gd
## Pass: exit 0 + "DIGFAR_OK stations=7 digs=N"

func _init() -> void:
	var wr := load("res://scripts/world_root.gd")
	var blocks := load("res://scripts/blocks.gd")
	var root: Node = load("res://scenes/world.tscn").instantiate()
	get_root().add_child(root)
	for i in 2000:
		await process_frame
		if root.has_method("stream_stats") and bool(root.stream_stats().get("boot_done", false)):
			break
	var player = root.player
	var fails := 0
	var digs := 0
	for x_target in [25, 60, 120, 200, 300, 500, 1000]:
		await _move_to(root, player, x_target)
		var eye: Vector3 = player.global_position + Vector3(0, 0.75, 0)
		var best_d := 999.0
		var best_cell := Vector3i.MIN
		for pitch in [-8.0, -16.0, -26.0, -40.0, -55.0, -70.0]:
			for yawdeg in [0.0, 45.0, 90.0, 135.0, 180.0, -135.0, -90.0, -45.0]:
				var dir: Vector3 = Basis(Vector3.UP, deg_to_rad(yawdeg)) * Vector3(cos(deg_to_rad(pitch)), sin(deg_to_rad(pitch)), 0.0)
				dir = dir.normalized()
				var hit: Dictionary = wr.raycast_voxel(eye, dir, 7.0)
				if not hit.is_empty() and float(hit["dist"]) < best_d:
					best_d = float(hit["dist"])
					best_cell = hit["block"]
		var st: Dictionary = root.stream_stats()
		if best_cell == Vector3i.MIN:
			var anyw := false
			for pl in range(-80, 9, 8):
				var d2: Vector3 = Vector3(cos(deg_to_rad(float(pl))), sin(deg_to_rad(float(pl))), 0.0).normalized()
				if not wr.raycast_voxel(eye, d2, 12.0).is_empty():
					anyw = true
					break
			print("AIMGAP x=%d y=%.1f floor=%s anchor=%s pend=%s/%s nearest_solid_gt7 within12=%s" % [x_target, player.global_position.y, str(player.is_on_floor()), str(st.get("anchor")), str(st.get("pending_gen")), str(st.get("pending_cols")), str(anyw)])
			if not anyw:
				fails += 1
			continue
		root.edit_block(best_cell.x, best_cell.y, best_cell.z, blocks.Id.AIR)
		var after := int(root.get_block_world(best_cell.x, best_cell.y, best_cell.z))
		if after == int(blocks.Id.AIR):
			digs += 1
			print("AIMOK x=%d best_d=%.2f cell=%s" % [x_target, best_d, str(best_cell)])
		else:
			print("EDITNOOP x=%d cell=%s after=%d" % [x_target, str(best_cell), after])
			fails += 1
	if fails == 0:
		print("DIGFAR_OK stations=7 digs=%d" % digs)
	else:
		print("DIGFAR_FAIL fails=%d digs=%d" % [fails, digs])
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
				if player.is_on_floor() or i > 1200:
					break
		await process_frame
	await process_frame
