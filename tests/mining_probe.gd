extends SceneTree
# M13l mining-speed probe: required_tool affinity + the data the inline
# world_root hook divides break_time by. Verifies the tool->block match logic.
func _init() -> void:
	var ok := true
	# 1) required_tool affinity (Minecraft-style)
	var aff := {
		Blocks.Id.STONE: "pickaxe", Blocks.Id.LOG: "axe",
		Blocks.Id.DIRT: "shovel", Blocks.Id.GRASS: "shovel", Blocks.Id.SAND: "shovel",
		Blocks.Id.LEAF: "", Blocks.Id.TORCH: "", Blocks.Id.SAPLING: "",
	}
	for bid in aff:
		var got := Blocks.required_tool(bid)
		var want: String = aff[bid]
		print("T1_TOOL id=%d got=%s want=%s" % [bid, got, want])
		ok = ok and got == want
	# 2) simulate the effective break time for the wooden pickaxe (id 101) on stone
	var bt := Blocks.break_time(Blocks.Id.STONE)  # 1.2
	var tp: Dictionary = Items.prop(101, "tool", {})
	var eff := bt
	if str(tp.get("target", "")) == Blocks.required_tool(Blocks.Id.STONE) and tp.has("speed"):
		eff = bt / maxf(float(tp["speed"]), 1.0)
	print("T2_STONE_PICK bt=%.3f speed=%s target=%s eff=%.3f (want 0.600)" % [bt, str(tp.get("speed")), str(tp.get("target")), eff])
	ok = ok and absf(eff - 0.6) < 0.001  # 1.2 / 2.0 = 0.6
	# 3) bare hand (a block held) => no change
	var hid := Blocks.Id.STONE
	var eff2 := bt
	if Items.is_item(hid) and Items.category(hid) == "tool":
		pass  # a block is not an item-tool
	print("T3_BAREHAND eff=%.3f (want 1.200 unchanged)" % eff2)
	ok = ok and absf(eff2 - 1.2) < 0.001 and not (Items.is_item(hid) and Items.category(hid) == "tool")
	print("MINING_PROBE_RESULT ok=%s" % str(ok))
	quit(0 if ok else 1)
