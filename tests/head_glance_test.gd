extends SceneTree

const Animals = preload("res://scripts/fauna.gd")
const People = preload("res://scripts/townsfolk.gd")
var failed := false

func _initialize() -> void:
	const Glance = preload("res://scripts/head_glance.gd")
	for group in ["animal", "town"]:
		var starts := {}
		for id in 4:
			var body := Animals.create("deer") if group == "animal" else People.create("farmer", 12, id)
			if group == "town":
				body.task = 0
			var actor := {"node":body, "key":group+str(id), "group":group}
			var head := body.find_child("Head", true, false) as Node3D
			body.rotation.y = 1.3
			var initial := body.transform
			var target := Vector3(3,0,-3) if group == "animal" else Vector3(3,0,3)
			var first := -1
			var peak := 0.0
			var last := 0.0
			for frame in 130:
				Glance.update(actor, initial * target, .05, frame >= 20)
				if group == "animal":
					Animals.pose(body, .5, 0, .7)
				else:
					body.pose(.5)
				var yaw := head.rotation.y
				if yaw > .01 and first < 0:
					first = frame
				peak = maxf(peak, yaw)
				check(absf(last-yaw) < .3, "abrupt turn")
				last = yaw
				if frame >= 118:
					check(absf(yaw) < .01, "staring during cooldown")
			check(first >= 59 and first < 92 and peak > .35 and peak < .95, group+" delayed glance")
			starts[first] = true
			check(body.transform == initial, "root moved")
			body.free()
		check(starts.size() > 1, group+" staggered reactions")
	if not failed:
		print("HEAD_GLANCE_OK")
	quit(1 if failed else 0)

func check(ok: bool, message: String) -> void:
	if not ok and not failed:
		push_error(message)
		failed = true
