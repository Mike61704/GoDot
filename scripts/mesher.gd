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
	_opaque_mat = WorldRoot._mat_opaque()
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


## M13: skylight of the cell a face points INTO (that air cell's light is what
## the viewer sees illuminating the face). On-the-fly column model from the OWN
## region's heightmap, with x/z clamped to the region. Deliberately neighbour-
## INDEPENDENT: a regen (neighbours loaded) and a lone load (no neighbours) must
## produce byte-identical border-face colors, or the ghost/stream reload gates
## fail. Clamping to the own border column is exact for interior faces and off
## by <1 block of depth at the edge (adjacent columns share seamless global
## noise), which is invisible and keeps regen==loaded unconditional.
static func _sample_light(hm: PackedByteArray, x: int, y: int, z: int) -> int:
	if y >= 64:
		return 15
	if y < 0:
		return 0
	return Lighting.column_light(hm, clampi(x, 0, 255), y, clampi(z, 0, 255))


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
	# M13: skylight modulates each face's vertex color by the light of the air
	# cell it points into (dark caves/underground), computed on-the-fly from the
	# heightmap. A 16-entry curve LUT avoids a per-face call. Absent heightmap
	# (legacy/test callers) => every face samples 15 => factor 1.0 => byte-
	# identical to pre-M13.
	var hm: PackedByteArray = rd.get("heightmap", PackedByteArray())
	var lcurve := PackedFloat32Array()
	lcurve.resize(16)
	for _lv in 16:
		lcurve[_lv] = Lighting.light_curve(_lv)
	# 12-18: textures ON => vertex COLOR is pure skylight gray (see face-loop
	# branch); textures OFF => legacy palette x face-tint x light bytes. Read
	# once per build so every face in a region agrees; static + thread-safe.
	var gray_col: bool = WorldRoot._gfx_textures_on()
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
	# M11f/g LEAF CUTOUT (Mike 11-23 08:19 perf + 09:02 see-through rules):
	# LEAF cube faces ride a FOURTH bucket instead of the opaque one. Cull rule
	# is Blocks.is_opaque(neighbor), and as of M11g LEAF is itself NON-OPAQUE,
	# so a leaf face emits against air OR another leaf (canopy fills with leaves,
	# no see-through-to-sky) and only a truly-solid neighbour (rock/dirt) culls
	# it. Equally, rock/grass faces bordering a leaf now emit (the fix for "see
	# through the hill into buried rock"). Kept as their OWN array so world_root
	# renders them on a dedicated scissored surface while surface 0 stays pure-
	# opaque and keeps its depth prepass. Collision + solid-ness are preserved
	# DOWNSTREAM: world_root unions these faces back into the trimesh. This is
	# NOT the M11d mistake (leaf faces went to the walk-through PLANT bucket and
	# were dropped from collision) — leaves stay solid here.
	var lv := PackedVector3Array()
	var ln := PackedVector3Array()
	var lc := PackedColorArray()
	var lu := PackedVector2Array()
	var li := PackedInt32Array()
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
	var pustep := (TexturesPlants.TILE-1.0) / TexturesPlants.W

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
				# Offset and rotate each pair of intersecting planes within its cell.
				if Blocks.is_plant(id):
					var pbkt: Dictionary = _plant_bucket(pbs, id)
					var pv: PackedVector3Array = pbkt["v"]
					var pn: PackedVector3Array = pbkt["n"]
					var pc: PackedColorArray = pbkt["c"]
					var pu: PackedVector2Array = pbkt["u"]
					var pi: PackedInt32Array = pbkt["i"]
					if id == Blocks.Id.SAPLING:
						append_sapling(p0+Vector3(.5,0,.5),pv,pn,pc,pu,pi)
						continue
					var pcol := Blocks.PALETTE[id]
					var puo := (float(TexturesPlants.col_of(id)) * TexturesPlants.TILE + .5) / float(TexturesPlants.W)
					var pvb := pu.size()
					pv.resize(pvb + 8); pn.resize(pvb + 8); pc.resize(pvb + 8)
					pu.resize(pvb + 8); pi.resize(pi.size() + 12)
					var roll := WorldGen._hash2(y,x,z)
					var scale_y := .47 + float(roll%50)*.01
					var width := .36 + float((roll>>8)%18)*.01
					var angle := float((roll>>16)%157)*.01
					p0 += Vector3(.5+float((roll>>24)%25-12)*.01,0,.5+float((roll>>32)%25-12)*.01)
					if gray_col:
						pcol = Color.WHITE.darkened(float((roll>>40)%21)*.01)
					for q in 2:
						var qa := Vector3.RIGHT.rotated(Vector3.UP,angle+q*PI*.5)*width
						var qb := -qa
						var nrm := qa.cross(Vector3.UP).normalized()
						pv[pvb + q * 4 + 0] = p0 + qa
						pv[pvb + q * 4 + 1] = p0 + qa + Vector3.UP*scale_y
						pv[pvb + q * 4 + 2] = p0 + qb + Vector3.UP*scale_y
						pv[pvb + q * 4 + 3] = p0 + qb
						for k in 4:
							pn[pvb + q * 4 + k] = nrm
							pc[pvb + q * 4 + k] = pcol
						pu[pvb + q * 4 + 0] = Vector2(puo, 1.0-.5/TexturesPlants.TILE)          # bl
						pu[pvb + q * 4 + 1] = Vector2(puo, .5/TexturesPlants.TILE)                  # tl
						pu[pvb + q * 4 + 2] = Vector2(puo + pustep, .5/TexturesPlants.TILE)          # tr
						pu[pvb + q * 4 + 3] = Vector2(puo + pustep, 1.0-.5/TexturesPlants.TILE)  # br
						var ib := pi.size() - 12 + q * 6
						pi[ib + 0] = pvb + q * 4 + 0
						pi[ib + 1] = pvb + q * 4 + 2
						pi[ib + 2] = pvb + q * 4 + 1
						pi[ib + 3] = pvb + q * 4 + 0
						pi[ib + 4] = pvb + q * 4 + 3
						pi[ib + 5] = pvb + q * 4 + 2
					continue
				var is_water := id == Blocks.Id.WATER
				var is_leaf := id == Blocks.Id.LEAF  # M11f: routed to its own bucket
				# W0-PLUMB: opaque bucket samples the 256px PBR atlas; its tile
				# depends on FACE (grass top/side/bottom differ), so unlike the
				# legacy uo below it must be resolved per face. water/leaf/plants
				# stay on the 16px atlas untouched. UV VALUES change only —
				# v/n/c/i arrays are byte-identical, so region bytes and the
				# persist/stream masters never move (M11 render-only law).
				var pbr := not (is_water or is_leaf)
				var base_color := Blocks.PALETTE[id]
				# Per-voxel atlas origin: tile column == block id (single source
				# of truth, see TexturesAtlas header). Inlined uv_of math.
				var uo := (float(id) * UV_TILE0 + UV_INSET) / float(TexturesAtlas.W)
				for fi in FACES.size():
					var face: Array = FACES[fi]
					var n: Vector3 = face[0]
					var nb := _sample(blocks, nbars, x + int(n.x), y + int(n.y), z + int(n.z))
					if is_water:
						if nb != Blocks.Id.AIR:
							continue  # water↔water and water↔solid culled
					elif is_leaf and nb == Blocks.Id.LEAF:
						# M11g-PERF single-wall law: a leaf↔leaf shared wall is
						# emitted by exactly ONE cell, the one on the negative
						# side (its +axis face owns the plane); the neighbour's
						# -axis twin is skipped. Two adjacent leaves both emitting
						# here made ~half the leaf geometry coincident duplicates
						# (leaf was ~31% of world tris) — doubling the collision
						# trimesh bake per tree column AND double-drawing every
						# canopy pixel with no early-Z ("lags even more when I walk
						# past trees", Mike 11-23 09:2x). Ties on DIRECTION not a
						# cell index, so it's region-border-safe (local numbering
						# differs across regions; the axis does not). Leaf→air /
						# →solid / →water / →plant faces are untouched (all still
						# emitted), so the see-through LOOK stays: one leaf-textured
						# wall still fills any interior gap, never sky.
						if n.x < 0.0 or n.y < 0.0 or n.z < 0.0:
							continue
					elif Blocks.is_opaque(nb):
						continue     # neighbor fully hides this face
					if is_water:
						wi.resize(wi.size() + 6)
					elif is_leaf:
						li.resize(li.size() + 6)
					else:
						oi.resize(oi.size() + 6)
					# Color*Color isn't an operator in Godot 4: multiply channels.
					# M13: also multiply by the skylight of the air cell this face
					# points into (dark caves/underground); level 15 => 1.0 => the
					# vast majority of sky-exposed surface faces stay byte-identical.
					var fl := 15
					if not hm.is_empty():
						fl = _sample_light(hm, x + int(n.x), y + int(n.y), z + int(n.z))
					var lf: float = lcurve[fl]
					var tint_v: Color = face[1]
					# 12-18 (Mike: "mining was as bright as above ground"): the
					# PBR verdict (v13-v15) killed vertex-color-as-albedo to
					# stop PALETTE hues muddying the woven atlas, and the
					# M13 skylight rode out with it — caves baked dark but
					# the renderer ignored it (only leaf/water surfaces still
					# honored vertex color, so darkness flickered in at trees).
					# Fix: with textures ON, COLOR carries PURE LIGHT gray —
					# the atlas paints the color, the M12 sun paints face
					# direction, and the face tints (TINT_*) are dropped too
					# (they double-shade under a real sun: the "blocky frame"
					# c0ff7cb named). Textures OFF keeps the exact legacy
					# palette x tint x light bytes (M6 flat look untouched).
					# Caveat: graphics/textures is a start-up setting; an
					# in-process toggle could pair stale-color meshes with
					# swapped materials until the world rebuilds.
					var tint: Color
					if gray_col:
						tint = Color(lf, lf, lf, 1.0)
					else:
						tint = Color(
							base_color.r * tint_v.r * lf,
							base_color.g * tint_v.g * lf,
							base_color.b * tint_v.b * lf, 1.0)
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
					# W0-PLUMB: opaque faces sample the PBR atlas with the
					# SAME ring semantics as the legacy math below (the 12-18
					# orient_probe adjudicated both candidate PBR mappings
					# render identically; ring kept = texture_test's
					# orientation pins stay valid).
					var pr: Rect2
					if pbr:
						pr = TexturesPBR.uv_rect(TexturesPBR.tile_for(id, fi))
					if is_water:
						b = wv.size()
						wv.resize(b + 4); wn.resize(b + 4); wc.resize(b + 4); wu.resize(b + 4)
						vv = wv; nn = wn; cc = wc; uu = wu; ii = wi
					elif is_leaf:
						b = lv.size()
						lv.resize(b + 4); ln.resize(b + 4); lc.resize(b + 4); lu.resize(b + 4)
						vv = lv; nn = ln; cc = lc; uu = lu; ii = li
					else:
						b = ov.size()
						ov.resize(b + 4); on.resize(b + 4); oc.resize(b + 4); ou.resize(b + 4)
						vv = ov; nn = on; cc = oc; uu = ou; ii = oi
					for k in 4:
						vv[b + k] = face[2 + k] + p0
						nn[b + k] = n
						cc[b + k] = tint
						var r2: Vector2 = ring[k]
						if is_leaf:
							uu[b + k] = Vector2(1.0-r2.x,r2.y) if (x+y+z)%2 else r2
						elif pbr:
							uu[b + k] = Vector2(
								pr.position.x + r2.x * pr.size.x,
								pr.position.y + r2.y * pr.size.y)
						else:
							uu[b + k] = Vector2(uo + r2.x * ustep, vo + r2.y * vstep)
					var t := 0
					for e in TRI_ORDER:
						ii[ii.size() - 6 + t] = b + e
						t += 1

	var pdct := {}
	for _pid in pbs:
		var bk: Dictionary = pbs[_pid]
		if bk["v"].size() > 0:
			pdct[int(_pid)] = _surface_arrays(bk["v"], bk["n"], bk["c"], bk["u"], bk["i"])
	return [_surface_arrays(ov, on, oc, ou, oi) if ov.size() > 0 else [],
		_surface_arrays(wv, wn, wc, wu, wi) if wv.size() > 0 else [],
		pdct,
		_surface_arrays(lv, ln, lc, lu, li) if lv.size() > 0 else []]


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
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, pa[2][int(pid)])
			mesh.surface_set_material(mesh.get_surface_count() - 1,
				_plant_mats[int(pid)] if _plant_mats.has(int(pid)) else _plant_mat)
	if pa.size() > 3 and pa[3].size() > 0:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, pa[3])
		mesh.surface_set_material(mesh.get_surface_count() - 1, WorldRoot._mat_leaf())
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


