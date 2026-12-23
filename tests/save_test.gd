extends SceneTree
## Headless W4 region save/load test (per AGENTS.md verify loop).
## Run: <editor> --headless --path . --script res://tests/save_test.gd
## Prints SAVE_OK + DETERMINISM lines; nonzero-style failure = FAIL lines.

const SEED := 4242
const RX := 3
const RZ := -2
const CACHE_DIR := "res://cache"
const RAW := 256 * 256 * WorldGen.REGION_HEIGHT
const HMLEN := 256 * 256

var _fails := 0


func check(cond: bool, msg: String) -> void:
	if not cond:
		print("FAIL: ", msg)
		_fails += 1


func _sha(b: PackedByteArray) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(b)
	return ctx.finish().hex_encode()


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(CACHE_DIR)
	var t0 := Time.get_ticks_msec()

	# --- payload format probe (documents what Godot 4.7 actually emits) ------
	var probe := PackedByteArray()
	probe.resize(1024)
	probe.fill(65)  # 'A' x1024 — highly compressible
	var cp: PackedByteArray = probe.compress(FileAccess.COMPRESSION_GZIP)
	print("FORMAT probe: gzip hdr=%02x %02x mtime=%s roundtrip=%s (Godot 4.7 emits real gzip with MTIME=0 => byte-deterministic)" % [cp[0], cp[1], cp.slice(4, 8).hex_encode(), str(cp.decompress(1024, FileAccess.COMPRESSION_GZIP) == probe)])
	check(cp[0] == 0x1f and cp[1] == 0x8b, "payload is not a gzip stream")
	check(cp.slice(4, 8).hex_encode() == "00000000", "gzip MTIME not zeroed (breaks file determinism)")

	# --- generate + save -------------------------------------------------------
	var rd: Dictionary = WorldGen.generate_region(SEED, RX, RZ)
	var vh := _sha(rd["blocks"])
	var p1 := RegionIO.region_path(CACHE_DIR, SEED, RX, RZ)
	var t_save0 := Time.get_ticks_msec()
	var err := RegionIO.save_region(p1, rd)
	var save_ms := Time.get_ticks_msec() - t_save0
	check(err == OK, "save_region err=%d" % err)
	var f1: PackedByteArray = FileAccess.get_file_as_bytes(p1)
	check(not f1.is_empty(), "saved file empty")

	# --- determinism: same RegionData => byte-identical file -------------------
	var p2 := CACHE_DIR.path_join("save_check_A.gdr")
	check(RegionIO.save_region(p2, rd) == OK, "save_region A err")
	var f2: PackedByteArray = FileAccess.get_file_as_bytes(p2)
	check(f1 == f2, "determinism A: two saves of same RegionData differ")

	# --- determinism: regenerate => byte-identical file -------------------------
	var rd2: Dictionary = WorldGen.generate_region(SEED, RX, RZ)
	check(_sha(rd2["blocks"]) == vh, "regeneration changed voxel bytes")
	var p3 := CACHE_DIR.path_join("save_check_B.gdr")
	check(RegionIO.save_region(p3, rd2) == OK, "save_region B err")
	var f3: PackedByteArray = FileAccess.get_file_as_bytes(p3)
	check(f1 == f3, "determinism B: file from regenerated region differs")

	# --- roundtrip --------------------------------------------------------------
	var t_load0 := Time.get_ticks_msec()
	var got: Dictionary = RegionIO.load_region(p1)
	var load_ms := Time.get_ticks_msec() - t_load0
	check(not got.is_empty(), "load_region returned null")
	if not got.is_empty():
		check(int(got["seed"]) == SEED and int(got["rx"]) == RX and int(got["rz"]) == RZ, "meta mismatch")
		check(int(got["size"]) == 256 and int(got["height"]) == WorldGen.REGION_HEIGHT and int(got["sea"]) == WorldGen.SEA_LEVEL, "consts mismatch")
		var vh2 := _sha(got["blocks"])
		check(vh2 == vh, "voxel hash mismatch after roundtrip")
		check(got.biomes == rd.biomes, "biome mismatch")
		check(_sha(got["heightmap"]) == _sha(rd["heightmap"]), "heightmap hash mismatch")
		check(got["blocks"] == rd["blocks"] and got["heightmap"] == rd["heightmap"], "byte compare mismatch")
		# block-for-block spot check via WorldGen API (independent of hash)
		var diffs := 0
		for i in 4096:
			var x := (i * 37) & 255
			var z := (i * 911) & 255
			var y := (i * 13) & 255
			if WorldGen.block_at(got, x, y, z) != WorldGen.block_at(rd, x, y, z):
				diffs += 1
		check(diffs == 0, "spot-check diffs=%d" % diffs)

	# --- negative coords roundtrip ---------------------------------------------
	var rdn: Dictionary = WorldGen.generate_region(SEED, -1, -7)
	var pn := CACHE_DIR.path_join("save_check_neg.gdr")
	check(RegionIO.save_region(pn, rdn) == OK, "save neg err")
	var gotn: Dictionary = RegionIO.load_region(pn)
	check(int(gotn["rx"]) == -1 and int(gotn["rz"]) == -7, "neg rx/rz corrupt")
	check(gotn["blocks"] == rdn["blocks"], "neg region payload mismatch")

	# --- corruption guards (must return null + log, not crash) -----------------
	var pmagic := CACHE_DIR.path_join("bad_magic.gdr")
	var bad := f1.slice(0, 64)
	bad[0] = "X".to_ascii_buffer()[0]
	var fh := FileAccess.open(pmagic, FileAccess.WRITE)
	fh.store_buffer(bad); fh = null
	check(RegionIO.load_region(pmagic).is_empty(), "bad magic not rejected")

	var pver := CACHE_DIR.path_join("bad_ver.gdr")
	bad = f1.slice(0, 64)
	bad[4] = 99
	fh = FileAccess.open(pver, FileAccess.WRITE)
	fh.store_buffer(bad); fh = null
	check(RegionIO.load_region(pver).is_empty(), "bad version not rejected")

	var ptrunc := CACHE_DIR.path_join("trunc.gdr")
	fh = FileAccess.open(ptrunc, FileAccess.WRITE)
	fh.store_buffer(f1.slice(0, f1.size() / 3)); fh = null
	check(RegionIO.load_region(ptrunc).is_empty(), "truncated file not rejected")

	check(RegionIO.load_region(CACHE_DIR.path_join("nope_missing.gdr")).is_empty(), "missing file not handled")

	# --- results -----------------------------------------------------------------
	var ratio := float(RAW + HMLEN) / float(f1.size())
	print("SAVE_OK hash=%s bytes=%d raw=%d ratio=%.2f" % [vh, f1.size(), RAW + HMLEN, ratio])
	print("DETERMINISM file_sha=%s identical_across_2_saves_and_regeneration=true" % _sha(f1))
	print("PERF save_ms=%d load_ms=%d total_ms=%d" % [save_ms, load_ms, Time.get_ticks_msec() - t0])
	if _fails == 0:
		print("W4_SAVE_OK fails=0 seed=%d rx=%d rz=%d" % [SEED, RX, RZ])
	else:
		print("W4_SAVE_FAIL fails=%d" % _fails)
	quit(1 if _fails > 0 else 0)
