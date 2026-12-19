extends SceneTree

func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var arm := ArmView.new()
	arm.setup()
	root.add_child(arm)
	var poses: Array[Transform3D] = []
	var axe := Items.props(108)
	axe["held_scene"] = "res://assets/vendor/voxel_survival_camp/GLB/axe.glb"
	for id in [103,108]:
		arm.set_held_item(id)
		var mount := arm._held.get_node_or_null("ToolMount") as Node3D
		if not mount:
			fail("missing 3D model for %d" % id)
			return
		var local := mount.transform
		var rest := arm._arm_root.transform
		for i in 35:
			arm.tick_swing(1.0/60,0,i<21)
			var pose := arm._arm_root.transform
			if mount.transform != local or arm._held.transform != Transform3D.IDENTITY:
				fail("grip drift")
				return
			if id == 103:
				poses.append(pose)
			elif not pose.is_equal_approx(poses[i]):
				fail("tool-dependent pose")
				return
		if not rest.is_equal_approx(arm._arm_root.transform) or poses[17].origin.z >= rest.origin.z - .1:
			fail("missing extension or recovery")
			return
	axe.erase("held_scene")
	arm.set_held_item(113)
	if not arm._held.get_child(0) is MeshInstance3D:
		fail("missing sprite fallback")
		return
	arm.set_held_item(116)
	if not arm._torch.visible or arm._held.visible:
		fail("torch swap")
		return
	arm.set_held_item(0)
	if arm._torch.visible or arm._held.visible:
		fail("empty hand")
		return
	print("GRIP_OK models=2 poses=35 fallback=ok torch=ok")
	quit()


func fail(reason: String) -> void:
	push_error(reason)
	quit(1)
