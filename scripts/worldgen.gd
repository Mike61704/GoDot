class_name WorldGen
extends RefCounted
## Deterministic terrain generator for GoDot (task W1).
##
## ============================================================================
## RegionData interface v1  (the contract for mesher / save / gameplay)
## ============================================================================
## A RegionData is a plain Dictionary — no scene or Node references, safe to
## pass around, serialize (dict <-> var_to_bytes / region files) and free.
##
## Constants (all regions identical):
##   size   = 256 columns per side (16x16 chunks of 16)
##   height = 64 blocks
##   sea    = 20
##
## Dictionary keys:
##   "seed"      : int            world seed used
##   "rx","rz"   : int            region coords; region covers world columns
##                                x in [rx*256, rx*256+255], z likewise (may be negative)
##   "size"      : int            256
##   "height"    : int            64
##   "sea"       : int            20
##   "blocks"    : PackedByteArray, len 256*256*64 (4 MiB), values = Blocks.Id
##                 FLAT COLUMN-MAJOR indexing (y is fastest):
##                     idx = y + (x << 6) + (z << 14)
##                 i.e. each (x,z) column is 64 contiguous bytes.
##   "heightmap" : PackedByteArray, len 256*256, idx = x + z*256
##                 value = y of topmost NON-AIR block in the column, water and
##                 tree leaves included. Every column has a solid y=0 floor
##                 (caves never carve it) so values are 0..63, never empty.
##
## Static helpers (no instance needed):
##   WorldGen.generate_region(seed: int, rx: int, rz: int) -> Dictionary
##   WorldGen.block_at(rd, x, y, z) -> int          (-1 if outside the region)
##   WorldGen.set_block(rd, x, y, z, id: int)       (asserts in-bounds)
##   WorldGen.top_solid(rd, x, z) -> int            (topmost non-air NON-water,
##                                                   -1 if column has none; scans
##                                                   down from heightmap, <=64 iters)
##   WorldGen.column_height(rd, x, z) -> int        (-1 outside; heightmap read)
##   WorldGen.chunk_bytes(rd, cx, cy, cz) -> PackedByteArray
##         16x16x16 copy for the mesher, local idx = y + (lx << 4) + (lz << 8),
##         cx/cy/cz are chunk coords (0..15 / 0..3 / 0..15).
## Determinism: same (seed, rx, rz) => byte-identical RegionData, always.
## All noise is sampled in GLOBAL world coords, so heightmaps are seamless
## across region borders. Trees are planted only where their blob (r<=2) fits
## inside the region (3-block border margin) => no duplicates/holes between
## neighbouring regions, at the cost of a sparse treeline exactly on borders.
## ============================================================================

const REGION_SIZE := 256
const REGION_HEIGHT := 64
const SEA_LEVEL := 20
const CHUNK := 16

const _IDX_MASK := REGION_HEIGHT - 1  # y bits

static func _idx(x: int, y: int, z: int) -> int:
	return y + (x << 6) + (z << 14)


# ---- static public API ------------------------------------------------------

static func generate_region(seed: int, rx: int, rz: int) -> Dictionary:
	var wg := WorldGen.new()
	wg._setup(seed)
	return wg._generate(rx, rz)


static func block_at(rd: Dictionary, x: int, y: int, z: int) -> int:
	if x < 0 or x >= REGION_SIZE or z < 0 or z >= REGION_SIZE or y < 0 or y >= REGION_HEIGHT:
		return -1
	var blocks: PackedByteArray = rd["blocks"]
	return blocks[_idx(x, y, z)]


static func set_block(rd: Dictionary, x: int, y: int, z: int, id: int) -> void:
	assert(x >= 0 and x < REGION_SIZE and z >= 0 and z < REGION_SIZE and y >= 0 and y < REGION_HEIGHT)
	var blocks: PackedByteArray = rd["blocks"]
	blocks[_idx(x, y, z)] = id
	# M13b: keep the heightmap consistent with blocks. Skylight is derived from
	# hm, so a stale hm after a dig/place would bake wrong light. This is the
	# same topmost-non-air scan apply_edit_static does; doing it HERE means every
	# caller (live edits AND the regen-mirror in ghost/stream tests) agrees, so
	# regen==loaded holds. Guarded: synthetic test dicts may have no heightmap.
	if not rd.has("heightmap"):
		return
	var hm: PackedByteArray = rd["heightmap"]
	var colbase := (x << 6) + (z << 14)
	var yy := 63
	while yy > 0 and blocks[colbase + yy] == Blocks.Id.AIR:
		yy -= 1
	hm[x + z * REGION_SIZE] = yy


