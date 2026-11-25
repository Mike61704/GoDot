class_name TexturesAtlas
extends RefCounted
## CC0 source tiles; provenance and project derivatives: assets/textures/LICENSES.md.
## Public API and one-row, block-id-indexed UV layout remain unchanged.
const TILE := 16
const W := Blocks.COUNT * TILE
const H := TILE
const SOURCES := {
	Blocks.Id.GRASS: "res://assets/textures/grass_top.png",
	Blocks.Id.DIRT: "res://assets/textures/dirt.png",
	Blocks.Id.STONE: "res://assets/textures/stone.png",
	Blocks.Id.SAND: "res://assets/textures/sand.png",
	Blocks.Id.WATER: "res://assets/textures/water_derived.png",
	Blocks.Id.LOG: "res://assets/textures/log.png",
	Blocks.Id.LEAF: "res://assets/textures/leaves.png",
	Blocks.Id.SAPLING: "res://assets/textures/sapling.png",
	Blocks.Id.GRASS_TUFT: "res://assets/textures/grass_tuft.png",
	Blocks.Id.FLOWER_RED: "res://assets/textures/flower_red.png",
	Blocks.Id.FLOWER_BLUE: "res://assets/textures/flower_blue.png",
	Blocks.Id.FLOWER_YELLOW: "res://assets/textures/flower_yellow.png",
	Blocks.Id.FLOWER_PINK: "res://assets/textures/flower_pink.png",
	Blocks.Id.FLOWER_ORANGE: "res://assets/textures/flower_orange.png",
	# M13l-G: TORCH removed from the atlas (it is item 116 now, icon lives in
	# assets/icons/ OUTSIDE the atlas). W returns to 240 => the capture_canopy
	# pixels return to the pre-M13l blessed master (pin 364a38b4).
	# M13l-F (t_0bc69b33): 11 building-block tiles, ids 15..25. All FULLY
	# OPAQUE (leaf_probe alpha law: only the LEAF column may carry alpha —
	# glass is a pale translucent-LOOKING but opaque pane). W grows 240 -> 416,
	# which re-shifts every tile's normalized U => capture_canopy re-blessed ONCE.
	Blocks.Id.PLANKS: "res://assets/textures/planks.png",
	Blocks.Id.COBBLESTONE: "res://assets/textures/cobblestone.png",
	Blocks.Id.GLASS: "res://assets/textures/glass.png",
	Blocks.Id.BRICK: "res://assets/textures/brick.png",
	Blocks.Id.STONE_BRICKS: "res://assets/textures/stone_bricks.png",
	Blocks.Id.SANDSTONE: "res://assets/textures/sandstone.png",
	Blocks.Id.GRAVEL: "res://assets/textures/gravel.png",
	Blocks.Id.OBSIDIAN: "res://assets/textures/obsidian.png",
	Blocks.Id.IRON_BLOCK: "res://assets/textures/iron_block.png",
	Blocks.Id.GOLD_BLOCK: "res://assets/textures/gold_block.png",
	Blocks.Id.DIAMOND_BLOCK: "res://assets/textures/diamond_block.png",
}
static var _tex: ImageTexture = null

static func texture() -> ImageTexture:
	if _tex == null:
		var img := build_image()
		img.generate_mipmaps()
		_tex = ImageTexture.create_from_image(img)
	return _tex

static func uv_of(tile: int, ul: float, vl: float) -> Vector2:
	return Vector2((float(tile * TILE) + 0.5 + ul * float(TILE - 1)) / float(W),
		(0.5 + vl * float(TILE - 1)) / float(H))

static func build_image() -> Image:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for id in range(1, Blocks.COUNT):
		# Decode source PNG directly: independent of importer compression/filters.
		var tile := Image.new()
		var err := tile.load_png_from_buffer(FileAccess.get_file_as_bytes(SOURCES[id]))
		assert(err == OK, "Cannot decode atlas source: %s" % SOURCES[id])
		assert(tile.get_size() == Vector2i(TILE, TILE), "Atlas source must be 16x16")
		tile.convert(Image.FORMAT_RGBA8)
		img.blit_rect(tile, Rect2i(0, 0, TILE, TILE), Vector2i(id * TILE, 0))
	return img

static func png_sha() -> String:
	return _sha(build_image().save_png_to_buffer())

static func raw_sha() -> String:
	return _sha(build_image().get_data())

static func _sha(b: PackedByteArray) -> String:
	var hc := HashingContext.new()
	hc.start(HashingContext.HASH_SHA256)
	hc.update(b)
	return hc.finish().hex_encode()
