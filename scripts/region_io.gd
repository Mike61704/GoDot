class_name RegionIO
extends RefCounted
## Region persistence for GoDot (task W4). Plain static class — NOT an
## autoload (project.godot untouched on purpose; integration decides whether
## to promote it). Serializes a W1 RegionData dict to a compact .gdr file.
##
## ============================================================================
## Region file format v1  (magic GDR1; header integers little-endian via the
## Godot 4.7 encode_XX/decode_XX accessors; payloads are gzip streams)
## ============================================================================
##   offset  size  field
##   0       4     magic  'GDR1'
##   4       1     format version (v1 = torch-era byte 15; v2 = byte 15
##                 is the PLANKS block, M13l-F; loads accept v1..v2)
##   5       1     site generation (0 legacy, 53 Deep Vaults, 54 crossings, 55 regional, 56 chartered, 57 shires; 55–57 use v3 vaults)
##   6       1     generated old mine (1; zero in pre-mine saves)
##   7       1     road table version (0 absent, 1 local xyz triples)
##   8       8     seed (int64, signed)
##   16      4     rx (int32, signed — region coords may be negative)
##   20      4     rz (int32, signed)
##   24      2     size (uint16, must be 256)
##   26      2     height (uint16, must be 256)
##   28      2     sea (uint16)
##   30      1     payload compression id (FileAccess.CompressionMode; 3=GZIP)
##   31      1     climate layer present after heightmap (0 or 1)
##   32      4     compressed byte length of the voxel payload
##   36      4     heightmap payload length including optional road table
##   40      N     gzip-compressed blocks (size*height*size bytes, column-major
##                 idx = y + (x << 8) + (z << 16), values = Blocks.Id)
##   ...     M     gzip-compressed heightmap (size*size bytes, x + z*256)
##   ...     R     optional road table: repeated (u16 count, u8 x,y,z per
##                 footstep), followed by u32 table length excluding itself
##
## Header is raw (40 B) so metadata/lengths are readable without inflating.
## Payloads are REAL gzip streams (1f 8b, verified on Godot 4.7.2) with the
## gzip MTIME field forced to 0 by the engine's compressor => save_region is
## byte-deterministic for identical RegionData (asserted in tests/save_test.gd).
##
## API:
##   RegionIO.save_region(path: String, rd: Dictionary) -> int   (Error; OK=0)
##   RegionIO.load_region(path: String) -> Dictionary            ({} = null on
##       missing file, invalid header or corrupt required payload; a damaged
##       optional road table is ignored)
##   RegionIO.region_path(base: String, seed, rx, rz) -> String  (convention:
##       base/seed_<seed>/r_<rx>_<rz>.gdr — seed scopes the subdir (M3b: kills
##       the two-worlds-one-dir clobber); (rx,rz) unique within one world)
## ============================================================================

const MAGIC := 0x31524447  # bytes 'G','D','R','1' on disk (encode_u32 is LE)
# M13l-F (t_0bc69b33): v2 -- region byte 15 became a REAL block (PLANKS).
# v1 files predate that: their byte 15 is the legacy torch fake-block, so the
# WorldRoot byte-15 -> torch-entity migration must run ONLY for v1 loads.
# v2+ loads keep byte 15 as planks. Saves always write v2; loads accept v1+v2.
const VERSION := 2
const MIN_READABLE_VERSION := 1
const HEADER_SIZE := 40
const COMPMODE := FileAccess.COMPRESSION_GZIP  # 3 on 4.7.2; real gzip stream
const REGION_BASE := "r_%d_%d.gdr"
const MAX_ROADS := 4
const MAX_ROAD_POINTS := 16384
const MAX_SURVEY_BYTES := MAX_ROADS * (2 + 3 * MAX_ROAD_POINTS) + 4

static func region_path(base: String, seed: int, rx: int, rz: int) -> String:
	# M3b FIX (seed clobber bug): the seed now scopes a subdirectory, so two
	# different worlds sharing a base dir can no longer overwrite each other's
	# files. GDR1 bytes themselves are UNTOUCHED (the header always stored the
	# seed anyway; only the directory layout changed).
	return base.path_join("seed_%d" % seed).path_join(REGION_BASE % [rx, rz])


