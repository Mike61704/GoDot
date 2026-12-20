extends SceneTree
# M13l-G torch probe (t_897290ff): the torch is a non-block ITEM (116) now.
# Verify: held rig still special + keys on the item; atlas back to 240 with
# NO torch column; inventory select on the item id; legacy slot id 15 -> item;
# raycast TARGETS a torch cell (AIR voxel + entity); save round-trip carries
# "torches"; legacy region byte 15 migration clears the voxel + records the
# world cell; save list sorted (deterministic).
func _init() -> void:
	var ok := true
	var tid := Items.find_entity("torch")
	print("P0_ITEM id=%d name=%s cat=%s icon=%s" % [
		tid, Items.item_name(tid), Items.category(tid),
		str(Items.icon(tid) != null)])
	ok = ok and tid == 116 and Items.category(tid) == "placeable" \
		and Items.icon(tid) != null and Items.place_entity(tid) == "torch"

	# 1) ArmView: torch model + light built by setup() (special rig intact)
	var av := ArmView.new()
	av.setup()
	var torch: Node3D = av._torch
	var light = av._torch_light
	print("P1_TORCH exists=%s children=%d" % [str(torch != null), torch.get_child_count() if torch else -1])
	print("P2_LIGHT is_omni=%s color=%s range=%.2f energy=%.2f shadow=%s" % [
		str(light is OmniLight3D), str(light.light_color), light.omni_range,
		light.light_energy, str(light.shadow_enabled)])
	ok = ok and torch != null and (light is OmniLight3D)

	# 2) set_held_item keys on the torch ITEM; generic box rig stays hidden
	av.set_held_item(tid)
	var vis_on: bool = torch.visible
	var held_on: bool = av._held != null and av._held.visible
	av.set_held_item(0)
	var vis_off: bool = torch.visible
	av.set_held_item(Blocks.Id.STONE)
	var vis_stone: bool = torch.visible
	print("P3_TOGGLE torch=%s none=%s stone=%s held_with_torch=%s (want true,false,false,false)" % [
		str(vis_on), str(vis_off), str(vis_stone), str(held_on)])
	ok = ok and vis_on and not vis_off and not vis_stone and not held_on

	# 3) Atlas: W back to 240 (15 tiles), torch column GONE (the leaf_probe
	#    "only LEAF carries atlas alpha" law now passes without the opaque
	#    torch.png workaround; the item icon lives OUTSIDE the atlas)
	var img := TexturesAtlas.build_image()
	# M13l-F (t_0bc69b33): 11 building-block tiles joined the atlas
	# (W 240->416, COUNT 15->26). Bump this pin with the next atlas batch.
	print("P4_ATLAS w=%d h=%d count=%d (want w=592, count=37)" % [
		img.get_width(), img.get_height(), Blocks.COUNT])
	ok = ok and img.get_width() == 592 and Blocks.COUNT == 37

	# 4) Inventory helpers on the item id
	var inv := PlayerInventory.new()
	inv.ensure_ready()
	inv.add(tid, 1)
	var sel := inv.select_item(tid)
	print("P5_INV select_item=%s selected=%d is_torch=%s first_empty=%d" % [
		str(sel), inv.selected_id(), str(inv.selected_id() == tid),
		inv.first_empty_slot()])
	ok = ok and sel and inv.selected_id() == tid and inv.first_empty_slot() >= 0
	inv.free()

	# 5) Legacy slot migration: old saves carry the torch as block id 15
	var inv2 := PlayerInventory.new()
	inv2.ensure_ready()
	inv2.load_data({"v": 1, "slots": [{"i": 0, "id": 15, "n": 3}]})
	var s0: Dictionary = inv2.hotbar_display()[0]
	print("P5B_MIGRATE slot0=%s (want id=%d n=3)" % [str(s0), tid])
	ok = ok and int(s0["id"]) == tid and int(s0["count"]) == 3
	# M13l-F: a v2 payload's id 15 is PLANKS -- must NOT remap to the torch.
	inv2.load_data({"v": 2, "slots": [{"i": 0, "id": 15, "n": 4}]})
	var s0b: Dictionary = inv2.hotbar_display()[0]
	print("P5B2_V2PLANK slot0=%s (want id=15 n=4)" % str(s0b))
	ok = ok and int(s0b["id"]) == 15 and int(s0b["count"]) == 4
	inv2.free()

	# 6) Raycast targets a torch cell (AIR voxel) only when torch_stop is set
	var rd := WorldGen.generate_region(1337, 0, 0)
	WorldRoot.set_ray_world(rd)
	var tt := WorldGen.top_solid(rd, 128, 128)
	var tcell := Vector3i(128, tt + 1, 128)
	var from := Vector3(128.5, float(tt) + 3.5, 128.5)
	var plain: Dictionary = WorldRoot.raycast_voxel(from, Vector3(0, -1, 0), 7.0)
	WorldRoot.torch_cells_ref[tcell] = true
	var aimed: Dictionary = WorldRoot.raycast_voxel(from, Vector3(0, -1, 0), 7.0, false, true)
	var plain_cell: Vector3i = plain.get("block", Vector3i(-9, -9, -9))
	var aimed_cell: Vector3i = aimed.get("block", Vector3i(-9, -9, -9))
	print("P6_RAY plain=%s aimed=%s (want plain=%s aimed=%s)" % [
		str(plain_cell), str(aimed_cell), str(Vector3i(128, tt, 128)), str(tcell)])
	ok = ok and plain_cell == Vector3i(128, tt, 128) and aimed_cell == tcell
	WorldRoot.torch_cells_ref.erase(tcell)

	# 7) Save round-trip: "torches" rides player_save.json next to pos/rot
	var tmp := "res://cache/torch_probe_save.json"
	var inv3 := PlayerInventory.new()
	inv3.ensure_ready()
	var saved := inv3.save_to_disk(tmp, Vector3(1, 2, 3), Vector2(0.5, 0.1), 0.25, 2,
		[[10, 20, 30], [1, 2, 3]])
	var st := PlayerInventory.read_saved_transform(tmp)
	var tl: Variant = st.get("torches", null)
	print("P7_SAVE ok=%s torches=%s (want [[10,20,30],[1,2,3]])" % [str(saved), str(tl)])
	ok = ok and saved and tl is Array and int((tl as Array).size()) == 2 \
		and int((tl as Array)[0][0]) == 10 and int((tl as Array)[1][2]) == 3
	inv3.free()

	# 8) Legacy byte-15 region migration: voxel -> AIR + world cell recorded
	var rd2 := WorldGen.generate_region(1337, 0, 0)
	var blocks: PackedByteArray = rd2["blocks"]
	var hm: PackedByteArray = rd2["heightmap"]
	# Torch-era terrain predates generated plank floors. Build one isolated v1 column.
	blocks.fill(Blocks.Id.AIR)
	hm.fill(0)
	hm[5+9*256] = 2
	blocks[(5<<8)+(9<<16)+1] = Blocks.Id.STONE
	var lx := 5
	var lz := 9
	var ty := int(hm[lx + lz * 256])
	var idx := (lx << 8) + (lz << 16) + ty
	blocks[idx] = 15  # fake a pre-migration torch voxel at the column top
	var wr := WorldRoot.new()
	var moved := wr._migrate_torch_voxels(Vector2i(0, 0), rd2)
	var got_cell := wr._torch_cells.has(Vector3i(lx, ty, lz))
	print("P8_MIGRATE moved=%d voxel=%d cell=%s (want 1, 0, true)" % [
		moved, int(blocks[idx]), str(got_cell)])
	ok = ok and moved == 1 and int(blocks[idx]) == 0 and got_cell

	# 9) Save list deterministic (sorted x,y,z)
	wr._torch_cells.clear()
	wr._torch_cells[Vector3i(10, 20, 30)] = true
	wr._torch_cells[Vector3i(1, 2, 3)] = true
	wr._torch_cells[Vector3i(5, 5, 5)] = true
	var lst := wr._torch_save_list()
	print("P9_LIST %s (want [[1,2,3],[5,5,5],[10,20,30]])" % str(lst))
	ok = ok and str(lst) == str([[1, 2, 3], [5, 5, 5], [10, 20, 30]])
	wr.free()

	# 11) M13l-F (t_0bc69b33) VERSION GATE: byte 15 is PLANKS (id 15) now, so
	# the legacy torch migration must fire ONLY for v1 region files. Without
	# this gate, freshly placed planks silently turn into torches on reload.
	var wr2 := WorldRoot.new()
	var rd_v2 := WorldGen.generate_region(1337, 0, 0)
	var b2: PackedByteArray = rd_v2["blocks"]
	var hm2: PackedByteArray = rd_v2["heightmap"]
	var tyy := int(hm2[5 + 9 * 256])
	var tcell11 := Vector3i(5, tyy, 9)
	var idx2 := (5 << 8) + (9 << 16) + tyy
	b2[idx2] = 15  # a placed plank in a v2-era region (no version key = current)
	# moved == 0 here, so the gate path never touches _rmeta -- no mount needed.
	wr2._spawn_torches_in_region(Vector2i(0, 0), rd_v2)
	print("P11_V2GATE voxel=%d torch_cell=%s (want 15, false)" % [
		int(b2[idx2]), str(wr2._torch_cells.has(tcell11))])
	ok = ok and int(b2[idx2]) == 15 and not wr2._torch_cells.has(tcell11)
	# v1 file: the same byte migrates to AIR + world cell
	var rd_v1 := WorldGen.generate_region(1337, 0, 0)
	rd_v1["version"] = 1  # simulate a torch-era file loaded from disk
	var b1: PackedByteArray = rd_v1["blocks"]
	b1.fill(Blocks.Id.AIR)
	rd_v1.heightmap.fill(0)
	rd_v1.heightmap[5+9*256] = tyy
	b1[idx2] = 15
	# moved > 0 here: _spawn_torches_in_region marks the region dirty, so the
	# _rmeta entry must exist (same shape _register_region writes, line 1644).
	wr2._rmeta[Vector2i(0, 0)] = {"dirty": false, "src": "probe", "node": null, "cols": []}
	wr2._spawn_torches_in_region(Vector2i(0, 0), rd_v1)
	print("P11B_V1GATE voxel=%d torch_cell=%s (want 0, true)" % [
		int(b1[idx2]), str(wr2._torch_cells.has(tcell11))])
	ok = ok and int(b1[idx2]) == 0 and wr2._torch_cells.has(tcell11)
	# RegionIO stamps v2 on save and byte 15 survives the round-trip; a v1
	# file still loads (Mike's existing worlds are not orphaned by the bump).
	var pv2 := "user://m13l_f_v2.gdr"
	var pv1 := "user://m13l_f_v1.gdr"
	var rd_rt := WorldGen.generate_region(1337, 0, 0)
	rd_rt["blocks"][(5 << 8) + (9 << 16) + int(rd_rt["heightmap"][5 + 9 * 256])] = 15
	var rt_rc := RegionIO.save_region(pv2, rd_rt)  # -> int error code (OK == 0)
	var rt_ok := rt_rc == OK
	var back2 := RegionIO.load_region(pv2)
	print("P11C_IO saved=%s version=%s byte15=%s (want true, 2, 15)" % [
		str(rt_ok), str(int(back2.get("version", 0))), str(int(back2.get("blocks", PackedByteArray())[idx2]))])
	ok = ok and rt_ok and int(back2.get("version", 0)) == 2 and int(back2.get("blocks", PackedByteArray())[idx2]) == 15
	var raw := FileAccess.get_file_as_bytes(pv2)
	raw[4] = 1  # rewind the version byte -> legacy file
	var f1 := FileAccess.open(pv1, FileAccess.WRITE)
	if f1 != null:
		f1.store_buffer(raw)
		f1 = null
	var back1 := RegionIO.load_region(pv1)
	print("P11D_V1READ version=%s empty=%s (want 1, false)" % [
		str(int(back1.get("version", 0))), str(back1.is_empty())])
	ok = ok and int(back1.get("version", 0)) == 1 and not back1.is_empty()
	for fpath in [pv2, pv1]:
		if FileAccess.file_exists(fpath):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(fpath))
	wr2.free()
	av.free()

	print("TORCH_PROBE %s" % ("OK" if ok else "FAIL"))
	quit(0 if ok else 1)
