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
##   x/z outside this region  -> treated as AIR (boundary walls drawn; when W5
##                 streaming loads the neighbor region it must rebuild border
##                 chunks with neighbor samples, see worldgen.gd contract note).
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


static func _materials() -> void:
	if _opaque_mat == null:
		_opaque_mat = StandardMaterial3D.new()
		_opaque_mat.vertex_color_use_as_albedo = true
		# M3a: palette x tint (COLOR channel) modulates the atlas tile.
		_opaque_mat.albedo_texture = TexturesAtlas.texture()
		_opaque_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if _water_mat == null:
		_water_mat = StandardMaterial3D.new()
		_water_mat.vertex_color_use_as_albedo = true
		_water_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		# Alpha lives once, on the material; water vertex colors stay opaque.
		_water_mat.albedo_color = Color(1, 1, 1, Blocks.PALETTE[Blocks.Id.WATER].a)
		_water_mat.albedo_texture = TexturesAtlas.texture()
		_water_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST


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


static func build_chunk_mesh(rd: Dictionary, cx: int, cy: int, cz: int) -> ArrayMesh:
	assert(rd.has("blocks"), "RegionData missing 'blocks'")
	var blocks: PackedByteArray = rd["blocks"]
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
				var is_water := id == Blocks.Id.WATER
				var base_color := Blocks.PALETTE[id]
				# Per-voxel atlas origin: tile column == block id (single source
				# of truth, see TexturesAtlas header). Inlined uv_of math.
				var uo := (float(id) * UV_TILE0 + UV_INSET) / float(TexturesAtlas.W)
				var ustep := UV_STEP / float(TexturesAtlas.W)
				var vo := UV_INSET / float(TexturesAtlas.H)
				var vstep := UV_STEP / float(TexturesAtlas.H)
				for fi in FACES.size():
					var face: Array = FACES[fi]
					var n: Vector3 = face[0]
					var nb := _at(blocks, x + int(n.x), y + int(n.y), z + int(n.z))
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
						ov.resize(b + 4); on.resize(b + 4); oc.resize(b + 4); ou.resize(b + 4)
						vv = ov; nn = on; cc = oc; uu = ou; ii = oi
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

	var mesh := ArrayMesh.new()
	_materials()
	if ov.size() > 0:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _surface_arrays(ov, on, oc, ou, oi))
		mesh.surface_set_material(mesh.get_surface_count() - 1, _opaque_mat)
	if wv.size() > 0:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _surface_arrays(wv, wn, wc, wu, wi))
		mesh.surface_set_material(mesh.get_surface_count() - 1, _water_mat)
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