static func save_region(path: String, rd: Dictionary) -> int:
	var blocks: PackedByteArray = rd["blocks"]
	var heightmap: PackedByteArray = rd["heightmap"]
	var size := int(rd["size"])
	var height := int(rd["height"])
	if blocks.size() != size * height * size:
		push_error("RegionIO.save_region: blocks len %d != size*height*size" % blocks.size())
		return FAILED
	if heightmap.size() != size * size:
		push_error("RegionIO.save_region: heightmap len %d != size*size" % heightmap.size())
		return FAILED

	var cblocks: PackedByteArray = blocks.compress(COMPMODE)
	var climate: PackedByteArray = rd.get("biomes",PackedByteArray())
	if not climate.is_empty() and climate.size() != size*size:
		return ERR_INVALID_DATA
	var chm: PackedByteArray = (heightmap + climate).compress(COMPMODE)
	if cblocks.is_empty() or chm.is_empty():
		push_error("RegionIO.save_region: compression failed")
		return ERR_UNAVAILABLE  # distinct from disk errors so callers can branch

	var hdr := PackedByteArray()
	hdr.resize(HEADER_SIZE)  # zero-filled => reserved bytes are 0
	hdr.encode_u32(0, MAGIC)
	hdr[5] = (52+clampi(rd.get('vault_version',1),1,3)) if rd.get('sites53',false) else 0
	if hdr[5]==55 and rd.get('stonework',false): hdr[5]=56
	if hdr[5]==56 and rd.get('shires',false): hdr[5]=57
	hdr[6] = int(rd.get("mine_generated",false))
	hdr[4] = VERSION
	# WaterFlow locates its trailer by adding both payload lengths. Include
	# the survey in the second length, not after the end of the region.
	var roads:Array = rd.get("king_roads",[])
	if not roads.is_empty() and hdr[5] in [55,56,57]:
		hdr[7] = 1
		var begin := chm.size()
		for road:PackedVector3Array in roads:
			var pos := chm.size()
			chm.resize(pos+2+3*road.size())
			chm.encode_u16(pos,road.size())
			pos += 2
			for p:Vector3 in road:
				chm[pos] = floori(p.x)&255
				chm[pos+1] = int(p.y)
				chm[pos+2] = floori(p.z)&255
				pos += 3
		var end := chm.size()
		chm.resize(end+4)
		chm.encode_u32(end,end-begin)
	hdr.encode_s64(8, int(rd["seed"]))
	hdr.encode_s32(16, int(rd["rx"]))
	hdr.encode_s32(20, int(rd["rz"]))
	hdr.encode_u16(24, size)
	hdr.encode_u16(26, height)
	hdr.encode_u16(28, int(rd["sea"]))
	hdr[30] = COMPMODE
	hdr[31] = int(not climate.is_empty())
	hdr.encode_u32(32, cblocks.size())
	hdr.encode_u32(36, chm.size())

	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		f = FileAccess.open(path, FileAccess.WRITE)
		if f == null:
			push_error("RegionIO.save_region: cannot open %s for write (err %s)" % [path, FileAccess.get_open_error()])
			return FileAccess.get_open_error()
	f.store_buffer(hdr)
	f.store_buffer(cblocks)
	f.store_buffer(chm)
	f = null  # flush + close
	return OK


static func vault_revision(site_byte:int) -> int:
	return mini(3,site_byte-52) if site_byte in [53,54,55,56,57] else 0

