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
##   height = 256 blocks
##   sea    = 88
##
## Dictionary keys:
##   "seed"      : int            world seed used
##   "rx","rz"   : int            region coords; region covers world columns
##                                x in [rx*256, rx*256+255], z likewise (may be negative)
##   "size"      : int            256
##   "height"    : int            256
##   "sea"       : int            88
##   "blocks"    : PackedByteArray, len 256*256*256 (16 MiB), values = Blocks.Id
##                 FLAT COLUMN-MAJOR indexing (y is fastest):
##                     idx = y + (x << 8) + (z << 16)
##                 i.e. each (x,z) column is 256 contiguous bytes.
##   "biomes"     : PackedByteArray indexed by x + z*256.
##   "king_roads" : 0–4 PackedVector3Array branches, gate/junction to seam.
##                  North, south, west, east with missing directions omitted.
##                  One world feet center per column. Absent on legacy saves.
##   "heightmap" : PackedByteArray, len 256*256, idx = x + z*256
##                 value = y of topmost NON-AIR block in the column, water and
##                 tree leaves included. Every column has a solid y=0 floor
##                 (caves never carve it) so values are 0..255, never empty.
##
## Static helpers (no instance needed):
##   WorldGen.generate_region(seed: int, rx: int, rz: int) -> Dictionary
##   WorldGen.block_at(rd, x, y, z) -> int          (-1 if outside the region)
##   WorldGen.set_block(rd, x, y, z, id: int)       (asserts in-bounds)
##   WorldGen.top_solid(rd, x, z) -> int            (topmost non-air NON-water,
##                                                   -1 if column has none; scans
##                                                   down from heightmap, <=256 iters)
##   WorldGen.column_height(rd, x, z) -> int        (-1 outside; heightmap read)
##   WorldGen.chunk_bytes(rd, cx, cy, cz) -> PackedByteArray
##         16x16x16 copy for the mesher, local idx = y + (lx << 4) + (lz << 8),
##         cx/cy/cz are chunk coords (0..15 / 0..15 / 0..15).
## Determinism: same (seed, rx, rz) => byte-identical RegionData, always.
## Columns and cross-border vegetation sample global coordinates.

const REGION_SIZE := 256
const REGION_HEIGHT := 256
const SEA_LEVEL := 88
const CHUNK := 16

const _IDX_MASK := REGION_HEIGHT - 1  # y bits

static func _idx(x: int, y: int, z: int) -> int:
	return y + (x << 8) + (z << 16)


# ---- static public API ------------------------------------------------------

static func generate_region(seed: int, rx: int, rz: int, join_streets:=true) -> Dictionary:
	var wg := WorldGen.new()
	wg._setup(seed)
	return wg._generate(rx, rz, join_streets)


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
	var colbase := (x << 8) + (z << 16)
	var yy := 255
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
			var src_col := ((cz * CHUNK + lz) << 16) + ((cx * CHUNK + lx) << 8)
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

enum Biome { SEA, COAST, RIVER, MEADOW, WOODS, TAIGA, MARSH, DUNES, MESA, FOOTHILLS, ALPINE }
const BIOME_NAMES := ["Sea","Coast","River","Meadow","Woodland","Pine forest","Marsh","Dunes","Mesa","Foothills","Alpine"]
# Attempts per thousand columns, before local gaps.
const TREES := [0,0,0,3,27,23,7,0,0,9,0]
const FOLIAGE := ["ffffff","ffffff","90ba87","ffffff","b6eab6","99ccd7","bfda89","ffffff","ffffff","d9ddb7","ffffff"]

var _seed := 0
var _land: FastNoiseLite
var _uplift: FastNoiseLite
var _ridges: FastNoiseLite
var _rain: FastNoiseLite
var _heat: FastNoiseLite
var _stream: FastNoiseLite
var _detail: FastNoiseLite
var _caves: FastNoiseLite
var _passage: FastNoiseLite


func _field(offset: int, frequency: float, octaves: int) -> FastNoiseLite:
	var field := FastNoiseLite.new()
	field.seed = _seed + offset
	field.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	field.fractal_type = FastNoiseLite.FRACTAL_FBM
	field.fractal_octaves = octaves
	field.fractal_gain = .42
	field.frequency = frequency
	return field


func _setup(seed: int) -> void:
	_seed = seed
	_land = _field(11,.00085,3)
	_uplift = _field(23,.00115,2)
	_ridges = _field(37,.0032,3)
	_rain = _field(47,.0017,2)
	_heat = _field(59,.00115,2)
	_stream = _field(71,.00138,2)
	_detail = _field(83,.008,3)
	_caves = _field(97,.022,2)
	_passage = _field(109,.016,1)


