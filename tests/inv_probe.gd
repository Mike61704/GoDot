extends SceneTree

func _initialize() -> void:
	var inv := PlayerInventory.new()
	inv.ensure_ready()  # raw new(): no _ready without add_child (M10 trap)
	inv.add(Blocks.Id.DIRT, 100)  # 64 + 36 across slots
	print("INV_PROBE dirt=%d slots_used=%d" % [inv.count_of(Blocks.Id.DIRT), inv.save_data()["slots"].size()])
	print("INV_PROBE remove99=%s left=%d" % [str(inv.remove(Blocks.Id.DIRT, 99)), inv.count_of(Blocks.Id.DIRT)])
	print("INV_PROBE place_sapling=%s" % str(inv.consume_place(PlayerInventory.ID_SAPLING)))
	var rolls: Array = []
	for c in [Vector3i(1, 2, 3), Vector3i(-40, 61, 17), Vector3i(0, 0, 0)]:
		rolls.append(PlayerInventory.drop_roll(Blocks.Id.LEAF, c))
	print("INV_PROBE rolls=%s" % str(rolls))
	print("INV_PROBE drops grass=%s leaf_hi=%s water=%s" % [str(PlayerInventory.resolve_drop(Blocks.Id.GRASS, Vector3i(5, 60, 7))), str(PlayerInventory.resolve_drop(Blocks.Id.LEAF, Vector3i(3, 63, 3))), str(PlayerInventory.resolve_drop(Blocks.Id.WATER, Vector3i(9, 60, 9)))])
	# 200-leaf sanity: sapling rate should land near 20% (band 8-32%:
	# honest statistical smoke, the EXACT determinism proof is the 2-proc gate)
	var sap := 0
	for i in 200:
		if PlayerInventory.resolve_drop(Blocks.Id.LEAF, Vector3i(i, 63, 777))[0] == PlayerInventory.ID_SAPLING:
			sap += 1
	print("INV_PROBE leaf_200 saplings=%d" % sap)
	var col8: Color = Blocks.color(8)
	print("INV_PROBE color8=%.2f,%.2f,%.2f" % [col8.r, col8.g, col8.b])
	# (INV_PROBE k-lines dropped 11-20: hand-rolled splitmix replaced by
	# verbatim WorldGen._hash2 reuse — no constants to self-proof here.)
	var d := inv.save_data()
	var inv2 := PlayerInventory.new()
	inv2.ensure_ready()
	inv2.load_data(d)
	print("INV_PROBE roundtrip_equal=%s" % str(inv2.save_data() == d))
	inv.free(); inv2.free()
	print("INV_PROBE_DONE")
	quit(0)