## Returns the RegionData Dictionary, or {} if required data is invalid.
static func load_region(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("RegionIO.load_region: file not found: %s" % path)
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("RegionIO.load_region: cannot open %s (err %s)" % [path, FileAccess.get_open_error()])
		return {}
	var all := f.get_buffer(f.get_length())
	f = null

	if all.size() < HEADER_SIZE:
		push_error("RegionIO.load_region: %s too short for header (%d B)" % [path, all.size()])
		return {}
	if all.decode_u32(0) != MAGIC:
		push_error("RegionIO.load_region: %s is not a GoDot region file (magic '%s')" % [path, all.slice(0, 4).get_string_from_ascii()])
		return {}
	var ver := all[4]
	if ver < MIN_READABLE_VERSION or ver > VERSION:
		push_error("RegionIO.load_region: %s has format version %d, this build supports v%d..v%d" % [path, ver, MIN_READABLE_VERSION, VERSION])
		return {}
	if all[30] != COMPMODE:
		push_error("RegionIO.load_region: %s payload compression id %d unsupported (want %d)" % [path, all[30], COMPMODE])
		return {}

	var size := all.decode_u16(24)
	var height := all.decode_u16(26)
	if size != WorldGen.REGION_SIZE or height != WorldGen.REGION_HEIGHT:
		push_error("RegionIO.load_region: %s region dims %dx%d unsupported (want %dx%d)" % [path, size, height, WorldGen.REGION_SIZE, WorldGen.REGION_HEIGHT])
		return {}

	var cb_len := all.decode_u32(32)
	var chm_len := all.decode_u32(36)
	var hm_start := HEADER_SIZE + cb_len
	var hm_end := hm_start + chm_len
	var has_survey := ver >= 2 and all[5] in [55,56,57] and all[7] == 1
	# Only a known survey can be missing. Both gzip streams must still
	# decode in full below, and a partial survey has no trustworthy footer.
	var missing := hm_end - all.size()
	if hm_start >= all.size() or missing > (MAX_SURVEY_BYTES if has_survey else 0):
		push_error("RegionIO.load_region: %s truncated (payload lengths %d+%d exceed file)" % [path, cb_len, chm_len])
		return {}

	var cblocks := all.slice(HEADER_SIZE, hm_start)
	var chm := all.slice(hm_start, mini(hm_end, all.size()))
	var roads := []
	if has_survey and missing <= 0 and chm.size() >= 4:
		var end := chm.size()-4
		var begin := end-chm.decode_u32(end)
		if begin>0 and begin<end:
			var cell := Vector2i(all.decode_s32(16),all.decode_s32(20))
			roads = _read_roads(chm,begin,end,cell*size)
	# Godot stops at gzip end. A malformed optional survey must never cost
	# the player a whole region, so do not use it to truncate the stream.
	var blocks: PackedByteArray = cblocks.decompress(size * height * size, COMPMODE)
	if blocks.is_empty() or blocks.size() != size * height * size:
		push_error("RegionIO.load_region: %s voxel payload corrupt (decompress gave %d B)" % [path, blocks.size()])
		return {}
	if all[31] > 1:
		return {}
	var expected := size*size*(1+all[31])
	var heightmap: PackedByteArray = chm.decompress(expected, COMPMODE)
	if heightmap.size() != expected:
		push_error("RegionIO.load_region: %s heightmap payload corrupt (decompress gave %d B)" % [path, heightmap.size()])
		return {}

	var climate := heightmap.slice(size*size)
	heightmap.resize(size*size)
	for biome in climate:
		if biome >= WorldGen.BIOME_NAMES.size():
			return {}
	# M13: skylight is derived on-the-fly by the mesher from the heightmap, so
	# nothing extra is stored or recomputed here — the .gdr stays v1 and a
	# loaded region lights identically to a generated one (same heightmap).
	return {
		"version": ver,  # M13l-F: v1 => byte 15 is a legacy torch (WorldRoot gates its migration on this)
		"seed": all.decode_s64(8),
		"king_roads": roads,
		"sites53": all[5] in [53,54,55,56,57],
		"stonework": ver >= 2 and all[5] in [56,57],
		"shires": ver >= 2 and all[5]==57,
		"mine_generated": ver >= 2 and all[5] in [55,56,57] and all[6] == 1,
		"vault_version": maxi(1,vault_revision(all[5])),
		"rx": all.decode_s32(16),
		"rz": all.decode_s32(20),
		"size": size,
		"height": height,
		"sea": all.decode_u16(28),
		"blocks": blocks,
		"heightmap": heightmap, "biomes": climate,
	}

static func _read_roads(data:PackedByteArray,pos:int,end:int,origin:Vector2i) -> Array:
	var routes := []
	while pos<end:
		if pos+2>end or routes.size()>=MAX_ROADS: return []
		var count := data.decode_u16(pos)
		pos += 2
		if count<2 or count>MAX_ROAD_POINTS or pos+count*3>end: return []
		var route := PackedVector3Array()
		for i in count:
			var p := Vector3(origin.x+data[pos]+.5,data[pos+1],origin.y+data[pos+2]+.5)
			if p.y<1 or p.y>=WorldGen.REGION_HEIGHT-3: return []
			if i:
				var step := (p-route[-1]).abs()
				if maxf(step.x,step.z)!=1 or step.y>1: return []
			route.append(p)
			pos += 3
		routes.append(route)
	return routes
