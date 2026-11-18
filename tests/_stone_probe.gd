extends SceneTree
## Throwaway probe v6 (M3a2 t_8fa5ff84): PHYSICS-ray hunt for the best
## VISIBLE lit stone patch — the exact collision the renderer uses, so no
## hand-geometry mistakes. Full-region WorldRoot mounts in _initialize
## (build synchronous in its _ready); battery runs on physics tick 2.
## Prints STONEPROBE_OK stand + yaw/pitch RADIANS (player.rotation.y /
## cam.rotation.x conventions straight from capture_view.gd).

var wr = null
var _ticks := 0


func _initialize() -> void:
	var WRG = preload("res://scripts/world_root.gd")
	wr = WRG.new()
	var wwin: Array[int] = [0, 16, 0, 16]
	wr.walk_window = wwin
	wr.scripted_drive = true
	wr.make_player = false
	root.add_child(wr)  # _ready runs now: rd + all chunk colliders


func _physics_process(_dt: float) -> bool:
	_ticks += 1
	if _ticks < 3:
		return false  # keep running; let the space sync a couple of steps
	_hunt()
	return true  # MainLoop bool: true = exit after this frame


func _process(_dt: float) -> bool:
	return false


func _hunt() -> void:
	print("HUNT_BEGIN")
	var rd = wr.rd
	var space = wr.get_world_3d().direct_space_state
	var sun_n := Vector3(-0.574, 0.671, 0.470)  # -sun_dir (rot -55,-35,0)
	var best: Array = []
	for x in range(2, 254, 4):
		if x % 32 == 2:
			print("HUNT_PROGRESS x=%d best=%d" % [x, best.size()])
		for z in range(2, 254, 4):
			var gt := WorldGen.top_solid(rd, x, z)
			if gt < 0 or WorldGen.block_at(rd, x, gt, z) != Blocks.Id.GRASS:
				continue
			if WorldGen.block_at(rd, x, gt + 1, z) != Blocks.Id.AIR \
					or WorldGen.block_at(rd, x, gt + 2, z) != Blocks.Id.AIR:
				continue
			var eye := Vector3(x + 0.5, float(gt) + 1.85, z + 0.5)
			for yi in range(8):
				var yaw := deg_to_rad(float(yi) * 45.0)
				var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
				for pi in range(9):
					var pitch := deg_to_rad(-60.0 + float(pi) * 7.5)
					var dirv := (fwd * cos(pitch) + Vector3.UP * sin(pitch)).normalized()
					var rq := PhysicsRayQueryParameters3D.create(eye, eye + dirv * 30.0)
					rq.collide_with_areas = false
					var hit: Dictionary = space.intersect_ray(rq)
					if hit.is_empty():
						continue
					var hp: Vector3 = hit["position"]
					var dist := eye.distance_to(hp)
					if dist > 8.0 or dist < 0.8:
						continue
					var inb := hp + dirv * 0.06
					if WorldGen.block_at(rd, int(floor(inb.x)), int(floor(inb.y)), int(floor(inb.z))) != Blocks.Id.STONE:
						continue
					var nrm: Vector3 = hit["normal"]
					var ndl: float = nrm.dot(sun_n)
					if ndl <= 0.30:
						continue
					# patch spread: >=3 of 4 offset rays must stay on stone
					var rt := dirv.cross(Vector3.UP).normalized()
					var dn := rt.cross(dirv).normalized()
					var cnt := 0
					for offv in [rt * 0.8, rt * -0.8, dn * 0.8, dn * -0.8]:
						var off: Vector3 = offv
						var dv: Vector3 = (hp + off - eye).normalized()
						var q2 := PhysicsRayQueryParameters3D.create(eye, eye + dv * (dist + 1.5))
						q2.collide_with_areas = false
						var h2: Dictionary = space.intersect_ray(q2)
						if h2.is_empty():
							continue
						var p2: Vector3 = h2["position"]
						var inb2: Vector3 = p2 + dv * 0.06
						if WorldGen.block_at(rd, int(floor(inb2.x)), int(floor(inb2.y)), int(floor(inb2.z))) == Blocks.Id.STONE:
							cnt += 1
					if cnt < 3:
						continue
					# apparent patch width in px (1440p, 75 deg vertical FOV)
					var pxh: float = 1.6 / dist * (1440.0 / (2.0 * tan(deg_to_rad(37.5))))
					if pxh < 90.0:
						continue
					var score: float = pxh * ndl
					best.append([score, eye.x, eye.y, eye.z, yaw, pitch, dist, nrm.x, nrm.y, nrm.z])
					if best.size() > 48:
						best.sort_custom(func(a, b): return a[0] > b[0])
						best.resize(24)
	best.sort_custom(func(a, b): return a[0] > b[0])
	for i in mini(6, best.size()):
		var e = best[i]
		print("cand %d score=%.1f eye=(%.2f,%.2f,%.2f) yaw=%.4f pitch=%.4f dist=%.2f nrm=(%.2f,%.2f,%.2f)" % [
			i, e[0], e[1], e[2], e[3], e[4], e[5], e[6], e[7], e[8], e[9]])
	if best.size() > 0:
		var e = best[0]
		print("STONEPROBE_OK stand=(%.2f, %.2f, %.2f) yaw=%.4f pitch=%.4f dist=%.2f score=%.1f" % [
			e[1], e[2], e[3], e[4], e[5], e[6], e[0]])
	else:
		print("STONEPROBE_NOT_FOUND")
