class_name TexturesPBR
extends RefCounted
## W0-PLUMB (plan docs/TEXTURES_PLAN.md §2.2): PBR atlas access for the opaque
## block bucket. Companion to the legacy 16px TexturesAtlas, which stays alive
## for water shimmer, leaf cutout, plants and the flat-palette fallback.
##
## The atlas PNGs are BAKED offline by tools/bake_atlas.py from 1K PBR source
## sets in assets/textures/pbr/ (woven seamless by tools/seam_weave.py;
## provenance in assets/textures/LICENSES.md + docs/TEXTURES_PLAN.md). TILES
## order below MUST match bake_atlas.py TILES exactly or every tile shifts.
##
## Geometry contract: this changes UV VALUES ONLY. Vertex/normal/color/index
## arrays are untouched, so region bytes + persist/stream masters stay
## byte-identical by construction (M11 render-only law). ARRAY_TANGENT is not
## emitted — Godot auto-generates it at surface upload (playtest proved the
## normal maps read correctly without an explicit tangent array).

const TILE := 256          # tile interior px (bake_atlas.TILE)
const GUT := 8             # replicated gutter px PER SIDE (bake_atlas.GUT)
const PITCH := TILE + 2 * GUT  # cell pitch 272 (bake_atlas.PITCH)
const COUNT := 30          # tiles in the row (bake_atlas.TILES.size())

const ALBEDO_PATH := "res://assets/textures/atlas_pbr/atlas_albedo.png"
const NORMAL_PATH := "res://assets/textures/atlas_pbr/atlas_normal.png"
const ORM_PATH := "res://assets/textures/atlas_pbr/atlas_orm.png"
# ORM packing law (bake_atlas.py): R = AO (255, unused), G = roughness, B = metal

# Index matches tools/bake_atlas.py. Leaf cutouts are baked separately from the same foliage art.
const TILES := ["stone", "dirt", "grass", "grass_side", "sand", "sandstone",
	"gravel", "cobblestone", "stone_bricks", "brick", "obsidian", "log",
	"log_top", "leaf", "planks", "iron_block", "gold_block", "diamond_block",
	"ore_coal", "ore_iron", "ore_gold", "ore_diamond", "glass",
	"log_wall", "hewn_oak", "timber_frame", "limewash", "thatch", "oak_shingles", "ashlar"]

# face tile by MAIN block id (Blocks.Id), keyed [px, nx, py, ny, pz, nz] —
# same fi order as Mesher.FACES. Only ids that can reach the OPAQUE bucket are
# listed; water/leaf ride the legacy atlas on their own buckets, plants use
# TexturesPlants, so 5, 7, 8..14 never query this table.
const FACES_PBR := {
	Blocks.Id.GRASS:         [3, 3, 2, 1, 3, 3],   # top=grass sides=grass_side bottom=dirt
	Blocks.Id.DIRT:          [1, 1, 1, 1, 1, 1],
	Blocks.Id.STONE:         [0, 0, 0, 0, 0, 0],
	Blocks.Id.SAND:          [4, 4, 4, 4, 4, 4],
	Blocks.Id.LOG:           [11, 11, 12, 12, 11, 11],  # rings on top/bottom
	Blocks.Id.PLANKS:        [14, 14, 14, 14, 14, 14],
	Blocks.Id.COBBLESTONE:   [7, 7, 7, 7, 7, 7],
	Blocks.Id.BRICK:         [9, 9, 9, 9, 9, 9],
	Blocks.Id.STONE_BRICKS:  [8, 8, 8, 8, 8, 8],
	Blocks.Id.SANDSTONE:     [5, 5, 5, 5, 5, 5],
	Blocks.Id.GRAVEL:        [6, 6, 6, 6, 6, 6],
	Blocks.Id.OBSIDIAN:      [10, 10, 10, 10, 10, 10],
	Blocks.Id.IRON_BLOCK:    [15, 15, 15, 15, 15, 15],
	Blocks.Id.GOLD_BLOCK:    [16, 16, 16, 16, 16, 16],
	Blocks.Id.COAL_ORE:      [18, 18, 18, 18, 18, 18],
	Blocks.Id.IRON_ORE:      [19, 19, 19, 19, 19, 19],
	Blocks.Id.GOLD_ORE:      [20, 20, 20, 20, 20, 20],
	Blocks.Id.DIAMOND_ORE:   [21, 21, 21, 21, 21, 21],
	Blocks.Id.DIAMOND_BLOCK: [17, 17, 17, 17, 17, 17],
	Blocks.Id.LOG_WALL: [23, 23, 23, 23, 23, 23],
	Blocks.Id.HEWN_OAK: [24, 24, 12, 12, 24, 24],
	Blocks.Id.TIMBER_FRAME: [25, 25, 25, 25, 25, 25],
	Blocks.Id.LIMEWASH: [26, 26, 26, 26, 26, 26],
	Blocks.Id.THATCH: [27, 27, 27, 27, 27, 27],
	Blocks.Id.OAK_SHINGLES: [28, 28, 28, 28, 28, 28],
	Blocks.Id.SMOOTH_STONE: [29, 29, 29, 29, 29, 29],
	Blocks.Id.ASHLAR: [29, 29, 29, 29, 29, 29],
}

