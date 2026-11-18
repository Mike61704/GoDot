extends SceneTree
## Scratch probe for the bucket-cleanup card t_5325e276 (NOT a gate).
## Inlines BOTH the legacy surface-0 merge rule and the clean bucket rule,
## reproduces the production sidecar path (ArrayMesh commit -> surface 0
## readback -> v/n/c/i byte hash), and attributes every per-column hash move
## to water faces leaving the opaque bucket. Headless:
##   <console exe> --headless --path . --script res://tests/_bucket_probe.gd

const L := preload("res://scripts/world_root.gd")

const DIGS: Array[Vector3i] = [Vector3i(89, 60, 65), Vector3i(89, 60, 66)]
const F_ST1 := "res://artifacts/stream_hashes_run1.txt"
const F_ST2 := "res://artifacts/stream_hashes_run2.txt"


# ---------------------------------------------------------------------------
# pure two-rule merge (byte-identical math to world_root.build_column_arrays)
# ---------------------------------------------------------------------------

static func _merge(rd: Dictionary, cx: int, cz: int, nbrs: Dictionary, clean: bool) -> Dictionary:
	var ov := PackedVector3Array()
	var on := PackedVector3Array()
	var oc := PackedColorArray()
	var ou := PackedVector2Array()
	var oi := PackedInt32Array()
	var wv := PackedVector3Array()
	var wn := PackedVector3Array()
	var wc := PackedColorArray()
	var wu := PackedVector2Array()
	var wi := PackedInt32Array()
	var miss := 0  # faces (verts) mis-slung: 0 when clean==true
	for cy in 4:
		var pa: Array = Mesher.build_chunk_arrays(rd, cx, cy, cz, nbrs)
		var off := Vector3(cx * 16.0, cy * 16.0, cz * 16.0)
		var has_op: bool = pa[0].size() > 0
		for sf in 2:
			var a: Array = pa[sf]
			if a.is_empty():
				continue
			var to_water: bool = (sf == 1) if clean else (has_op and sf == 1)
			if (not clean) and sf == 1 and (not has_op):
				miss += a[ArrayMesh.ARRAY_VERTEX].size()
			var v: PackedVector3Array = a[ArrayMesh.ARRAY_VERTEX]
			var n: PackedVector3Array = a[ArrayMesh.ARRAY_NORMAL]
			var c: PackedColorArray = a[ArrayMesh.ARRAY_COLOR]
			var u: PackedVector2Array = a[ArrayMesh.ARRAY_TEX_UV]
			var x: PackedInt32Array = a[ArrayMesh.ARRAY_INDEX]
			var base: int
			if not to_water:
				base = ov.size()
				for k in v.size():
					ov.append(v[k] + off)
				on.append_array(n)
				oc.append_array(c)
				ou.append_array(u)
				for k in x.size():
					oi.append(x[k] + base)
			else:
				base = wv.size()
				for k in v.size():
					wv.append(v[k] + off)
				wn.append_array(n)
				wc.append_array(c)
				wu.append_array(u)
				for k in x.size():
					wi.append(x[k] + base)
	return {"ov": ov, "on": on, "oc": oc, "ou": ou, "oi": oi,
		"wv": wv, "wn": wn, "wc": wc, "wu": wu, "wi": wi, "miss": miss}


static func _sidecar_sha(a: Dictionary) -> String:
	# production emulation: opaque surface when present, else water surface;
	# hash the COMMIT READBACK (quantized n/c), exactly like build_column_geometry.
	var mesh := ArrayMesh.new()
	var v: PackedVector3Array
	var n: PackedVector3Array
	var c: PackedColorArray
	var u: PackedVector2Array
	var i: PackedInt32Array
	if a["ov"].size() > 0:
		v = a["ov"]; n = a["on"]; c = a["oc"]; u = a["ou"]; i = a["oi"]
	elif a["wv"].size() > 0:
		v = a["wv"]; n = a["wn"]; c = a["wc"]; u = a["wu"]; i = a["wi"]
	else:
		var b0: PackedByteArray = a["ov"].to_byte_array()
		b0.append_array(a["on"].to_byte_array())
		b0.append_array(a["oc"].to_byte_array())
		b0.append_array(a["oi"].to_byte_array())
		var h0 := HashingContext.new()
		h0.start(HashingContext.HASH_SHA256)
		h0.update(b0)
		return h0.finish().hex_encode()
	var arr: Array = []
	arr.resize(ArrayMesh.ARRAY_MAX)
	arr[ArrayMesh.ARRAY_VERTEX] = v
	arr[ArrayMesh.ARRAY_NORMAL] = n
	arr[ArrayMesh.ARRAY_COLOR] = c
	arr[ArrayMesh.ARRAY_TEX_UV] = u
	arr[ArrayMesh.ARRAY_INDEX] = i
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var ra: Array = mesh.surface_get_arrays(0)
	var b: PackedByteArray = ra[ArrayMesh.ARRAY_VERTEX].to_byte_array()
	b.append_array(ra[ArrayMesh.ARRAY_NORMAL].to_byte_array())
	b.append_array(ra[ArrayMesh.ARRAY_COLOR].to_byte_array())
	b.append_array(ra[ArrayMesh.ARRAY_INDEX].to_byte_array())
	var hc := HashingContext.new()
	hc.start(HashingContext.HASH_SHA256)
	hc.update(b)
	return hc.finish().hex_encode()


