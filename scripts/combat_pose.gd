extends RefCounted

# Apply after the ordinary idle pose. +Z is forward on both rigs.
static func apply(actor:Node3D,rig:Node3D) -> void:
	if not actor.has_meta("swing_start"): return
	var t:float = (actor.get_parent().clock - actor.get_meta("swing_start"))*.24/actor.get_meta("windup",.24)
	var arm := rig.get_node_or_null("RightArm") as Node3D
	var raise := smoothstep(0,.16,t)
	var cut := smoothstep(.16,.28,t)
	var recover := 1.0-smoothstep(.28,.57,t)
	if arm: arm.rotation.x = (-2.55*raise+1.83*cut)*recover
	if "torso" in actor:
		rig.get_node("LeftArm").rotation.x = (-.55*raise-.7*cut)*recover
		rig.rotation.y = (.42*raise-.87*cut)*recover
	rig.rotation.x = (-.16*raise+.49*cut)*recover
	if t>=.57: actor.remove_meta("swing_start")
