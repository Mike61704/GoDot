class_name Mesher
extends RefCounted
## Builds a renderable ArrayMesh from one 16x16x16 chunk of a RegionData (W2).
##
## ============================================================================
## Public API (contract for W3 renderer / W4 save streaming)
## ============================================================================
## Mesher.build_chunk_mesh(rd: Dictionary, cx: int, cy: int, cz: int) -> ArrayMesh
##   rd           : RegionData dict per the W1 contract (scripts/worldgen.gd header)
##   cx, cz       : REGION-LOCAL chunk coords 0..15 (world col = rd.rx*256 + cx*16)
##   cy           : region-local chunk coord 0..3 (y is 64 total)
##   Returns a fresh ArrayMesh, 1-2 surfaces:
##     surface 0 = opaque blocks (always present unless chunk fully empty -> empty mesh)
##     surface 1 = water         (only present if the chunk has visible water)
##   Materials are baked onto the surfaces (opaque mat + transparent water mat),
##   block color x per-face tint lives in the mesh COLOR channel (vertex color)
##   and MULTIPLIES the atlas albedo (M3a: TexturesAtlas tile per block id via
##   the TEX_UV channel — palette hue + directional tint stay unchanged in
##   COLOR so world_root/persist hashes of that channel are untouched),
##   so the renderer just needs parent + transform. Count triangles per surface
##   via mesh.surface_get_arrays() (see tests/mesher_test.gd::_count_tris).
##
## Face-culling rules (single source of truth: Blocks.is_opaque / is_fluid):
##   opaque voxel: emit face iff neighbor is NOT opaque (air or water visible).
##   water voxel : emit face iff neighbor is AIR only (water↔water and
##                 water↔opaque are culled; the opaque block draws its own face
##                 against water so underwater cliffs stay visible).
##   y < 0                    -> treated as SOLID (y=0 floor is never carved).
##   y >= height              -> treated as AIR (top faces always drawn).
##   x/z outside this region  -> AIR if no neighbor provided (boundary walls
##                 drawn); M3b adds optional 5th arg nbrs =
##                 {west,north,east,south -> loaded neighbor RegionData dict}:
##                 faces toward a LOADED side are culled against that region's
##                 blocks (no doubled faces at the shared plane), toward an
##                 unloaded side keep the AIR-wall convention. Unloaded
##                 neighbors must trigger a rebuild of the affected border
##                 chunks on arrival/departure — see world_root.gd streamer.
## ============================================================================

const CHUNK := 16  # same as WorldGen.CHUNK; duplicated to keep the hot loop self-contained

# Minecraft-ish directional read: top brightest, sides mid (X darker than Z so
# the sun direction reads), bottom darkest. Applied multiplicatively to the
# palette color and stored per-vertex in the mesh COLOR channel — with M3a
# texturing these become the MODULATE over the atlas tile (albedo x vertex
# color), ratios exactly as W2 shipped them so old captures still read.
const TINT_TOP := Color(1.00, 1.00, 1.00)
const TINT_BOTTOM := Color(0.45, 0.45, 0.45)
const TINT_X := Color(0.62, 0.62, 0.62)
const TINT_Z := Color(0.78, 0.78, 0.78)

# For each of the 6 faces: [normal, tint, 4 unit-cube corners].
# Corner rings run CCW when viewed from outside (the math convention).
const FACES: Array = [
	[Vector3(1, 0, 0),  TINT_X,     Vector3(1, 0, 1), Vector3(1, 0, 0), Vector3(1, 1, 0), Vector3(1, 1, 1)],
	[Vector3(-1, 0, 0), TINT_X,     Vector3(0, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 1), Vector3(0, 1, 0)],
	[Vector3(0, 1, 0),  TINT_TOP,   Vector3(0, 1, 1), Vector3(1, 1, 1), Vector3(1, 1, 0), Vector3(0, 1, 0)],
	[Vector3(0, -1, 0), TINT_BOTTOM,Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 0, 1), Vector3(0, 0, 1)],
	[Vector3(0, 0, 1),  TINT_Z,     Vector3(0, 0, 1), Vector3(1, 0, 1), Vector3(1, 1, 1), Vector3(0, 1, 1)],
	[Vector3(0, 0, -1), TINT_Z,     Vector3(1, 0, 0), Vector3(0, 0, 0), Vector3(0, 1, 0), Vector3(1, 1, 0)],
]

