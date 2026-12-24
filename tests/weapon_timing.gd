extends SceneTree

# Contact, end of swing and end of cooldown in 60 Hz physics ticks.
const CASES := {
	103: [18, 21, 34], 566: [8, 12, 19], 202: [15, 19, 30], 582: [15, 19, 30],
	562: [15, 19, 31], 563: [21, 26, 42], 564: [24, 30, 49],
	565: [20, 25, 40], 567: [17, 22, 35], 205: [19, 23, 37],
	571: [11, 15, 44], 574: [16, 20, 33], 584: [10, 14, 23],
	661: [20, 25, 40], 663: [15, 19, 30],
}
const DT := 1.0 / 60

func _initialize() -> void:
	var swing := ArmSwing.new()
	if not swing.has_method("configure"):
		fail("No weapon timing configuration")
		return
	for id in CASES:
		var times: Array = CASES[id]
		swing.begin_swing()
		for frame in range(1, times[2] + 1):
			swing.call("configure", id)
			var done := swing.tick(DT)
			if swing.struck != (frame == times[0]) or done != (frame == times[1]) or (swing.state() == "idle") != (frame == times[2]):
				fail("Timing mismatch id=%d frame=%d" % [id, frame])
				return
	var arm := ArmView.new()
	arm.setup()
	root.add_child(arm)
	if arm.get_method_argument_count("tick_swing") < 4:
		fail("Arm does not sample the swing clock")
		return
	for id in CASES:
		if id == 103:
			continue
		arm.set_held_item(id)
		swing.configure(id)
		swing.set_held(true)
		swing.begin_swing()
		var hits := 0
		var impact := Transform3D.IDENTITY
		for frame in 2 * CASES[id][2]:
			swing.tick(DT)
			arm.call("tick_swing", DT, 0, swing.is_swinging(), swing)
			var pose := arm._arm_root.transform
			if swing.struck:
				hits += 1
				if pose.origin.z > ArmView.REST.z - .05 or (hits == 2 and not impact.is_equal_approx(pose)):
					fail("Contact not extended or repeat drifted for %d" % id)
					return
				impact = pose
			swing.set_held(hits < 2)
		if hits != 2 or not arm._arm_root.position.is_equal_approx(ArmView.REST):
			fail("Missing repeat or recovery %d" % id)
			return
	if not arm.has_method("set_guarding"):
		fail("No guard pose")
		return
	for id in [568,569,570,583,103]:
		arm.set_held_item(id)
		var idle := arm._arm_root.transform
		arm.call("set_guarding", true)
		arm.tick_swing(.15, 0, false)
		var raised := arm._arm_root.position
		if (raised.x < .17 and raised.y > -.11) != (id != 103):
			fail("Guard should raise only a held shield %d" % id)
			return
		arm.call("set_guarding", false)
		arm.tick_swing(.15, 0, false)
		if not arm._arm_root.transform.is_equal_approx(idle):
			fail("Stuck in guard %d %s vs %s" % [id,idle,arm._arm_root.transform])
			return
	print("WEAPON_TIMING_OK")
	quit()

func fail(reason: String) -> void:
	push_error(reason)
	quit(1)