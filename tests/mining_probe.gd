extends SceneTree
## Exercise the same mining calculations as WorldRoot, including tool switches.
func _initialize() -> void:
	var ok := true
	for id in range(1,Blocks.COUNT):
		var hand := Items.mining_seconds(id,0)
		ok = ok and (hand > 0 if id != Blocks.Id.WATER else hand < 0)
		if id == Blocks.Id.WATER:
			continue
		ok = ok and Blocks.particle_count(id) > 0
		if Blocks.is_opaque(id):
			ok = ok and TexturesPBR.FACES_PBR.has(id)
		for tool in range(101,116):
			var t := Items.mining_seconds(id,tool)
			var matches: bool = Items.prop(tool,"tool",{}).get("target","") == Blocks.required_tool(id)
			ok = ok and (t < hand if matches else t == hand)
		var drop := ItemDrop.new()
		drop.setup(id,1,Vector3.ZERO)
		ok = ok and drop._mesh.mesh.surface_get_material(0).albedo_texture != null
		drop.free()
	var stone := Blocks.Id.STONE
	var iron := Items.mining_seconds(stone,103)
	ok = ok and iron > 1.1 and iron < Items.mining_seconds(stone,102)
	ok = ok and Items.mining_seconds(stone,0) > 3 * Items.mining_seconds(Blocks.Id.DIRT,0)
	for ore in [Blocks.Id.COAL_ORE,Blocks.Id.IRON_ORE,Blocks.Id.GOLD_ORE,Blocks.Id.DIAMOND_ORE]:
		ok = ok and Blocks.required_tool(ore) == "pickaxe"
		ok = ok and PlayerInventory.resolve_drop(ore,Vector3i.ZERO) == [ore,1]
	print("MINING_PROBE_RESULT ok=%s stone_hand=%.2f stone_iron=%.2f" % [ok,Blocks.break_time(stone),iron])
	quit(0 if ok else 1)