# The same geometry is used in the streamed plant surface, hand and pickup.
# Each pair of leaves spirals around the stem as it climbs.
static func append_sapling(origin: Vector3, v: PackedVector3Array, n: PackedVector3Array,
		c: PackedColorArray, u: PackedVector2Array, indices: PackedInt32Array) -> void:
	var parts := [[Vector3(0,.32,0),Vector3(.065,.64,.065),Basis.IDENTITY,Color("995732")]]
	for i in 7:
		var yaw := i * 2.4
		var axis := Vector3.RIGHT.rotated(Vector3.UP,yaw)
		var base := Vector3.UP*(.19+.072*i)
		var length := .33-i*.022
		var tilt := Basis(Vector3.UP,yaw)*Basis(Vector3.BACK,.46)
		parts.append([base+axis*length*.4+Vector3.UP*.05,Vector3(length*.83,.03,.03),tilt,Color("756731")])
		var center := base+axis*length*.73+Vector3.UP*.115
		var green := Color("408734").lerp(Color("b6da50"),i*.115)
		parts.append([center,Vector3(length,.055,length*.60),tilt,green])
		parts.append([center+tilt.x*length*.48,Vector3(length*.4,.046,length*.31),tilt,green.lightened(.09)])
	parts.append([Vector3(0,.766,0),Vector3(.105,.23,.1),Basis(Vector3.BACK,.18),Color("97c943")])
	for part in parts:
		var basis: Basis = part[2]
		for f in FACES:
			var start := v.size()
			for k in 4:
				v.append(origin+part[0]+basis*((f[2+k]-Vector3.ONE*.5)*part[1]))
				n.append(basis*f[0])
				c.append(part[3]*f[1])
				u.append(Vector2(3.0/TexturesPlants.W,3.0/TexturesPlants.H))
			for k in TRI_ORDER: indices.append(start+k)
