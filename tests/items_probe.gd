extends SceneTree
# M13l item-framework probe: registry load, icons, model specs, block
# auto-registration, inventory holding non-block ids, generic held-item build.
func _init() -> void:
	var ok := true

	# 1) Registry loads the example items from res://items/*.json
	print("I1_STICK name=%s cat=%s stack=%d" % [Items.item_name(100), Items.category(100), Items.stack_size(100)])
	print("I2_PICK name=%s cat=%s speed=%s" % [Items.item_name(101), Items.category(101), str(Items.prop(101, "tool", {}).get("speed"))])
	ok = ok and Items.item_name(100) == "Stick" and Items.category(100) == "material"
	ok = ok and Items.item_name(101) == "Wooden Pickaxe" and Items.category(101) == "tool"

	# 2) Icons decode
	var ic = Items.icon(100)
	print("I3_ICON stick=%s pick=%s" % [str(ic != null), str(Items.icon(101) != null)])
	ok = ok and ic != null and Items.icon(101) != null

	# 3) Held item renders from its ICON (M13l-FIX: 2D sprite, not 3D boxes)
	var pick_ic: Texture2D = Items.icon(101)
	print("I4_ICON pick_icon_resolves=%s" % str(pick_ic != null))
	ok = ok and pick_ic != null

	# 4) Blocks auto-register as items (category block, no png icon)
	print("I5_BLOCK stone=%s is_block=%s is_item=%s" % [Items.item_name(Blocks.Id.STONE), str(Items.is_block(Blocks.Id.STONE)), str(Items.is_item(Blocks.Id.STONE))])
	ok = ok and Items.is_block(Blocks.Id.STONE) and not Items.is_item(Blocks.Id.STONE)

	# 5) Inventory holds non-block ids + names them via the registry
	var inv := PlayerInventory.new()
	inv.ensure_ready()
	inv.add(100, 1)
	inv.add(101, 1)
	print("I6_INV stick=%d pick=%d name101=%s" % [inv.count_of(100), inv.count_of(101), PlayerInventory.item_name(101)])
	ok = ok and inv.count_of(100) == 1 and inv.count_of(101) == 1 and PlayerInventory.item_name(101) == "Wooden Pickaxe"

	# 6) arm_view builds a held ICON SPRITE for the tool (one textured quad)
	var av := ArmView.new()
	av.setup()
	av.set_held_item(101)
	var held: Node3D = av._held
	var quad_ok := held.get_child_count() == 1 and held.get_child(0) is MeshInstance3D \
		and (held.get_child(0) as MeshInstance3D).mesh is QuadMesh
	print("I7_HELD vis=%s children=%d id=%d" % [str(held.visible), held.get_child_count(), av._held_id])
	ok = ok and held.visible and quad_ok

	# 6b) tool swing: mid-swing the held basis must rotate off the upright pose
	var upright := held.basis
	av.tick_swing(0.18, 0.0, true)  # ~halfway through the 0.35s swing
	var swung := held.basis
	var changed: bool = not upright.is_equal_approx(swung)
	print("I8_SWING changed=%s (want true)" % str(changed))
	ok = ok and changed

	# 7) switching to a plain block hides the held rig (torch stays off too)
	av.set_held_item(Blocks.Id.STONE)
	print("I9_HELD_STONE held_vis=%s torch_vis=%s" % [str(held.visible), str(av._torch.visible)])
	ok = ok and not held.visible and not av._torch.visible

	print("ITEMS_PROBE_RESULT ok=%s" % str(ok))
	quit(0 if ok else 1)
