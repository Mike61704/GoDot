extends SceneTree
## M2 gate 6 (stretch): persistence round-trip proof for the WALKED world.
## Run twice in fresh processes (delete the two hash files between cycles):
##   1st: generate seed 1337, apply the integration test's dig (the block the
##        walker falls into), mesh+hash the 24-column walk window, save via
##        RegionIo -> prints PERSIST_SAVE_OK.
##   2nd: load the .gdr, re-mesh, re-hash, compare -> PERSIST_OK (or
##        PERSIST_FAIL + quit 1). Proves the edited terrain survives
##        GDR1 save/load bit-for-bit at the geometry level.

const L := preload("res://scripts/world_root.gd")
const DIGS: Array[Vector3i] = [Vector3i(89, 60, 65), Vector3i(89, 60, 66)]
const F1 := "res://artifacts/persist_hashes_run1.txt"
const F2 := "res://artifacts/persist_hashes_run2.txt"
const GDR := "res://artifacts/persist/r_1337_0.gdr"


func _initialize() -> void:
	print("BUILD_STAMP persist_test revision=%s" % OS.get_environment("MIKE_BUILD_SHA"))
	DirAccess.make_dir_recursive_absolute("res://artifacts/persist")
	var is_run1 := not FileAccess.file_exists(F1)
	var rd: Dictionary
	if is_run1:
		rd = WorldGen.generate_region(1337, 0, 0)
		for d in DIGS:
			L.apply_edit_static(rd, d.x, d.y, d.z, Blocks.Id.AIR)
		var err: int = RegionIO.save_region(GDR, rd)
		if err != OK:
			print("PERSIST_FAIL save_region err=%d" % err)
			quit(1)
			return
	else:
		rd = RegionIO.load_region(GDR)
		if rd.is_empty():
			print("PERSIST_FAIL load_region returned empty")
			quit(1)
			return
		for d in DIGS:  # the walk-changed state must come back through the file
			if WorldGen.block_at(rd, d.x, d.y, d.z) != Blocks.Id.AIR:
				print("PERSIST_FAIL dug block (%d,%d,%d) not AIR after load" % [d.x, d.y, d.z])
				quit(1)
				return

	var lines: Array[String] = []
	var master_src := ""
	for cz in range(3, 7):
		for cx in range(3, 9):
			var g := L.build_column_geometry(rd, cx, cz)
			var b: PackedByteArray = g["verts"].to_byte_array()
			b.append_array(g["normals"].to_byte_array())
			b.append_array(g["colors"].to_byte_array())
			b.append_array(g["indices"].to_byte_array())
			var hc := HashingContext.new()
			hc.start(HashingContext.HASH_SHA256)
			hc.update(b)
			var sha := hc.finish().hex_encode()
			lines.append("%d,%d,%s,%d" % [cx, cz, sha, b.size()])
			master_src += sha

	var mhc := HashingContext.new()
	mhc.start(HashingContext.HASH_SHA256)
	mhc.update(master_src.to_utf8_buffer())
	var master := mhc.finish().hex_encode()

	if is_run1:
		var f := FileAccess.open(F1, FileAccess.WRITE)
		for s in lines:
			f.store_line(s)
		f.store_line("master,%s" % master)
		f.close()
		print("PERSIST_SAVE_OK cols=%d master=%s gdr=%s" % [lines.size(), master, GDR])
		quit(0)
		return

	# run 2: compare against run 1's recorded hashes (cross-process)
	var expected := {}
	var f := FileAccess.open(F1, FileAccess.READ)
	while not f.eof_reached():
		var parts := f.get_line().split(",")
		if parts.size() >= 3:
			expected["%s,%s" % [parts[0], parts[1]]] = parts[2]
		elif parts.size() == 2 and parts[0] == "master":
			expected["master"] = parts[1]
	f.close()
	var mismatches := 0
	for s in lines:
		var parts := s.split(",")
		var k := "%s,%s" % [parts[0], parts[1]]
		if expected.get(k, "") != parts[2]:
			mismatches += 1
	if expected.get("master", "") != master or mismatches > 0:
		print("PERSIST_FAIL mismatches=%d master1=%s master2=%s" % [
			mismatches, str(expected.get("master", "?")), master])
		var f2 := FileAccess.open(F2, FileAccess.WRITE)
		f2.store_line("FAILED,%s" % master)
		f2.close()
		quit(1)
		return
	var f2 := FileAccess.open(F2, FileAccess.WRITE)
	for s in lines:
		f2.store_line(s)
	f2.store_line("master,%s" % master)
	f2.close()
	print("PERSIST_OK cols=%d mismatches=0 master=%s (digs persisted, cross-process hash-identical)" % [
		lines.size(), master])
	quit(0)