# M3a face UV rings, one per FACES entry, (ul, vl) per corner c0..c3 in 0..1
# tile space. vl runs with image-V (1 = tile bottom row): on SIDE faces this
# pins texture-v to world y (log bark streaks stay vertical), on top/bottom to
# the z axis; bottom face is vertically mirrored so tiles don't read flipped
# when a block is seen from under a ledge. Mapping is deterministic and
# texture_test.gd pins the corner values — do not "simplify" the rings.
const FACE_UV: Array = [
	[Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)],  # +X
	[Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)],  # -X
	[Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)],  # +Y top
	[Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)],  # -Y bottom (mirrored)
	[Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)],  # +Z
	[Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)],  # -Z
]

# Atlas constants inlined from TexturesAtlas for the hot loop (W=128, H=16
# for Blocks.COUNT=8); texture_test.gd asserts these match TexturesAtlas.uv_of
# exactly, so a drift between the two is caught headlessly.
const UV_TILE0 := 16.0  # tile pixel width (TexturesAtlas.TILE)
const UV_INSET := 0.5   # half-texel inset: NEAREST never bleeds across columns
const UV_STEP := 15.0   # corner span = TILE-1 texel centers

# Triangle emission order per quad. Godot's front face is CLOCKWISE
# (Vulkan convention); the CCW-looking [0,1,2,0,2,3] backface-culls every
# outward face — terrain renders as an inside-out shell, water/lake-floor
# planes vanish entirely. Empirically pinned 11-17 (cull-off renders them,
# cull-on does not). Reversed: (c0,c2,c1)+(c0,c3,c2).
const TRI_ORDER := [0, 2, 1, 0, 3, 2]

static var _opaque_mat: StandardMaterial3D
static var _water_mat: StandardMaterial3D
static var _plant_mat: StandardMaterial3D          # flat-mode fallback (surface default)
static var _plant_mats: Dictionary = {}            # id -> scissor cutout mat (M11b)


static func _materials() -> void:
	if _opaque_mat == null:
		_opaque_mat = StandardMaterial3D.new()
		_opaque_mat.vertex_color_use_as_albedo = true
		# M3a: palette x tint (COLOR channel) modulates the atlas tile.
		_opaque_mat.albedo_texture = TexturesAtlas.texture()
		_opaque_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	if _water_mat == null:
		_water_mat = StandardMaterial3D.new()
		_water_mat.vertex_color_use_as_albedo = true
		_water_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		# Alpha lives once, on the material; water vertex colors stay opaque.
		_water_mat.albedo_color = Color(1, 1, 1, Blocks.PALETTE[Blocks.Id.WATER].a)
		_water_mat.albedo_texture = TexturesAtlas.texture()
		_water_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	if _plant_mat == null:
		# M11 MEADOW: the X-plane surface. UNSHADED because the world's baked
		# sky-AO would leave ground-hugging decor a muddy 0.35-luma smear —
		# full-bright is the MC look AND the fix for the palette-tint mush
		# Mike flagged ("just colored blocks"). CULL_DISABLED gives the second
		# face of each quad for free (walk around a flower: no disappearing).
		# M11b (Mike 11-22 08:40, green-banner screenshot): art moved to the
		# TRANSPARENT cutout strip assets/plants/ + ALPHA_SCISSOR (MC-style
		# binary discard — no blend order, no depth-sort luck, deterministic).
		# This is the fallback/surface-default mat; per-id clones below carry
		# the same scissor law. world_root nulls the albedo when M6 flat mode
		# is OFF-textured => recognizable full-bright planes, as before.
		_plant_mat = StandardMaterial3D.new()
		_plant_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_plant_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_plant_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		_plant_mat.alpha_scissor_threshold = 0.5  # 4.7 API: bare float
		_plant_mat.albedo_texture = TexturesPlants.texture()
		_plant_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	# M11b: one material per plant id (surface-per-id; the whole plant world
	# shares at most 6). Cloned from the fallback law above, byte-for-byte.
	for _pid in Blocks.plant_ids():
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.5  # 4.7 API: bare float
		m.albedo_texture = TexturesPlants.texture()
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		_plant_mats[int(_pid)] = m


