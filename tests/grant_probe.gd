extends SceneTree
# M13l showcase-kit grant probe: run the exact interactive auto-grant sequence
# from world_root and verify every item lands in a HOTBAR slot (0-8) so it is
# visible without opening the inventory, and the iron pickaxe is selected.
func _init() -> void:
	var inv := PlayerInventory.new()
	inv.ensure_ready()  # raw new() skips _ready(); _slots must exist first
	var tid := Items.find_entity("torch")  # M13l-G: torch is item 116, not a block
	inv.add(tid, 1)
	for sid in [103, 108, 113, 202, 254, 302, 304, 100]:
		if inv.count_of(sid) <= 0:
			inv.add(sid, 1)
	inv.select_item(103)
	var held := inv.selected_id()
	var hb := inv.hotbar_display()
	var present := {}
	var names := []
	for i in hb.size():
		var id := int(hb[i].get("id", 0))
		if id > 0:
			present[id] = i
			names.append("%d:%s" % [id, PlayerInventory.item_name(id)])
	var want := [tid, 103, 108, 113, 202, 254, 302, 304, 100]
	var missing := []
	for id in want:
		if not present.has(id):
			missing.append(id)
	print("GRANT held=%d hotbar=%s" % [held, str(names)])
	print("GRANT missing_from_hotbar=%s" % str(missing))
	var ok := held == 103 and missing.is_empty()
	print("GRANT_PROBE_RESULT ok=%s" % str(ok))
	quit(0 if ok else 1)