# x = terrain elevation before water, y = biome. All fields use world coordinates.
func landscape(x: int, z: int) -> Vector2i:
	var land := _land.get_noise_2d(x,z)
	var rain := _rain.get_noise_2d(x,z)
	var heat := _heat.get_noise_2d(x,z)
	var d := _detail.get_noise_2d(x,z)
	var range_mask := smoothstep(.08,.63,_uplift.get_noise_2d(x,z))
	var ridge := 1.0-absf(_ridges.get_noise_2d(x,z))
	var valley := absf(_stream.get_noise_2d(x,z))
	var inland := smoothstep(-.32,.08,land)
	var dry := smoothstep(-.15,.32,heat)*smoothstep(.06,.46,-rain)
	var wet := smoothstep(.22,.58,rain)*(1.0-smoothstep(-.04,.22,land))
	var h := -34.0 + inland*42 + maxf(0,land)*15 + d*3
	h = lerpf(h,1.5+d*5,wet*inland)
	var hills := range_mask*smoothstep(-.29,.21,land)
	# Broad shoulders carry smaller, weathered ridges instead of vertical contour walls.
	var relief := hills*(51+smoothstep(.12,1.04,ridge)*62+d*16)
	# Warm dry highlands erode into shelves. Blend towards steps only within the mesa.
	var shelf := floorf(relief/9.0)*9.0+smoothstep(.55,1.0,fposmod(relief,9.0)/9.0)*9.0
	h += lerpf(relief,shelf,dry*.87)+dry*(5*d+ridge*6)
	# Wide floodplains grade down to channels, fading out in high mountain catchments.
	var channel := (1.0-smoothstep(.012,.15,valley))*(1.0-smoothstep(.08,.55,hills))
	h = lerpf(h,minf(h,-5.0+valley*105),channel)
	# A sheltered starting valley blends into the surrounding continent. No hard spawn pad.
	var distance := Vector2((x-128)*.86,z-128).length() + d*29 + rain*24
	var shelter := 1.0-smoothstep(45,202,distance)
	h = lerpf(h,7.0+d*3+land*3,shelter)
	hills *= 1.0-shelter
	# Preserve tower headroom without cutting the peaks flat.
	if h>105:
		h = 105+34*(1.0-exp(-(h-105)/34.0))
	var height := clampi(roundi(h)+SEA_LEVEL,2,REGION_HEIGHT-28)
	var biome := Biome.MEADOW
	if height < SEA_LEVEL:
		biome = Biome.RIVER if channel > .55 and inland > .71 else Biome.SEA
	elif height <= SEA_LEVEL+1:
		biome = Biome.MARSH if wet>.38 else Biome.COAST
	elif shelter < .82:
		if dry+d*.13>.42:
			biome = Biome.MESA if hills>.15 else Biome.DUNES
		elif h+d*14 >= 60:
			biome = Biome.ALPINE
		elif hills>.18:
			biome = Biome.FOOTHILLS
		elif heat < -.19:
			biome = Biome.TAIGA
		elif wet>.4:
			biome = Biome.MARSH
		elif rain>.06:
			biome = Biome.WOODS
	return Vector2i(height,biome)


func surface_height(gx: int, gz: int) -> int:
	return landscape(gx,gz).x


# Scout unedited terrain for future villages and keeps without loading whole regions.
# This is a coarse suitability check. Placement must still validate every footprint cell.
func settlement_candidate(x: int, z: int, radius := 32, tolerance := 3) -> bool:
	var center := landscape(x,z)
	if center.y not in [Biome.MEADOW,Biome.WOODS,Biome.TAIGA,Biome.DUNES]:
		return false
	if radius<1 or tolerance<0:
		return false
	var steps := ceili(radius/8.0)
	for j in range(-steps,steps+1):
		for i in range(-steps,steps+1):
			var h := surface_height(x+clampi(i*8,-radius,radius),z+clampi(j*8,-radius,radius))
			if h<=SEA_LEVEL+1 or absi(h-center.x)>tolerance:
				return false
	return true


static func pine(hv: int) -> Dictionary:
	var tree := {}
	var height := 8 + (hv>>14)%5
	for y in range(2,height+1):
		var radius := 0 if y==height else (1 if y%2 or y>=height-3 else 2)
		for x in range(-radius,radius+1):
			for z in range(-radius,radius+1):
				if x*x+z*z<=radius*radius+1:
					tree[Vector3i(x,y,z)] = Blocks.Id.LEAF
	for y in height-1:
		tree[Vector3i(0,y,0)] = Blocks.Id.LOG
	return tree