static func _plant_bucket(pb: Dictionary, id: int) -> Dictionary:
	if not pb.has(id):
		pb[id] = {"v": PackedVector3Array(), "n": PackedVector3Array(),
			"c": PackedColorArray(), "u": PackedVector2Array(),
			"i": PackedInt32Array()}
	return pb[id]


## Sample rd-local block with the mesher's outside convention (see header):
## returns Blocks.Id.AIR for open sky / foreign region, and -1 (opaque sentinel)
## below the bedrock floor. Hot path: raw PackedByteArray + shift indexing.
static func _at(blocks: PackedByteArray, x: int, y: int, z: int) -> int:
	if y < 0:
		return -1  # below floor -> solid, culls bottom faces
	if y >= 64:
		return Blocks.Id.AIR
	if x < 0 or x >= 256 or z < 0 or z >= 256:
		return Blocks.Id.AIR  # foreign region: draw boundary wall
	return blocks[y + (x << 6) + (z << 14)]


## M3b: flatten the {west,north,east,south} -> RegionData neighbor dict into a
## positional [W,N,E,S] array of blocks PackedByteArrays (empty = absent side,
## i.e. the legacy AIR-wall convention). Face probes only ever leave the region
## through ONE axis at a time (face normals are axis-aligned; tree blobs keep a
## 3-block margin), so no corner sampling is needed.
const NBR_KEYS := ["west", "north", "east", "south"]


static func _neigh_blocks(nbrs: Dictionary) -> Array:
	var out: Array = [PackedByteArray(), PackedByteArray(), PackedByteArray(), PackedByteArray()]
	for i in 4:
		var d: Dictionary = nbrs.get(NBR_KEYS[i], {})
		if not d.is_empty():
			out[i] = d["blocks"]
	return out


## Face-neighbor block sample, region-crossing aware (M3b seam fix). Inside
## this region behaves exactly like _at; outside, samples the loaded neighbor
## region's data so border faces are culled instead of doubled at the shared
## plane (no coincident quads / z-fighting at region borders).
static func _sample(blocks: PackedByteArray, nbars: Array, x: int, y: int, z: int) -> int:
	if y < 0:
		return -1
	if y >= 64:
		return Blocks.Id.AIR
	if x >= 0 and x < 256 and z >= 0 and z < 256:
		return blocks[y + (x << 6) + (z << 14)]
	var bs: PackedByteArray
	if x < 0:
		bs = nbars[0]
		if bs.is_empty():
			return Blocks.Id.AIR
		return bs[y + (255 << 6) + (z << 14)]  # west neighbor's x=255 column
	if x >= 256:
		bs = nbars[2]
		if bs.is_empty():
			return Blocks.Id.AIR
		return bs[y + ((x - 256) << 6) + (z << 14)]  # east neighbor's x=0.. column
	if z < 0:
		bs = nbars[1]
		if bs.is_empty():
			return Blocks.Id.AIR
		return bs[y + (x << 6) + (255 << 14)]  # north neighbor's z=255 row
	bs = nbars[3]
	if bs.is_empty():
		return Blocks.Id.AIR
	return bs[y + (x << 6) + ((z - 256) << 14)]  # south neighbor's z=0.. row


