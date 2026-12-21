class_name TexturesAtlas
extends RefCounted
## CC0 source tiles; provenance and project derivatives: assets/textures/LICENSES.md.
## Public API and one-row, block-id-indexed UV layout remain unchanged.
const TILE := 16
const W := Blocks.COUNT * TILE
const H := TILE
const SOURCES := {
	Blocks.Id.GRASS: "res://assets/textures/raw16/grass_top.png",
	Blocks.Id.DIRT: "res://assets/textures/raw16/dirt.png",
	Blocks.Id.STONE: "res://assets/textures/raw16/stone.png",
	Blocks.Id.SAND: "res://assets/textures/raw16/sand.png",
	Blocks.Id.WATER: "res://assets/textures/raw16/water_derived.png",
	Blocks.Id.LOG: "res://assets/textures/raw16/log.png",
	Blocks.Id.LEAF: "res://assets/textures/raw16/leaves.png",
	Blocks.Id.SAPLING: "res://assets/textures/raw16/sapling.png",
	Blocks.Id.GRASS_TUFT: "res://assets/textures/raw16/grass_tuft.png",
	Blocks.Id.FLOWER_RED: "res://assets/textures/raw16/flower_red.png",
	Blocks.Id.FLOWER_BLUE: "res://assets/textures/raw16/flower_blue.png",
	Blocks.Id.FLOWER_YELLOW: "res://assets/textures/raw16/flower_yellow.png",
	Blocks.Id.FLOWER_PINK: "res://assets/textures/raw16/flower_pink.png",
	Blocks.Id.FLOWER_ORANGE: "res://assets/textures/raw16/flower_orange.png",
	# M13l-G: TORCH removed from the atlas (it is item 116 now, icon lives in
	# assets/icons/ OUTSIDE the atlas). W returns to 240 => the capture_canopy
	# pixels return to the pre-M13l blessed master (pin 364a38b4).
	# M13l-F (t_0bc69b33): 11 building-block tiles, ids 15..25. All FULLY
	# OPAQUE (leaf_probe alpha law: only the LEAF column may carry alpha —
	# glass is a pale translucent-LOOKING but opaque pane). W grows 240 -> 416,
	# which re-shifts every tile's normalized U => capture_canopy re-blessed ONCE.
	Blocks.Id.PLANKS: "res://assets/textures/raw16/planks.png",
	Blocks.Id.COBBLESTONE: "res://assets/textures/raw16/cobblestone.png",
	Blocks.Id.GLASS: "res://assets/textures/raw16/glass.png",
	Blocks.Id.BRICK: "res://assets/textures/raw16/brick.png",
	Blocks.Id.STONE_BRICKS: "res://assets/textures/raw16/stone_bricks.png",
	Blocks.Id.SANDSTONE: "res://assets/textures/raw16/sandstone.png",
	Blocks.Id.GRAVEL: "res://assets/textures/raw16/gravel.png",
	Blocks.Id.OBSIDIAN: "res://assets/textures/raw16/obsidian.png",
	Blocks.Id.IRON_BLOCK: "res://assets/textures/raw16/iron_block.png",
	Blocks.Id.GOLD_BLOCK: "res://assets/textures/raw16/gold_block.png",
	Blocks.Id.COAL_ORE: "res://assets/textures/raw16/coal_ore.png",
	Blocks.Id.IRON_ORE: "res://assets/textures/raw16/iron_ore.png",
	Blocks.Id.GOLD_ORE: "res://assets/textures/raw16/gold_ore.png",
	Blocks.Id.DIAMOND_ORE: "res://assets/textures/raw16/diamond_ore.png",
	Blocks.Id.DIAMOND_BLOCK: "res://assets/textures/raw16/diamond_block.png",
	Blocks.Id.LOG_WALL: "res://assets/textures/raw16/log_wall.png",
	Blocks.Id.HEWN_OAK: "res://assets/textures/raw16/hewn_oak.png",
	Blocks.Id.TIMBER_FRAME: "res://assets/textures/raw16/timber_frame.png",
	Blocks.Id.LIMEWASH: "res://assets/textures/raw16/limewash.png",
	Blocks.Id.THATCH: "res://assets/textures/raw16/thatch.png",
	Blocks.Id.OAK_SHINGLES: "res://assets/textures/raw16/oak_shingles.png",
	Blocks.Id.SMOOTH_STONE: "res://assets/textures/raw16/smooth_stone.png",
	Blocks.Id.ASHLAR: "res://assets/textures/raw16/ashlar.png",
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
		# Exports remap PNGs to imported textures; source runs can decode the original.
		var tile := Image.new()
		if FileAccess.file_exists(SOURCES[id]):
			var err := tile.load_png_from_buffer(FileAccess.get_file_as_bytes(SOURCES[id]))
			assert(err == OK, "Cannot decode atlas source: %s" % SOURCES[id])
		else:
			var texture := load(SOURCES[id]) as Texture2D
			tile = texture.get_image()
			if tile.is_compressed():
				tile.decompress()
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