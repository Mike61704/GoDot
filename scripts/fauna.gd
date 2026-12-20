extends RefCounted
## Model library. +X forward. Pose angles are local to the authored joint.
const SPECIES := ["horse","cow","sheep","pig","deer","wolf","dog","rabbit","chicken","robin"]


static func create(species: String) -> Node3D:
	if species not in SPECIES:
		return null
	var scene := load("res://assets/models/fauna_"+species+".glb") as PackedScene
	if not scene:
		return null
	var root := scene.instantiate() as Node3D
	# Godot may insert a scene wrapper above the glTF root.
	if not root.has_node("Body") and root.get_child_count() == 1:
		var model := root.get_child(0) as Node3D
		root.remove_child(model)
		root.free()
		return model
	return root


static func pose(animal: Node3D, phase: float, stride := 0.0, feeding := 0.0) -> void:
	var body := animal.get_node("Body")
	var wave := sin(phase)
	var neck := body.get_node("Neck")
	if animal.has_meta(&"head_glance"):
		var glance = animal.get_meta(&"head_glance")
		feeding *= 1.0 - glance.weight
		neck.get_node("Head").rotation.y = glance.yaw * glance.weight
	neck.rotation.z = -feeding * 1.12 + .045 * stride * wave
	neck.get_node("Head").rotation.z = -.34 * feeding
	body.get_node("Tail").rotation.y = .24 * wave
	for side in ["Left","Right"]:
		var sign_side := 1.0 if side == "Left" else -1.0
		var swing := wave * stride * sign_side
		if body.has_node("Wing"+side):
			body.get_node("Wing"+side).rotation.x = -sign_side * stride * (.76 + .68 * wave)
			body.get_node("Leg"+side).rotation.z = .48 * swing
		else:
			for end in ["Front","Rear"]:
				var joint: String = end+side
				var leg := body.get_node(joint)
				var direction := 1.0 if end == "Front" else -1.0
				leg.rotation.z = swing * direction * .46
				var lift := maxf(0,cos(phase)*direction*sign_side)
				leg.get_node(joint+"Lower").rotation.z = -lift * stride * .52
