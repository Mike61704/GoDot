extends SceneTree

func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var arm := ArmView.new()
	arm.setup()
	root.add_child(arm)
	for id in [205,571]:
		arm.set_held_item(id)
		if not arm.has_method("set_draw"):
			print("Missing set_draw")
			quit(1)
			return
		arm.call("set_draw", true, 0.0)
		var arrow := arm._held.find_child("Arrow",true,false) as Node3D
		if not arrow or not arrow.visible:
			print("No loaded arrow ",id)
			quit(1)
			return
		var rest := arm._arm_root.position
		var start := arrow.position
		arm.call("set_draw",true,1.0)
		if arrow.position.z < start.z + .08 or arm._arm_root.position.y < rest.y + .04:
			print("No draw ",id)
			quit(1)
			return
		for cord in ["StringA","StringB"]:
			var strand := arm._held.find_child(cord,true,false) as Node3D
			if not strand or not strand.global_position.is_equal_approx(arrow.global_position):
				print("Detached string ",id)
				quit(1)
				return
		arm.call("set_draw",false,1.0)
		if arrow.visible or not is_equal_approx(arrow.position.z,start.z):
			print("Stale nock ",id)
			quit(1)
			return
	print("HELD_DRAW_OK")
	quit()
