extends SceneTree
## M6c asset baker (t_0949d991): assets/block_icon.png from the procedural
## atlas. The TextureRect has no mesh COLOR channel to modulate with, so the
## block's palette hue is BAKED in here: grass-tile luma x Blocks.PALETTE
## (the exact multiply the mesher's material does), then NEAREST-upscale
## 16->128. Determinism: the atlas image is a pure function of
## (tile,tx,ty)+ATLAS_SEED (M3a contract), so this icon's sha is stable
## across processes and worktrees — texture_test keeps the atlas pinned.
##
##   <editor> --headless --path . --script res://tests/gen_menu_assets.gd
##
## Prints GEN_ASSETS_OK <path> bytes=.. sha256=.. (exit 0) or
## GEN_ASSETS_FAIL (exit 1). Idempotent overwrite by design.

const OUT := "res://assets/block_icon.png"
const SCALE := 8


func _initialize() -> void:
	var atlas := TexturesAtlas.build_image()
	var t := TexturesAtlas.TILE
	var tile := atlas.get_region(Rect2i(int(Blocks.Id.GRASS) * t, 0, t, t))
	var pal: Color = Blocks.PALETTE[Blocks.Id.GRASS]
	for y in t:
		for x in t:
			var c := tile.get_pixel(x, y)
			tile.set_pixel(x, y, Color(c.r * pal.r, c.g * pal.g, c.b * pal.b, 1.0))
	# 4.7 truth: Image.resize() mutates IN-PLACE and returns void (the
	# 4.0-4.3 "returns a new Image" training-data habit parse-errors:
	# "cannot infer the type ... because the value is null").
	tile.resize(t * SCALE, t * SCALE, Image.INTERPOLATE_NEAREST)
	DirAccess.make_dir_recursive_absolute("res://assets")
	if tile.save_png(OUT) != OK:
		print("GEN_ASSETS_FAIL save ", OUT)
		quit(1)
		return
	var bytes := FileAccess.get_file_as_bytes(OUT)
	var hc := HashingContext.new()
	hc.start(HashingContext.HASH_SHA256)
	hc.update(bytes)
	print("GEN_ASSETS_OK ", OUT, " bytes=", bytes.size(), " sha256=", hc.finish().hex_encode())
	quit(0)