static func _water_color_frac(a_old: Dictionary, a_new: Dictionary) -> float:
	# share of elements that LEAVE the opaque bucket (old.ov minus new.ov)
	# whose color matches WATER palette x scalar tint (channel ratios equal)
	var po: Color = Blocks.PALETTE[Blocks.Id.WATER]
	var moved: int = a_old["ov"].size() - a_new["ov"].size()
	if moved <= 0:
		return 0.0
	var is_water_col := 0
	var k: int = a_new["ov"].size()
	while k < a_old["ov"].size():
		var c: Color = a_old["oc"][k]
		var m := 0.0
		if po.r > 0.001 and po.g > 0.001 and po.b > 0.001:
			var s := c.r / po.r
			var s2 := c.g / po.g
			var s3 := c.b / po.b
			m = (s + s2 + s3) / 3.0
			if absf(s - m) < 0.01 and absf(s2 - m) < 0.01 and absf(s3 - m) < 0.01 and m > 0.05:
				is_water_col += 1
		k += 1
	return float(is_water_col) / float(moved)


static func _plane_report(a_old: Dictionary, a_new: Dictionary) -> String:
	var y_min := INF
	var y_max := -INF
	var up := 0
	var side := 0
	var moved: int = a_old["ov"].size() - a_new["ov"].size()
	var k2: int = a_new["ov"].size()
	while k2 < a_old["ov"].size():
		var p: Vector3 = a_old["ov"][k2]
		var n: Vector3 = a_old["on"][k2]
		y_min = minf(y_min, p.y)
		y_max = maxf(y_max, p.y)
		if absf(n.y) > 0.9:
			up += 1
		else:
			side += 1
		k2 += 1
	if moved <= 0:
		return "moved=0"
	return "moved=%d y=[%.1f,%.1f] up=%d side=%d" % [moved, y_min, y_max, up, side]


# ---------------------------------------------------------------------------

var _master_old := ""
var _master_new := ""


func _row(rd: Dictionary, cx: int, cz: int, nbrs: Dictionary, tag: String) -> void:
	var ao := _merge(rd, cx, cz, nbrs, false)
	var an := _merge(rd, cx, cz, nbrs, true)
	var ho := _sidecar_sha(ao)
	var hn := _sidecar_sha(an)
	var st := "SAME" if ho == hn else "CHANGED"
	var wc := _water_color_frac(ao, an)
	print("%s %d,%d,%s old=%s new=%s | %s water_col_frac=%.3f miss=%d" % [
		tag, cx, cz, st, ho, hn, _plane_report(ao, an), wc, int(ao["miss"])])
	_master_old += ho
	_master_new += hn


func _finish_master(tag: String) -> void:
	var mo := HashingContext.new()
	mo.start(HashingContext.HASH_SHA256)
	mo.update(_master_old.to_utf8_buffer())
	var mn := HashingContext.new()
	mn.start(HashingContext.HASH_SHA256)
	mn.update(_master_new.to_utf8_buffer())
	print("%s_MASTER old=%s new=%s" % [tag, mo.finish().hex_encode(), mn.finish().hex_encode()])
	_master_old = ""
	_master_new = ""


