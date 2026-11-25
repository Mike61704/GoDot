extends SceneTree
# M13l torch probe: verify held-torch model + warm OmniLight + set_held_item
# toggle + atlas torch column + inventory select_item/first_empty_slot.
func _init() -> void:
	var ok := true

	# 1) ArmView: torch model + light built by setup()
	var av := ArmView.new()
	av.setup()
	var torch: Node3D = av._torch
	var light = av._torch_light
	print("P1_TORCH exists=%s children=%d" % [str(torch != null), torch.get_child_count() if torch else -1])
	print("P2_LIGHT is_omni=%s color=%s range=%.2f energy=%.2f shadow=%s" % [
		str(light is OmniLight3D), str(light.light_color), light.omni_range,
		light.light_energy, str(light.shadow_enabled)])
	ok = ok and torch != null and (light is OmniLight3D)

	# 2) set_held_item toggles visibility
	av.set_held_item(Blocks.Id.TORCH)
	var vis_on: bool = torch.visible
	av.set_held_item(0)
	var vis_off: bool = torch.visible
	av.set_held_item(Blocks.Id.STONE)
	var vis_stone: bool = torch.visible
	print("P3_TOGGLE torch=%s none=%s stone=%s (want true,false,false)" % [
		str(vis_on), str(vis_off), str(vis_stone)])
	ok = ok and vis_on and not vis_off and not vis_stone

	# 3) Atlas: width grew to 16 tiles, torch column (id 15 -> x 240..255) painted
	var img := TexturesAtlas.build_image()
	var painted := 0
	for y in img.get_height():
		for x in range(15 * 16, 16 * 16):
			if img.get_pixel(x, y).a > 0.5:
				painted += 1
	print("P4_ATLAS w=%d h=%d torch_px=%d (want w=256, torch_px>0)" % [
		img.get_width(), img.get_height(), painted])
	ok = ok and img.get_width() == 256 and painted > 0

	# 4) Inventory helpers
	var inv := PlayerInventory.new()
	inv.ensure_ready()
	inv.add(Blocks.Id.TORCH, 1)
	var sel := inv.select_item(Blocks.Id.TORCH)
	print("P5_INV select_item=%s selected=%d is_torch=%s first_empty=%d" % [
		str(sel), inv.selected_id(), str(inv.selected_id() == Blocks.Id.TORCH),
		inv.first_empty_slot()])
	ok = ok and sel and inv.selected_id() == Blocks.Id.TORCH and inv.first_empty_slot() >= 0

	print("TORCH_PROBE %s" % ("OK" if ok else "FAIL"))
	quit(0 if ok else 1)