static func build_chunk_arrays(rd: Dictionary, cx: int, cy: int, cz: int,
		nbrs: Dictionary = {}) -> Array:
	# M5a: PURE data entry — returns [opaque_arrays, water_arrays] (an
	# _surface_arrays-shaped Array each, [] when that surface is empty).
	# No ArrayMesh / material / server touch, so WorkerThreadPool column tasks
	# can call it without RID-on-thread churn. build_chunk_mesh (legacy
	# signature, tests + serial path) is now a thin commit wrapper over this.

	assert(rd.has("blocks"), "RegionData missing 'blocks'")
	var blocks: PackedByteArray = rd["blocks"]
	# M3b: flat [west, north, east, south] neighbor block arrays (empty = that
	# side is foreign/absent -> legacy AIR-wall convention). Built once here,
	# consumed per-face below, so single-region callers pay nothing extra.
	var nbars := _neigh_blocks(nbrs)
	# Built by hand instead of via SurfaceTool: the voxel format is exactly
	# VERTEX/NORMAL/COLOR/TEX_UV/INDEX (slot 12 for INDEX, 4 for TEX_UV in
	# Godot 4!), and hand-building keeps zero surprise attributes (SurfaceTool
	# welds + auto-generates tangents we never use). 4 verts per face,
	# sequential index — dedup is a later bandwidth optimization, not a
	# correctness need.
	var ov := PackedVector3Array()   # opaque verts
	var on := PackedVector3Array()
	var oc := PackedColorArray()
	var ou := PackedVector2Array()
	var oi := PackedInt32Array()
	var wv := PackedVector3Array()   # water verts
	var wn := PackedVector3Array()
	var wc := PackedColorArray()
	var wu := PackedVector2Array()
	var wi := PackedInt32Array()
	# M11 MEADOW: third bucket for crossed-quad plants (tufts/flowers). Own
	# surface + own material (unshaded, cull_disabled, UNTINTED: art is the
	# color) — and deliberately OUT of the opaque bucket, which feeds the
	# collision shape builder: plants are walk-through, they must never
	# grow solid geometry (blocks.is_solid(false) is the law; this is the
	# belt to that suspenders).
	var pbs := {}  # M11b: per-plant-id buckets {id -> {v,n,c,u,i}}

	# M11: UV metrics hoisted to function scope (the plant branch below emits
	# quads BEFORE the cube face loop where these used to live; the face loop
	# now consumes these same values — byte-identical math, same expressions).
	var ustep := UV_STEP / float(TexturesAtlas.W)
	var vo := UV_INSET / float(TexturesAtlas.H)
	var vstep := UV_STEP / float(TexturesAtlas.H)
	# M11b: plant quads sample the 96x16 cutout strip (6 cols) — own U step.
	var pustep := UV_STEP / float(TexturesPlants.W)

	var ox := cx * CHUNK
	var oy := cy * CHUNK
	var oz := cz * CHUNK

	for lz in CHUNK:
		var z := oz + lz
		var col_z: int = z << 14
		for lx in CHUNK:
			var x := ox + lx
			var col: int = col_z + (x << 6)
			for ly in CHUNK:
				var y := oy + ly
				var p0 := Vector3(lx, ly, lz)  # chunk-local origin of this voxel
				var id: int = blocks[col + y]
				if id == Blocks.Id.AIR:
					continue
				# M11 MEADOW: plants render as TWO CROSSED QUADS (the MC
				# X-plane), never cubes. No neighbor culling (they're scenery;
				# hide nothing, need nothing). Vertex color = PALETTE entry,
				# same contract as the opaque bucket: texture ON multiplies
				# palette x art (palette is the bright tile family, so the
				# multiply stays honest), texture OFF (M6 flat mode) paints a
				# recognizable colored plane instead of a blank sheet.
				# Diagonals span x=z and x=-z through the cell center; verts
				# keep the full 1.0 footprint so the tile's bottom backdrop
				# row welds seamlessly onto the block below (seam-kill by
				# design, texture_test tile law keeps it opaque).
				if Blocks.is_plant(id):
					var pbkt: Dictionary = _plant_bucket(pbs, id)
					var pv: PackedVector3Array = pbkt["v"]
					var pn: PackedVector3Array = pbkt["n"]
					var pc: PackedColorArray = pbkt["c"]
					var pu: PackedVector2Array = pbkt["u"]
					var pi: PackedInt32Array = pbkt["i"]
					var pcol := Blocks.PALETTE[id]
					var puo := (float(TexturesPlants.col_of(id)) * UV_TILE0 + UV_INSET) / float(TexturesPlants.W)
					var pvb := pu.size()
					pv.resize(pvb + 8); pn.resize(pvb + 8); pc.resize(pvb + 8)
					pu.resize(pvb + 8); pi.resize(pi.size() + 12)
					for q in 2:
						var qa := Vector3(-0.5 if q == 0 else 0.5, 0.0, -0.5)
						var qb := Vector3(0.5 if q == 0 else -0.5, 0.0, 0.5)
						var nrm := Vector3(1.0, 0.0, 1.0).normalized() if q == 0 \
							else Vector3(1.0, 0.0, -1.0).normalized()
						pv[pvb + q * 4 + 0] = p0 + qa
						pv[pvb + q * 4 + 1] = p0 + qa + Vector3.UP
						pv[pvb + q * 4 + 2] = p0 + qb + Vector3.UP
						pv[pvb + q * 4 + 3] = p0 + qb
						for k in 4:
							pn[pvb + q * 4 + k] = nrm
							pc[pvb + q * 4 + k] = pcol
						pu[pvb + q * 4 + 0] = Vector2(puo, vo + vstep)          # bl
						pu[pvb + q * 4 + 1] = Vector2(puo, vo)                  # tl
						pu[pvb + q * 4 + 2] = Vector2(puo + pustep, vo)          # tr
						pu[pvb + q * 4 + 3] = Vector2(puo + pustep, vo + vstep)  # br
						var ib := pi.size() - 12 + q * 6
						pi[ib + 0] = pvb + q * 4 + 0
						pi[ib + 1] = pvb + q * 4 + 2
						pi[ib + 2] = pvb + q * 4 + 1
						pi[ib + 3] = pvb + q * 4 + 0
						pi[ib + 4] = pvb + q * 4 + 3
						pi[ib + 5] = pvb + q * 4 + 2
					continue
				var is_water := id == Blocks.Id.WATER
				var is_leaf := id == Blocks.Id.LEAF  # M11c (Mike 12:44: "just
				# the leaf blocks... so it looks like leaves") — face bytes STAY in
				# the opaque arrays (collision + sidecar hashes ride unchanged);
				# only the RENDER surface is split (scissor-cutout strip col 6).
				var base_color := Blocks.PALETTE[id]
				# Per-voxel atlas origin: tile column == block id (single source
				# of truth, see TexturesAtlas header). Inlined uv_of math.
				# M11c: leaves sample the cutout strip (TexturesPlants.col_of ->
				# 6; strip-space step, atlas-space ustep would misregister).
				var uo := (float(TexturesPlants.col_of(id)) * UV_TILE0 + UV_INSET) / float(TexturesPlants.W) if is_leaf \
					else (float(id) * UV_TILE0 + UV_INSET) / float(TexturesAtlas.W)
				for fi in FACES.size():
					var face: Array = FACES[fi]
					var n: Vector3 = face[0]
					var nb := _sample(blocks, nbars, x + int(n.x), y + int(n.y), z + int(n.z))
					if is_water:
						if nb != Blocks.Id.AIR:
							continue  # water↔water and water↔solid culled
					elif Blocks.is_opaque(nb):
						continue     # neighbor fully hides this face
					if is_water:
						wi.resize(wi.size() + 6)
					else:
						oi.resize(oi.size() + 6)
					# Color*Color isn't an operator in Godot 4: multiply channels.
					var tint_v: Color = face[1]
					var tint := Color(
						base_color.r * tint_v.r,
						base_color.g * tint_v.g,
						base_color.b * tint_v.b, 1.0)
					# 4 unique verts + (c0,c1,c2)+(c0,c2,c3) indices — dedup is
					# irrelevant to correctness; SurfaceTool's vertex welding is
					# what dragged in tangents in the first place.
					var b: int
					var vv: PackedVector3Array
					var nn: PackedVector3Array
					var cc: PackedColorArray
					var uu: PackedVector2Array
					var ii: PackedInt32Array
					var ring: Array = FACE_UV[fi]
					if is_water:
						b = wv.size()
						wv.resize(b + 4); wn.resize(b + 4); wc.resize(b + 4); wu.resize(b + 4)
						vv = wv; nn = wn; cc = wc; uu = wu; ii = wi
					else:
						b = ov.size()
						# M11c capture facts (probes 11-22 14:41-15:02):
						# merged streams are byte-perfect (sync walk:
						# 0 violations); leaf faces' 6 indices sit at
						# (ov-at-record)/1.5+4 quads, NOT at b — the
						# leaf branch grows oi once before reaching
						# this capture. Assembly derives the TRUE
						# vertex base as min(index sextet) — exact.
						var ib_e := oi.size() - 6
						ov.resize(b + 4); on.resize(b + 4); oc.resize(b + 4); ou.resize(b + 4)
						vv = ov; nn = on; cc = oc; uu = ou; ii = oi
						if is_leaf:
							# M11c RECORD (one per quad, 4 faces max per block): the
							# face bytes rode ov/oi above — collision + surface-0
							# sidecar stay byte-identical (golden pins law) — and
							# leaf faces INTERLEAVE with every other id (y-scan), so
							# each face carries its own span pair:
							#   v = this quad's vertex base in ov (b),
								#   i = this quad's index base = oi.size()-6
								# (the face's oi.resize(+6) ran before b was
								# read, so the 6 slots already END at size()).
							var lbkt: Dictionary = _plant_bucket(pbs, Blocks.Id.LEAF)
							if not lbkt.has("s"):
								lbkt["s"] = []
							lbkt["s"].append({"v": b, "i": ib_e})
					for k in 4:
						vv[b + k] = face[2 + k] + p0
						nn[b + k] = n
						cc[b + k] = tint
						var r2: Vector2 = ring[k]
						uu[b + k] = Vector2(uo + r2.x * ustep, vo + r2.y * vstep)
					var t := 0
					for e in TRI_ORDER:
						ii[ii.size() - 6 + t] = b + e
						t += 1

	var pdct := {}
	var lruns := []  # M11c pa[3]: per-leaf-face {v, i, nv, ni}, chunk order
	for _pid in pbs:
		var bk: Dictionary = pbs[_pid]
		if int(_pid) == Blocks.Id.LEAF:
			# M11c leaf record: empty arrays = "this chunk has leaves"
			# (keys stay int-only, pids.sort() law); pa[3] carries the exact
			# per-face (vertex, index) spans in CHUNK-LOCAL numbering.
			for _r in bk["s"]:
				lruns.append({"v": int(_r["v"]), "i": int(_r["i"]),
					"nv": 4, "ni": 6})
			pdct[Blocks.Id.LEAF] = _surface_arrays(
				PackedVector3Array(), PackedVector3Array(), PackedColorArray(),
				PackedVector2Array(), PackedInt32Array())
			continue
		if bk["v"].size() > 0:
			pdct[int(_pid)] = _surface_arrays(bk["v"], bk["n"], bk["c"], bk["u"], bk["i"])
	return [_surface_arrays(ov, on, oc, ou, oi) if ov.size() > 0 else [],
		_surface_arrays(wv, wn, wc, wu, wi) if wv.size() > 0 else [],
		pdct, lruns]