func _outcrops(blocks: PackedByteArray, heights: PackedByteArray, hm: PackedByteArray, biomes: PackedByteArray, origin: Vector2i) -> void:
	var falls := 0
	for z in range(6,250,5):
		for x in range(6,250,5):
			var roll := _hash2(_seed+918,origin.x+x,origin.y+z)
			var i := x+z*256
			var h := heights[i]
			if h<93: continue
			if falls<3 and h>112 and roll%7==0:
				for step in [1,-1,256,-256]:
					var end: int = i+4*step
					if heights[end]>h-5: continue
					# Cut a spring into the uphill side, then spill into a plunge pool.
					for n in 5:
						var j: int = i+n*step
						var level := h if n<4 else heights[end]
						for y in range(mini(heights[j],heights[end] if n==3 else level),maxi(h,heights[j])+2):
							blocks[(j<<8)+y] = Blocks.Id.WATER if y<=h else Blocks.Id.AIR
						hm[j] = h
					for delta in [1,-1,256,-256]:
						var j: int = end+delta
						if heights[j]==heights[end]:
							blocks[(j<<8)+heights[j]] = Blocks.Id.WATER
					falls += 1
					break
			if roll%100 >= (6 if biomes[i] in [Biome.FOOTHILLS,Biome.TAIGA,Biome.MESA] else 1): continue
			for d in [0,1,-1,256,-256]:
				var j: int = i+d
				if hm[j]!=heights[j] or abs(heights[j]-h)>1: continue
				for y in range(heights[j]+1,h+(3 if d==0 else 2)):
					blocks[(j<<8)+y] = Blocks.Id.SANDSTONE if biomes[i]==Biome.MESA else Blocks.Id.STONE
					hm[j] = y