static func _scan_region(rd: Dictionary, seed: int, rx: int, rz: int, tag: String) -> void:
	var cols := 0
	var faces := 0
	var x0 := 256
	var x1 := -1
	var z0 := 256
	var z1 := -1
	var sample := PackedStringArray()
	for cz in 16:
		for cx in 16:
			for cy in 4:
				var pa: Array = Mesher.build_chunk_arrays(rd, cx, cy, cz, {})
				if pa[0].is_empty() and not pa[1].is_empty():
					cols += 1  # one mis-slung chunk
					faces += pa[1][ArrayMesh.ARRAY_VERTEX].size()
					if x0 > cx:
						x0 = cx
					if x1 < cx:
						x1 = cx
					if z0 > cz:
						z0 = cz
					if z1 < cz:
						z1 = cz
					if sample.size() < 6:
						sample.append("%d,%d@cy%d" % [cx, cz, cy])
					break  # count column once
	print("SCAN %s seed=%d region=(%d,%d) missling_cols=%d missling_verts=%d bbox_chunks=(%d..%d, %d..%d) sample=%s" % [
		tag, seed, rx, rz, cols, faces, x0, x1, z0, z1, ",".join(sample)])


func _analyze_stream_file() -> void:
	if not FileAccess.file_exists(F_ST1):
		print("ST_FILE missing (fresh worktree OK to ignore; compare externally)")
		return
	var f := FileAccess.open(F_ST1, FileAccess.READ)
	var lines: Array[String] = []
	while not f.eof_reached():
		var ln := f.get_line()
		if not ln.is_empty():
			lines.append(ln)
	f.close()
	print("ST_FILE1 lines=%d %s" % [lines.size(), ";".join(lines)])
	if FileAccess.file_exists(F_ST2):
		var f2 := FileAccess.open(F_ST2, FileAccess.READ)
		var last := ""
		while not f2.eof_reached():
			var ln2 := f2.get_line()
			if ln2.begins_with("master,"):
				last = ln2
		f2.close()
		print("ST_FILE2 %s" % last)


func _initialize() -> void:
	print("BUCKETPROBE_START")
	_analyze_stream_file()

	# ---- persist window (seed 1337, digs applied, nbrs={} like the gate) ----
	var rd := WorldGen.generate_region(1337, 0, 0)
	for d in DIGS:
		L.apply_edit_static(rd, d.x, d.y, d.z, Blocks.Id.AIR)
	for cz in range(3, 7):
		for cx in range(3, 9):
			_row(rd, cx, cz, {}, "P")
	_finish_master("PERSIST")

	# ---- stream window (seed 4242; run1 in-world state: all-gen, east of
	#      (0,0) = (1,0) WITH dig, (1,0) west-nbr = undug (0,0); ring 3x3
	#      means (1,0) east/south nbrs are {} exactly like the loaded world) ----
	var sA := WorldGen.generate_region(4242, 0, 0)
	var sB := WorldGen.generate_region(4242, 1, 0)
	WorldGen.set_block(sB, 0, 31, 96, Blocks.Id.AIR)  # DIG_AT world(256,31,96)
	var nW: Dictionary = WorldGen.generate_region(4242, -1, 0)
	var nN: Dictionary = WorldGen.generate_region(4242, 0, -1)
	var nS: Dictionary = WorldGen.generate_region(4242, 0, 1)
	var n1N: Dictionary = WorldGen.generate_region(4242, 1, -1)
	var nb00: Dictionary = {"west": nW, "north": nN, "east": sB, "south": nS}
	var nb10: Dictionary = {"west": sA, "north": n1N, "east": {}, "south": {}}
	for hc2 in [[15, 5], [15, 6], [15, 7], [16, 5], [16, 6], [16, 7]]:
		var gx: int = hc2[0]
		var gz: int = hc2[1]
		if gx == 15:
			_row(sA, 15, gz, nb00, "S")
		else:
			_row(sB, 0, gz, nb10, "S")
	_finish_master("STREAM")
	# regen-path west3 (STREAM_RELOAD_MATCH value): rdB2 dug, west nbr rdA2 gen
	var regen_rn := ""
	for gz in [5, 6, 7]:
		var ao := _merge(sB, 0, gz, {"west": sA}, false)
		regen_rn += _sidecar_sha(ao)
	print("ST_REGEN3_OLD will-match-loaded-if-west3-rows-match=%s" % (regen_rn.length() > 0))

	# ---- full-region mis-sling scans ----
	_scan_region(rd, 1337, 0, 0, "R1337")
	_scan_region(sA, 4242, 0, 0, "R4242a")
	_scan_region(sB, 4242, 1, 0, "R4242b")
	print("BUCKETPROBE_DONE")
	quit(0)
