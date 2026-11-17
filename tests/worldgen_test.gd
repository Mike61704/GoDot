extends SceneTree
## Headless W1 worldgen test (per AGENTS.md verify loop).
## Run: <editor> --headless --path . --script res://tests/worldgen_test.gd
## Prints an ASCII cross-section and ends with WORLDGEN_OK cols=65536 seed=1337.

const SEED := 1337
var _fails := 0


func check(cond: bool, msg: String) -> void:
	if not cond:
		print("FAIL: ", msg)
		_fails += 1


func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	var rd: Dictionary = WorldGen.generate_region(SEED, 0, 0)
	var gen_ms := Time.get_ticks_msec() - t0

	# --- structure -----------------------------------------------------------
	check(rd.blocks.size() == 256 * 256 * 64, "blocks len %d" % rd.blocks.size())
	check(rd.heightmap.size() == 256 * 256, "heightmap len %d" % rd.heightmap.size())
	check(int(rd.seed) == SEED and int(rd.rx) == 0 and int(rd.rz) == 0, "meta fields")
	check(int(rd.size) == 256 and int(rd.height) == 64 and int(rd.sea) == 20, "meta consts")
	check(WorldGen.block_at(rd, -1, 0, 0) == -1 and WorldGen.block_at(rd, 0, 64, 0) == -1, "block_at OOB")

	# --- heightmap bounds + bedrock ------------------------------------------
	var hmin := 255
	var hmax := 0
	var hm: PackedByteArray = rd.heightmap
	for i in hm.size():
		var v := hm[i]
		if v < hmin:
			hmin = v
		if v > hmax:
			hmax = v
	check(hmin >= 20 and hmax <= 63, "heightmap range %d..%d out of [20,63]" % [hmin, hmax])

	var blocks: PackedByteArray = rd.blocks
	var bedrock_ok := true
	for z in 256:
		for x in 256:
			if not Blocks.is_solid(blocks[(z << 14) + (x << 6)]):
				bedrock_ok = false
				break
		if not bedrock_ok:
			break
	check(bedrock_ok, "y=0 floor must be solid (never air/water) in every column")

	# --- block census (also finds cave air below the surface) ----------------
	var counts := PackedInt32Array()
	counts.resize(Blocks.COUNT)
	var cave_air := 0
	for y in 64:
		for z in 256:
			for x in 256:
				var id: int = blocks[y + (x << 6) + (z << 14)]
				counts[id] += 1
				if id == Blocks.Id.AIR and y > 0 and y < WorldGen.column_height(rd, x, z) - 1:
					cave_air += 1
	for id in Blocks.COUNT:
		print("COUNT %s=%d" % [Blocks.NAMES[id], counts[id]])
	check(counts[Blocks.Id.STONE] > 1000000, "stone census too small")
	check(counts[Blocks.Id.GRASS] > 10000, "no grass surface")
	check(counts[Blocks.Id.WATER] > 10000, "no ocean water")
	check(counts[Blocks.Id.SAND] > 1000, "no sand shores")
	check(counts[Blocks.Id.LOG] > 500, "no trees")
	check(counts[Blocks.Id.LEAF] > 2000, "no leaves")
	check(cave_air > 10000, "caves missing (buried air=%d)" % cave_air)

	# --- determinism: same seed+region regenerates byte-identical ------------
	var rd2: Dictionary = WorldGen.generate_region(SEED, 0, 0)
	check(rd2.blocks == rd.blocks and rd2.heightmap == rd.heightmap, "regeneration not deterministic")
	var rd3: Dictionary = WorldGen.generate_region(SEED + 1, 0, 0)
	check(rd3.blocks != rd.blocks, "different seed produced identical terrain")

	# --- seam: global noise => adjacent regions must stay continuous ---------
	var rd_e: Dictionary = WorldGen.generate_region(SEED, 1, 0)
	var worst := 0
	for x in range(248, 256):  # self x <-> east x-256 are neighboring columns
		worst = maxi(worst, absi(rd_e.heightmap[x - 248] - hm[x]))
	check(worst <= 8, "region seam jump %d blocks at x=255/256" % worst)

	# --- helpers -------------------------------------------------------------
	var cb := WorldGen.chunk_bytes(rd, 8, 1, 8)
	check(cb.size() == 4096, "chunk_bytes wrong size")
	var chunk_match := true
	for ly in 16:
		for lz in 16:
			for lx in 16:
				if cb[ly + (lx << 4) + (lz << 8)] != WorldGen.block_at(rd, 8 * 16 + lx, 16 + ly, 8 * 16 + lz):
					chunk_match = false
	check(chunk_match, "chunk_bytes contents != block_at")
	var ts := WorldGen.top_solid(rd, 128, 128)
	check(ts >= 0 and Blocks.is_solid(WorldGen.block_at(rd, 128, ts, 128)), "top_solid broken")
	print("INFO top_solid(128,128)=%d surface=%d" % [ts, hm[128 + 128 * 256]])

	# --- ASCII cross-section: plane z=128, every 8th y-row, x sampled /4 -----
	print("CROSS-SECTION z=128 (x 0..255 step 4, y rows every 8, top=63)")
	print("LEGEND . air  ~ water  # stone  d dirt  g grass  s sand  l log  * leaf")
	for y in range(63, -1, -8):
		var row := ""
		for x in range(0, 256, 4):
			row += Blocks.char_of(WorldGen.block_at(rd, x, y, 128))
		print("y=%02d |%s|" % [y, row])

	var total_ms := Time.get_ticks_msec() - t0
	if _fails > 0:
		print("WORLDGEN_FAIL fails=%d" % _fails)
		quit(1)
		return
	print("WORLDGEN_OK cols=65536 seed=%d gen_ms=%d total_ms=%d heights=%d..%d" % [SEED, gen_ms, total_ms, hmin, hmax])
	quit(0)