func _generate(rx: int, rz: int, join_streets:=true) -> Dictionary:
	var blocks := PackedByteArray()
	var hm := PackedByteArray()
	var heights := PackedByteArray()
	var biomes := PackedByteArray()
	for data in [hm,heights,biomes]:
		data.resize(65536)
	var origin := Vector2i(rx,rz)*REGION_SIZE
	# Copy repeated strata as whole columns, avoiding millions of interpreted stone writes.
	var columns := {}
	for z in REGION_SIZE:
		for x in REGION_SIZE:
			var sample := landscape(origin.x+x,origin.y+z)
			var h := sample.x
			var biome := sample.y
			var i := x+z*256
			heights[i] = h
			biomes[i] = biome
			hm[i] = maxi(h,SEA_LEVEL)
			if not columns.has(sample):
				var column := PackedByteArray()
				column.resize(h+1)
				column.fill(Blocks.Id.STONE)
				var top := Blocks.Id.GRASS
				var soil := Blocks.Id.DIRT
				match biome:
					Biome.SEA,Biome.COAST,Biome.DUNES:
						top = Blocks.Id.SAND
						soil = Blocks.Id.SANDSTONE if biome==Biome.DUNES else Blocks.Id.SAND
					Biome.RIVER:
						top = Blocks.Id.GRAVEL
					Biome.MESA:
						top = Blocks.Id.SANDSTONE
						soil = Blocks.Id.SANDSTONE
					Biome.ALPINE:
						top = Blocks.Id.STONE
						soil = Blocks.Id.STONE
				for y in range(maxi(1,h-4),h):
					column[y] = soil
				column[h] = top
				column.resize(REGION_HEIGHT)
				for y in range(h+1,SEA_LEVEL+1):
					column[y] = Blocks.Id.WATER
				columns[sample] = column
			blocks.append_array(columns[sample])

	# Intersect two 3D fields to form tunnels below the three-block crust.
	for z in REGION_SIZE:
		for x in REGION_SIZE:
			var base := _idx(x,0,z)
			var ceiling := heights[x+z*256]-3
			for y in range(2,ceiling,4):
				var a := _caves.get_noise_3d(origin.x+x,y,origin.y+z)
				if absf(a) > .13:
					continue
				var b := _passage.get_noise_3d(origin.x+x,y,origin.y+z)
				if a*a+b*b < .016:
					# Leave broken shelves only on the floor of a new deep
					# opening, never across vertically connected passages.
					var floor_y := y
					if y<=14 and blocks[base+y-1]==Blocks.Id.STONE:
						var fault := _hash2(_seed+y,origin.x+x,origin.y+z)
						if fault%7==0: floor_y+=1+int((fault>>8)%5==0)
					for yy in range(floor_y,mini(y+4,ceiling)):
						blocks[base+yy] = Blocks.Id.AIR
	_place_ores(blocks,rx,rz)
	_outcrops(blocks,heights,hm,biomes,origin)
	# Also evaluate trunks outside this region so canopies cross boundaries.
	for z in range(-3,259):
		for x in range(-3,259):
			var gx := origin.x+x
			var gz := origin.y+z
			var hv := _hash2(_seed,gx,gz)
			if hv%1000 >= 27:
				continue
			var here := x>=0 and x<256 and z>=0 and z<256
			var sample := Vector2i(heights[x+z*256],biomes[x+z*256]) if here else landscape(gx,gz)
			if hv%1000 >= TREES[sample.y] or sample.x<=SEA_LEVEL+1:
				continue
			if sample.y==Biome.TAIGA:
				hv += (4-(hv>>12)%5)<<12
			var shape := pine(hv) if sample.y==Biome.TAIGA else tree_shape(hv)
			for off: Vector3i in shape:
				var px := x+off.x
				var pz := z+off.z
				if px<0 or px>=256 or pz<0 or pz>=256:
					continue
				var ly := sample.x+1+off.y
				var idx := _idx(px,ly,pz)
				if blocks[idx] == Blocks.Id.AIR or blocks[idx] == Blocks.Id.LEAF:
					blocks[idx] = shape[off]
					var col := px + pz*256
					hm[col] = maxi(hm[col],ly)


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
			if biomes[gi] in [Biome.TAIGA,Biome.FOOTHILLS] and roll%3 != 0:
				continue
			if (roll>>12)%100 < (17 if patch%5 == 0 else 2):
				pid = Blocks.Id.FLOWER_RED + int(((patch if roll%5 else roll)>>9)%5)
			elif (roll>>24)%100 < 25+(patch>>18)%48:
				pid = Blocks.Id.GRASS_TUFT
			if pid>=Blocks.Id.FLOWER_RED:
				if biomes[gi]==Biome.TAIGA: pid = Blocks.Id.FLOWER_PINK
				if biomes[gi]==Biome.WOODS: pid = Blocks.Id.FLOWER_BLUE
			if pid >= 0:
				blocks[_idx(x, ty + 1, z)] = pid
				# heightmap NOT bumped: plants ride on top of grass and the
				# surface consumers (spawn/trees/raycast law) read the last
				# SOLID cell; hm already points at the grass block itself.

	var sites = preload("res://scripts/realm_sites.gd")
	var town := sites.plan(self,rx,rz)
	sites.new().build(town,blocks,hm)
	var vault=preload("res://scripts/deep_vault.gd")
	var wing := vault.plan(self,rx,rz)
	vault.build(wing,blocks,hm)
	var mines = preload("res://scripts/old_mines_plan.gd")
	var mine := mines.plan(self,rx,rz,town,wing)
	mines.build(mine,blocks)
	# M13: skylight is computed ON-THE-FLY by the mesher from the heightmap
	# (Lighting.column_light), so no light array is stored here — zero gen cost,
	# and dig/place need no re-propagation because the heightmap is the only
	# state and it is already maintained by apply_edit_static.
	var rd := {
		"seed": _seed, "rx": rx, "rz": rz,
		"sites53": true, "old_mine": mine, "mine_generated": not mine.is_empty(),
		"vault_version": 3,
		"stonework": town.has('charter') or town.has('district_seed'),
		"shires": town.has('district_seed'),
		"size": REGION_SIZE, "height": REGION_HEIGHT, "sea": SEA_LEVEL,
		"blocks": blocks, "heightmap": hm, "biomes": biomes,
	}
	rd.king_roads = preload("res://scripts/king_roads.gd").new().build(self,rd,heights,town,wing)
	preload("res://scripts/crown_terraces.gd").grade(rd,town,join_streets)
	return rd

# Per 16x16 world column: attempts, chance %, min/max Y, min/max vein length.
# Small rare veins run first. Only existing stone is replaced, never cave air,
# the protected floor, trees, construction or blocks in an already saved region.
const DEPOSITS := [
	[Blocks.Id.DIAMOND_ORE, 2, 35, 2, 30, 2, 5],
	[Blocks.Id.GOLD_ORE, 4, 65, 8, 56, 3, 7],
	[Blocks.Id.IRON_ORE, 17, 100, 12, 98, 5, 10],
	[Blocks.Id.COAL_ORE, 27, 100, 26, 142, 7, 13],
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
					# Bias vein starts downward without changing the rare
					# upper limit or subsequent random walk draw order.
					if spec[0] in [Blocks.Id.DIAMOND_ORE,Blocks.Id.GOLD_ORE]:
						var t := inverse_lerp(float(spec[3]),float(spec[4]),float(p.y))
						p.y = roundi(lerpf(spec[3],spec[4],t*t*t))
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
