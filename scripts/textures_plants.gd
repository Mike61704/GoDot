class_name TexturesPlants
extends RefCounted
## M11b (Mike 11-22 08:40): TRANSPARENT cutout strip of the six meadow plant
## tiles — res://assets/plants/ PNGs (NOT the atlas: atlas law demands 100%
## opaque columns and texture_test enforces that on the atlas only). The
## X-plane plant quads sample this strip with the SAME column-UV math as the
## atlas (column = id - GRASS_TUFT), alpha-0 backdrop pixels vanish under the
## scissor material => no more green banners behind tufts/flowers.
## Provenance: same CC0 generator run as the atlas tiles —
## artifacts/make_plant_tiles.py transparent_bg pass; shas in LICENSES.md.
const TILE := 16
const W := 7 * TILE          # 112 x 16: 6 plant ids + M11c LEAF cutout col 6
const H := TILE
const SOURCES := {
	Blocks.Id.LEAF: "res://assets/plants/leaves.png",  # M11c canopy cutout
	Blocks.Id.GRASS_TUFT: "res://assets/plants/grass_tuft.png",
	Blocks.Id.FLOWER_RED: "res://assets/plants/flower_red.png",
	Blocks.Id.FLOWER_BLUE: "res://assets/plants/flower_blue.png",
	Blocks.Id.FLOWER_YELLOW: "res://assets/plants/flower_yellow.png",
	Blocks.Id.FLOWER_PINK: "res://assets/plants/flower_pink.png",
	Blocks.Id.FLOWER_ORANGE: "res://assets/plants/flower_orange.png",
}
static var _tex: ImageTexture = null

static func texture() -> ImageTexture:
	if _tex == null:
		var img := build_image()
		img.generate_mipmaps()
		_tex = ImageTexture.create_from_image(img)
	return _tex

static func build_image() -> Image:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for id in SOURCES:
		var tile := Image.new()
		var err: int = tile.load_png_from_buffer(FileAccess.get_file_as_bytes(SOURCES[id]))
		assert(err == OK, "Cannot decode plant cutout: %s" % SOURCES[id])
		assert(tile.get_size() == Vector2i(TILE, TILE), "plant cutout must be 16x16")
		tile.convert(Image.FORMAT_RGBA8)
		img.blit_rect(tile, Rect2i(0, 0, TILE, TILE),
			Vector2i(TILE * 6 if int(id) == Blocks.Id.LEAF
				else (int(id) - Blocks.Id.GRASS_TUFT) * TILE, 0))
	return img

## Column index in the strip (mesher plant branch: uo = (rel*TILE+INSET)/W
## with the hoisted ustep/vstep against TexturesPlants.W — plant bytes are
## M11-only, surface 2+, never in the surface-0 sidecar masters).
static func col_of(id: int) -> int:
	if id == Blocks.Id.LEAF:
		return 6  # M11c: canopy cutout rides the strip's 7th column
	return id - Blocks.Id.GRASS_TUFT