static func build_chunk_mesh(rd: Dictionary, cx: int, cy: int, cz: int,
		nbrs: Dictionary = {}) -> ArrayMesh:
	# Legacy entry kept byte-identical: same commit order, same materials —
	# mesher_test / texture_test / mesher_render pins ride through unchanged.
	var pa: Array = build_chunk_arrays(rd, cx, cy, cz, nbrs)
	var mesh := ArrayMesh.new()
	_materials()
	if pa[0].size() > 0:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, pa[0])
		mesh.surface_set_material(mesh.get_surface_count() - 1, _opaque_mat)
	if pa[1].size() > 0:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, pa[1])
		mesh.surface_set_material(mesh.get_surface_count() - 1, _water_mat)
	# M11: plant surfaces appear ONLY when the chunk holds plants; plant-free
	# chunks stay byte-for-byte the legacy two-surface mesh (all legacy pins).
	# M11b: one surface PER PLANT ID (cutout-strip material per id; sorted id
	# order keeps the surface list deterministic across runs and threads).
	if pa.size() > 2 and pa[2].size() > 0:
		var pids: Array = pa[2].keys()
		pids.sort()
		for pid in pids:
			if int(pid) == Blocks.Id.LEAF:
				continue  # M11c record: leaf faces live on surface 0 in legacy
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, pa[2][int(pid)])
			mesh.surface_set_material(mesh.get_surface_count() - 1,
				_plant_mats[int(pid)] if _plant_mats.has(int(pid)) else _plant_mat)
	return mesh


## Assemble the Array slot array (Godot 4 layout: ARRAY_INDEX is slot 12, not 6!)
## with exactly VERTEX/NORMAL/COLOR/TEX_UV/INDEX — anything else is auto-junk
## we don't want. M3a added TEX_UV; the four legacy channels keep byte-identical
## values so every pre-texture hash (persist master 6936b538…) stays valid.
static func _surface_arrays(v: PackedVector3Array, n: PackedVector3Array,
		c: PackedColorArray, u: PackedVector2Array, i: PackedInt32Array) -> Array:
	var a: Array = []
	a.resize(ArrayMesh.ARRAY_MAX)
	a[ArrayMesh.ARRAY_VERTEX] = v
	a[ArrayMesh.ARRAY_NORMAL] = n
	a[ArrayMesh.ARRAY_COLOR] = c
	a[ArrayMesh.ARRAY_TEX_UV] = u
	a[ArrayMesh.ARRAY_INDEX] = i
	return a