static func column_height(rd: Dictionary, x: int, z: int) -> int:
	if x < 0 or x >= REGION_SIZE or z < 0 or z >= REGION_SIZE:
		return -1
	var hm: PackedByteArray = rd["heightmap"]
	return hm[x + z * REGION_SIZE]


static func top_solid(rd: Dictionary, x: int, z: int) -> int:
	var y: int = column_height(rd, x, z)
	while y >= 0 and not Blocks.is_solid(block_at(rd, x, y, z)):
		y -= 1
	return y


static func chunk_bytes(rd: Dictionary, cx: int, cy: int, cz: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(CHUNK * CHUNK * CHUNK)  # all zero == Blocks.AIR
	var blocks: PackedByteArray = rd["blocks"]
	for lz in CHUNK:
		for lx in CHUNK:
			var src_col := ((cz * CHUNK + lz) << 14) + ((cx * CHUNK + lx) << 6)
			var dst_col := (lz << 8) + (lx << 4)
			for ly in CHUNK:
				out[dst_col + ly] = blocks[src_col + cy * CHUNK + ly]
	return out


# ---- deterministic column hash (splitmix-flavored, int64 wrap is defined) ---

static func _mix(n: int) -> int:
	n = (n ^ (n >> 30)) * -4658895288449192103  # 0xBF58476D1CE4E5B9
	n = (n ^ (n >> 27)) * -7723592293110705685  # 0x94D049BB133111EB
	return n ^ (n >> 31)


## Stable per-world-column hash. Negative coords mix fine (int64 wraps).
# Coordinates relative to the first log. Both natural and planted trees
# use this footprint, bounded to three blocks on either side.
static func tree_shape(hv: int) -> Dictionary:
	var shape := {}
	var kind := (hv >> 12) % 5
	var pine := kind == 4
	var height := [3,4,5,7,8][kind] as int
	height += (hv >> 20) % 2
	for y in height:
		shape[Vector3i(0,y,0)] = Blocks.Id.LOG
	var layers := [2,2,3,3,2] if kind == 3 else [2,2,1]
	if kind == 0: layers = [1,2,1]
	if pine: layers = [2,2,1,2,1,1,0]
	for i in layers.size():
		var radius: int = layers[i]
		var y := height + i - layers.size() + 1
		for x in range(-radius,radius+1):
			for z in range(-radius,radius+1):
				var d := x*x+z*z
				var roll := _hash2(hv+y,x,z)%100
				if d > radius*radius+1 or (d >= radius*radius and d > 1 and roll < 30): continue
				var pos := Vector3i(x,y,z)
				if not shape.has(pos): shape[pos] = Blocks.Id.LEAF
	return shape


static func _hash2(seed: int, gx: int, gz: int) -> int:
	var n := gx * -7046029254386353131 + gz * -4658895288449192103 + seed * -7723592293110705685
	n = _mix(n ^ (seed >> 7))
	return n & 0x3FFFFFFFFFFFFFFF  # positive, top bit off


# ---- internals ---------------------------------------------------------------

var _seed := 0
var _base: FastNoiseLite    # rolling continent/hills
var _mount: FastNoiseLite   # ridged mountain mask
var _detail: FastNoiseLite  # small bumps
var _caves: FastNoiseLite   # 3D swiss-cheese


func _setup(seed: int) -> void:
	_seed = seed
	_base = FastNoiseLite.new()
	_base.seed = seed
	_base.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_base.fractal_type = FastNoiseLite.FRACTAL_FBM
	_base.fractal_octaves = 3   # M13e: 4->3, drop the choppiest octave for plains
	_base.fractal_lacunarity = 2.0
	_base.fractal_gain = 0.5
	_base.frequency = 0.0035

	_mount = FastNoiseLite.new()
	_mount.seed = seed + 1
	_mount.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_mount.frequency = 0.0045

	_detail = FastNoiseLite.new()
	_detail.seed = seed + 2
	_detail.noise_type = FastNoiseLite.TYPE_PERLIN
	_detail.frequency = 0.02

	_caves = FastNoiseLite.new()
	_caves.seed = seed + 3
	_caves.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_caves.fractal_type = FastNoiseLite.FRACTAL_FBM
	_caves.fractal_octaves = 2
	_caves.frequency = 0.035


## Terrain surface height (before water/trees) at global column (gx, gz).
## Kept as an instance method so gameplay/dev tools can re-query it cheaply.
func surface_height(gx: int, gz: int) -> int:
	var b := _base.get_noise_2d(gx, gz)            # ~[-1,1] rolling terrain
	# M13e (Mike 11-23: "can't find a decent flat ground anywhere ... balance
	# hills/water/flat"): compress the base toward 0 with a square law so the
	# lowlands flatten into broad buildable plains while peaks stay sharp.
	# Amplitude 40->26 and one fewer base octave (set in _setup) smooth the
	# rolling; detail 3->1.5 kills the chop. The ridged t^2 term keeps the
	# mountains dramatic, so we get plains AND peaks, not just hills everywhere.
	var bc := b * absf(b)   # = sign(b)*b^2: compress toward 0 (plains), keep peaks
	var mv := _mount.get_noise_2d(gx, gz)
	var ridge := 1.0 - absf(mv)                    # ridged peaks
	var t := clampf((ridge - 0.72) / 0.28, 0.0, 1.0)  # M13e: rarer, sharper peaks
	var d := _detail.get_noise_2d(gx, gz)
	var hf := 20.0 + bc * 22.0 + d * 1.5 + t * t * 42.0
	return clampi(int(hf + 0.5), 1, REGION_HEIGHT - 4)  # 1..60


func _generate(rx: int, rz: int) -> Dictionary:
	var n := REGION_SIZE * REGION_SIZE * REGION_HEIGHT
	var blocks := PackedByteArray()
	blocks.resize(n)  # implicitly all AIR
	var hm := PackedByteArray()
	hm.resize(REGION_SIZE * REGION_SIZE)
	var heights := PackedByteArray()
	heights.resize(REGION_SIZE * REGION_SIZE)  # raw terrain h per column (pre-water)

	# M13e perf probe (env VG_GEN_PROFILE=1): per-pass timing, silent otherwise.
	var _gp := OS.get_environment("VG_GEN_PROFILE") != ""
	var _t0 := Time.get_ticks_msec()
	# Pass 1: columns — stone/dirt, grass or sand cap, water fill, heightmap.
	for z in REGION_SIZE:
		var gz := rz * REGION_SIZE + z
		for x in REGION_SIZE:
			var gx := rx * REGION_SIZE + x
			var h := surface_height(gx, gz)
			var base := (x << 6) + (z << 14)
			var stone_top := maxi(h - 3, 0)  # y in [0, stone_top) is stone
			for y in stone_top:
				blocks[base + y] = Blocks.Id.STONE
			for y in range(stone_top, h):
				blocks[base + y] = Blocks.Id.DIRT
			# Surface cap: grass on land, sand on the submerged sea floor. The
			# shoreline sand fringe is applied in pass 1b (it needs neighbour
			# heights, which only exist once every column is measured).
			blocks[base + h] = Blocks.Id.SAND if h < SEA_LEVEL else Blocks.Id.GRASS
			for y in range(h + 1, SEA_LEVEL + 1):
				blocks[base + y] = Blocks.Id.WATER
			var i := x + z * REGION_SIZE
			heights[i] = h
			hm[i] = maxi(h, SEA_LEVEL)  # water surface is the topmost non-air block

	var _t1 := Time.get_ticks_msec()
	# Pass 1b (M13e, Mike 11-23: "only have sand go maybe 2 blocks around
	# water, the rest of the flat areas should be grass"): land tops flip to
	# SAND only within a 2-block fringe of water. The naive "test every column's
	# 5x5" version cost ~400 ms of interpreted GDScript loop in a WATER-POOR
	# region (region (1,0) seed 4242 blew the 500 ms stream budget at 733 ms),
	# because it paid the full 25-cell probe on every low column regardless of
	# how far it was from water. Instead DILATE outward from the sea-floor mask:
	# cost scales with water area, so a flat grass region pays almost nothing.
	# In-region marks hit the cached heights[]/beach[] arrays; only region-edge
	# land cells (~4%) consult the pure cross-region surface_height().
	var beach := PackedByteArray()
	beach.resize(REGION_SIZE * REGION_SIZE)
	for z in REGION_SIZE:
		for x in REGION_SIZE:
			if heights[x + z * REGION_SIZE] < SEA_LEVEL:
				beach[x + z * REGION_SIZE] = 1  # submerged sea floor
	# dilate the sea-floor mask 2 blocks outward -> the beach fringe. Read the
	# source from the immutable heights[] (NOT beach[], which we are writing):
	# reading the live array would let freshly-marked cells dilate again as the
	# sweep passes them and flood-fill the whole region into sand.
	for z in REGION_SIZE:
		for x in REGION_SIZE:
			if heights[x + z * REGION_SIZE] >= SEA_LEVEL:
				continue
			for dz in range(-2, 3):
				var lz := z + dz
				if lz < 0 or lz >= REGION_SIZE:
					continue
				for dx in range(-2, 3):
					var lx := x + dx
					if lx >= 0 and lx < REGION_SIZE:
						beach[lx + lz * REGION_SIZE] = 1
	# cross-region fringe: land cells hugging a region edge whose NEIGHBOUR
	# region has water within 2 blocks (the dilation only sees in-region water).
	for z in REGION_SIZE:
		for x in REGION_SIZE:
			if x >= 2 and x <= REGION_SIZE - 3 and z >= 2 and z <= REGION_SIZE - 3:
				continue
			var ie := x + z * REGION_SIZE
			if heights[ie] < SEA_LEVEL:
				continue  # already sea floor
			var gxe := rx * REGION_SIZE + x
			var gze := rz * REGION_SIZE + z
			for dz in range(-2, 3):
				for dx in range(-2, 3):
					if surface_height(gxe + dx, gze + dz) < SEA_LEVEL:
						beach[ie] = 1
						break
				if beach[ie] == 1:
					break
	# apply: beach land tops become sand (sea floor was already capped in pass 1)
	for z in REGION_SIZE:
		for x in REGION_SIZE:
			var ia := x + z * REGION_SIZE
			if beach[ia] == 1 and heights[ia] >= SEA_LEVEL:
				blocks[(x << 6) + (z << 14) + heights[ia]] = Blocks.Id.SAND

	var _t2 := Time.get_ticks_msec()
	# Pass 2: caves — 3D noise, carve only underground (keep y=0 bedrock and a
	# 2-block crust under the surface so caves rarely break the grass/sea floor).
	# Sampled every 2nd y (cave wavelength >> 2 blocks; halves noise cost).
	for z in REGION_SIZE:
		var gz := rz * REGION_SIZE + z
		for x in REGION_SIZE:
			var gx := rx * REGION_SIZE + x
			var h := heights[x + z * REGION_SIZE]
			if h < 4:
				continue
			var base := (x << 6) + (z << 14)
			var y := 1
			while y < h - 1:  # crust stays at h-1 and h
				var c := _caves.get_noise_3d(gx, y, gz)
				if absf(c) < 0.055:
					for yy in range(y, mini(y + 2, h - 1)):
						var id := blocks[base + yy]
						if id == Blocks.Id.STONE or id == Blocks.Id.DIRT or id == Blocks.Id.SAND:
							blocks[base + yy] = Blocks.Id.AIR
				y += 2

	_place_ores(blocks, rx, rz)
	var _t3 := Time.get_ticks_msec()
	# Pass 3: sparse trees on grass only, fully inside the region (3-block
	# margin so the leaf blob never crosses a region border).
	for z in range(3, REGION_SIZE - 3):
		for x in range(3, REGION_SIZE - 3):
			var h := heights[x + z * REGION_SIZE]
			if h <= SEA_LEVEL + 1 or h > REGION_HEIGHT - 11:
				continue
			var base := (x << 6) + (z << 14)
			if blocks[base + h] != Blocks.Id.GRASS:
				continue
			var hv := _hash2(_seed, rx * REGION_SIZE + x, rz * REGION_SIZE + z)
			# M13e (Mike 11-23: "we really pack a ton of trees on every seed"):
			# the sand->grass fringe roughly DOUBLED the tree-eligible area (trees
			# only spawn on grass, and lowland that used to be sand is now grass),
			# so the old 3% rate produced a far denser forest than before. Halve
			# the rate to 1.5% -> back to the density Mike was happy with, plus
			# less leaf geometry (gen, mesh, and the canopy overdraw he feels).
			if hv % 200 >= 3:  # ~1.5% of eligible columns (was 3%)
				continue
			var shape := tree_shape(hv)
			for off: Vector3i in shape:
				var px := x + off.x
				var pz := z + off.z
				var ly := h + 1 + off.y
				var idx := _idx(px,ly,pz)
				if blocks[idx] == Blocks.Id.AIR or blocks[idx] == Blocks.Id.LEAF:
					blocks[idx] = shape[off]
					var col := px + pz*REGION_SIZE
					hm[col] = maxi(hm[col],ly)

	var _t4 := Time.get_ticks_msec()
	# ---- M11 MEADOW pass (Mike: "grass and flowers of a few different
	# colors"): deterministic per-column scatter ON TOP of the finished
	# terrain, same splitmix family as every other seeded decision. Runs
	# AFTER terrain+trees so heights are final; one hash per column, pure
	# integer buckets => region bytes are a function of (seed, rx, rz)
	# alone, cross-process identical (battery proves it; masters REBASE
	# because the world genuinely changed — announced in commit + README).
	for z in REGION_SIZE:
		for x in REGION_SIZE:
			var gi := x + z * REGION_SIZE
			var ty: int = heights[gi]         # M13b: GRASS surface, NOT the
			# canopy-bumped hm. Trees raise hm to the leaf top, which used to
			# make line 271 see a LEAF and skip every forest column -> bare
			# floors. heights is the pre-tree terrain top, so tufts now grow on
			# forest floors too (Mike 11-23: "grass all over ... any blocks with
			# grass").
			if ty + 1 >= REGION_HEIGHT or blocks[_idx(x, ty, z)] != Blocks.Id.GRASS:
				continue                      # grass blocks only, never sand/water
			if blocks[_idx(x, ty + 1, z)] != Blocks.Id.AIR:
				continue                      # trunk directly overhead: skip
			var gx := (rx << 8) + x
			var gz := (rz << 8) + z
			var roll := _hash2(_seed ^ 0x4D454144,gx,gz)
			# Jitter patch boundaries so flower stands fade into shorter grass.
			var patch := _hash2(_seed+123,(gx+int(roll%4))>>3,(gz+int((roll>>5)%4))>>3)
			var pid := -1
			if (roll>>12)%100 < (17 if patch%5 == 0 else 2):
				pid = Blocks.Id.FLOWER_RED + int(((patch if roll%5 else roll)>>9)%5)
			elif (roll>>24)%100 < 25+(patch>>18)%48:
				pid = Blocks.Id.GRASS_TUFT
			if pid >= 0:
				blocks[_idx(x, ty + 1, z)] = pid
				# heightmap NOT bumped: plants ride on top of grass and the
				# surface consumers (spawn/trees/raycast law) read the last
				# SOLID cell; hm already points at the grass block itself.

	# M13: skylight is computed ON-THE-FLY by the mesher from the heightmap
	# (Lighting.column_light), so no light array is stored here — zero gen cost,
	# and dig/place need no re-propagation because the heightmap is the only
	# state and it is already maintained by apply_edit_static.
	if _gp:
		print("GENPROF rx=%d rz=%d | p1=%d p1b=%d caves=%d trees=%d meadow=%d total=%d" % [
			rx, rz, _t1 - _t0, _t2 - _t1, _t3 - _t2, _t4 - _t3,
			Time.get_ticks_msec() - _t4, Time.get_ticks_msec() - _t0])
	return {
		"seed": _seed, "rx": rx, "rz": rz,
		"size": REGION_SIZE, "height": REGION_HEIGHT, "sea": SEA_LEVEL,
		"blocks": blocks, "heightmap": hm,
	}

# Per 16x16 world column: attempts, chance %, min/max Y, min/max vein length.
# Small rare veins run first. Only existing stone is replaced, never cave air,
# the protected floor, trees, construction or blocks in an already saved region.
const DEPOSITS := [
	[Blocks.Id.DIAMOND_ORE, 1, 38, 1, 8, 2, 5],
	[Blocks.Id.GOLD_ORE, 2, 65, 2, 14, 3, 7],
	[Blocks.Id.IRON_ORE, 8, 100, 3, 25, 5, 10],
	[Blocks.Id.COAL_ORE, 12, 100, 4, 34, 7, 13],
]
const STEPS := [Vector3i.RIGHT,Vector3i.LEFT,Vector3i.UP,Vector3i.DOWN,Vector3i.BACK,Vector3i.FORWARD]


func _place_ores(blocks: PackedByteArray, rx: int, rz: int) -> void:
	# Regenerate a one-chunk halo of starting points. A vein is shorter than
	# 16 cells, so adjacent regions agree without writing into each other.
	var rng := RandomNumberGenerator.new()
	for spec in DEPOSITS:
		for cz in range(-1,17):
			for cx in range(-1,17):
				rng.seed = _hash2(_seed ^ (int(spec[0]) * 7919), rx*16+cx, rz*16+cz)
				for attempt in int(spec[1]):
					if rng.randi_range(1,100) > spec[2]:
						continue
					var p := Vector3i(cx*16+rng.randi_range(0,15),rng.randi_range(spec[3],spec[4]),cz*16+rng.randi_range(0,15))
					var direction := rng.randi_range(0,5)
					for step in rng.randi_range(spec[5],spec[6]):
						if p.x >= 0 and p.z >= 0 and p.x < 256 and p.z < 256:
							var index := _idx(p.x,p.y,p.z)
							if blocks[index] == Blocks.Id.STONE:
								blocks[index] = spec[0]
						if rng.randi_range(0,3) != 0:
							direction = rng.randi_range(0,5)
						p += STEPS[direction]
						p.y = clampi(p.y,spec[3],spec[4])