static var _panes: Texture2D
static var _cutouts: Texture2D

static func glass_tex() -> Texture2D:
	if not _panes:
		var pane := Image.create(128,128,false,Image.FORMAT_RGBA8)
		for y in 128:
			for x in 128:
				var rim := mini(mini(x,127-x),mini(y,127-y))
				if rim<3: pane.set_pixel(x,y,Color("678592") if rim==0 else Color("c0e4e5"))
				elif (x+y in [45,46,54,205,206] and x>12 and x<116 and y>12 and y<116):
					pane.set_pixel(x,y,Color("d9f4f7"))
		_panes = ImageTexture.create_from_image(pane)
	return _panes

static func cutout_tex() -> Texture2D:
	if not _cutouts:
		var image := Image.create(256,128,false,Image.FORMAT_RGBA8)
		var rect := Rect2i(0,0,128,128)
		image.blit_rect(foliage_tex().get_image(),rect,Vector2i.ZERO)
		image.blit_rect(glass_tex().get_image(),rect,Vector2i(128,0))
		image.generate_mipmaps()
		_cutouts = ImageTexture.create_from_image(image)
	return _cutouts

static var _foliage: Texture2D

static func foliage_tex() -> Texture2D:
	if not _foliage:
		_foliage = TexturesPlants.crown()
	return _foliage

static var _albedo: Texture2D = null
static var _normal: Texture2D = null
static var _orm: Texture2D = null

static func albedo_tex() -> Texture2D:
	if _albedo == null:
		_albedo = _load(ALBEDO_PATH)
	return _albedo

# Keep the original opaque/depth pass intact. A shared, depth-tested mineral
# response for point lights only; the vertex stage rejects non-ore tiles.
static var _source: StandardMaterial3D
static var _ore_surface: StandardMaterial3D

static func terrain_material(base: StandardMaterial3D) -> StandardMaterial3D:
	if base != _source:
		_source = base
		_ore_surface = base.duplicate() as StandardMaterial3D
		var mineral := ShaderMaterial.new()
		mineral.shader = preload("res://scripts/ore_light.gdshader")
		mineral.set_shader_parameter("atlas", albedo_tex())
		mineral.set_shader_parameter("columns", float(COUNT))
		mineral.set_shader_parameter("first_ore", float(tile_for(Blocks.Id.COAL_ORE, 0)))
		_ore_surface.next_pass = mineral
	return _ore_surface

static func normal_tex() -> Texture2D:
	if _normal == null:
		_normal = _load(NORMAL_PATH)
	return _normal

static func orm_tex() -> Texture2D:
	if _orm == null:
		_orm = _load(ORM_PATH)
	return _orm

static func _load(p: String) -> Texture2D:
	# load() = imported CompressedTexture2D. NEVER read raw PNG bytes via
	# FileAccess here: exported packs strip source files (Android sparse-pck
	# returned empty bytes -> white atlas on the phone, 12-18 lesson).
	var t: Texture2D = load(p)
	assert(t != null, "PBR atlas missing (run bake_atlas.py?): " + p)
	return t

static func tile_for(id: int, fi: int) -> int:
	# Godot 4: a typed `Array` var can NOT hold null — the old
	# `FACES_PBR.get(id, null)` assignment itself errored before the
	# fallback ran, silently killing mesher tile lookups for any id
	# missing a PBR row (12-18 dev-log SCRIPT ERROR). has() first.
	if not FACES_PBR.has(id):
		# opaque id without a PBR row = wiring bug; stone is the loudest
		# possible fallback color, assert keeps headless gates honest.
		push_warning("PBR no face map for block id %d" % id)
		assert(false, "no PBR face map for block id %d" % id)
		return 0
	var row: Array = FACES_PBR[id]
	return int(row[fi])

static func face_rect(id: int, face: int, pixels := false) -> Rect2:
	var tile := tile_for(id, face)
	var rect := Rect2(tile * PITCH + GUT, GUT, TILE, TILE) if pixels else uv_rect(tile)
	if id == Blocks.Id.SMOOTH_STONE:
		# Single dressed block from the ashlar course, including its bevel.
		return Rect2(rect.position + rect.size * Vector2(.25,.125), rect.size * Vector2(.5,.25))
	return rect

static func uv_rect(t: int) -> Rect2:
	# tile INTERIOR in normalized atlas coords, inset half a texel inside the
	# gutter — exact math proven by tests/playtest.gd _uv_for_tile (v13/v15).
	# The gutter holds replicated border pixels; sampling it (the old bug)
	# smeared a baked black/edge frame across every face.
	var aw := float(albedo_tex().get_width())
	var ah := float(albedo_tex().get_height())
	var pad := float(GUT) + 0.5
	var x0 := float(t * PITCH + pad) / aw
	var x1 := float(t * PITCH + pad + TILE - 1.0) / aw
	var y0 := pad / ah
	var ry := float(TILE - 1.0) / ah
	return Rect2(x0, y0, x1 - x0, ry)

static func atlas_size() -> Vector2i:
	return Vector2i(albedo_tex().get_width(), albedo_tex().get_height())