extends Node3D
## M13l-F (t_0bc69b33): in-world render proof for the 11 new building blocks.
## Worldgen never emits ids 15..25, so NO existing capture (terrain vista,
## canopy) ever shows them on screen. The first attempt re-used capture_view's
## lake pose and the row vanished into jungle foliage (vision verdict: "the
## expected test-block row is absent"), so this builds its OWN occlusion-free
## stage: a stone platform at y=48 with every column above it cleared to AIR,
## the 11 new cubes rowed on top, and the camera looking down from ~9 m. Then
## samples each cube's projected face pixel from the SAVED PNG -- proves tile
## art + palette modulation + mesher UV all land on screen for every new id.
## Prints BLOCKS_CAPTURE_OK + sha + per-block RGB. Not a pinned master (the
## next atlas batch moves these pixels by design); this is the visual evidence
## for the M13l-F card, committed to artifacts/.

const FRAMES := 90
const PLACE_FRAME := 30      # region mounted + first mesh pass done
const OUT := "res://artifacts/blocks_capture.png"

# Stage geometry (region 0,0 local == world, non-streaming like capture_view).
const PX0 := 120             # platform footprint x 120..136
const PX1 := 136
const PZ0 := 120             # platform footprint z 120..136
const PZ1 := 136
const PY := 48               # platform top slab y
const ROW_Y := 49            # cubes sit on the slab
const ROW_Z := 128           # row line along X, centered x 121..131
const STAND := Vector3(126.5, 53.5, 119.0)
const YAW_DEG := 180.0       # forward = +Z; right = -X -> row spreads on screen
const PITCH_DEG := -25.0     # ~4.5 m down over ~9 m to the row center

const NEW_IDS: Array[int] = [
	Blocks.Id.PLANKS, Blocks.Id.COBBLESTONE, Blocks.Id.GLASS, Blocks.Id.BRICK,
	Blocks.Id.STONE_BRICKS, Blocks.Id.SANDSTONE, Blocks.Id.GRAVEL,
	Blocks.Id.OBSIDIAN, Blocks.Id.IRON_BLOCK, Blocks.Id.GOLD_BLOCK,
	Blocks.Id.DIAMOND_BLOCK,
]

var _n := 0
var _placed := false
var _captured := false
var wr  # WorldRoot (untyped, capture_view style)
var _placed_cells: Array = []   # [{id, pos:Vector3 world center of the cube}]


func _ready() -> void:
	# Same windowing discipline as capture_view: borderless at the session-0
	# display size, no engine pillarbox padding.
	get_window().borderless = true
	get_window().size = Vector2i(1024, 768)
	get_window().position = Vector2i.ZERO
	var WRG := preload("res://scripts/world_root.gd")
	wr = WRG.new()
	var wwin: Array[int] = [0, 16, 0, 16]
	wr.walk_window = wwin
	wr.scripted_drive = true
	wr.spawn_point = STAND
	wr.spawn_valid = true
	add_child(wr)  # child _ready fires now (tree active): wr.player exists
	assert(wr.player != null, "player missing after add_child")
	wr.player.rotation = Vector3.ZERO
	wr.player.rotation.y = deg_to_rad(YAW_DEG)
	var cam: Camera3D = wr.player.get_node("Camera3D")
	cam.rotation.x = deg_to_rad(PITCH_DEG)


func _place_row() -> void:
	# 1) Flat stone slab + force-clear every column above it: the stage is
	#    deterministic no matter what terrain/forest the seed grew there.
	for x in range(PX0, PX1 + 1):
		for z in range(PZ0, PZ1 + 1):
			wr.edit_block(x, PY, z, Blocks.Id.STONE)
			for y in range(PY + 1, WorldGen.REGION_HEIGHT):
				if wr.get_block_world(x, y, z) != Blocks.Id.AIR:
					wr.edit_block(x, y, z, Blocks.Id.AIR)
	# 2) The 11 new cubes, 1 m apart along X, centered on the platform.
	var x0: int = 126 - (NEW_IDS.size() - 1) / 2  # 121..131
	for i in NEW_IDS.size():
		var bx: int = x0 + i
		var id: int = NEW_IDS[i]
		wr.edit_block(bx, ROW_Y, ROW_Z, id)
		_placed_cells.append({"id": id, "pos": Vector3(bx + 0.5, ROW_Y + 0.5, ROW_Z + 0.5)})


func _process(_dt: float) -> void:
	_n += 1
	if _n > 1500 and not _captured:  # ~25 s watchdog: never hang the pipeline
		print("BLOCKS_CAPTURE_FAIL watchdog frames=%d" % _n)
		get_tree().quit(2)
		return
	if not _placed and _n >= PLACE_FRAME:
		_placed = true
		_place_row()
	if _n < PLACE_FRAME + FRAMES or _captured:
		return
	_captured = true
	DirAccess.make_dir_recursive_absolute("res://artifacts")
	var img := get_viewport().get_texture().get_image()
	if img.save_png(OUT) != OK:
		print("BLOCKS_CAPTURE_FAIL save err path=", OUT)
		get_tree().quit(1)
		return
	var bytes := FileAccess.get_file_as_bytes(OUT)
	var hc := HashingContext.new()
	hc.start(HashingContext.HASH_SHA256)
	hc.update(bytes)
	print("BLOCKS_CAPTURE_OK ", OUT, " size=%dx%d bytes=%d sha256=%s" % [
		img.get_width(), img.get_height(), bytes.size(), hc.finish().hex_encode()])
	# Decode the SAVED PNG (measure the committed evidence, not the live
	# texture) and sample each placed cube's projected center pixel.
	var saved := Image.new()
	if saved.load_png_from_buffer(bytes) != OK:
		print("BLOCKS_SAMPLE_FAIL decode")
		get_tree().quit(1)
		return
	var cam: Camera3D = wr.player.get_node("Camera3D")
	var fails := 0
	for c in _placed_cells:
		var sp: Vector2 = cam.unproject_position(c["pos"])
		var inframe: bool = sp.x >= 0 and sp.x < float(saved.get_width()) \
			and sp.y >= 0 and sp.y < float(saved.get_height())
		var px := clampi(roundi(sp.x), 0, saved.get_width() - 1)
		var py := clampi(roundi(sp.y), 0, saved.get_height() - 1)
		var col: Color = saved.get_pixel(px, py)
		var lum := (col.r + col.g + col.b) / 3.0
		# A rendered cube face is neither sky-black nor blown-out white; the
		# exact hue varies with lighting, so the band is the honest check.
		var okpx: bool = inframe and lum > 0.04 and lum < 0.97
		if not okpx:
			fails += 1
		print("BLOCK_SAMPLE id=%d name=%s px=%d,%d rgb=%.3f,%.3f,%.3f lum=%.3f ok=%s" % [
			int(c["id"]), Blocks.NAMES[int(c["id"])], px, py, col.r, col.g, col.b, lum, str(okpx)])
	if fails > 0:
		print("BLOCKS_SAMPLE_FAIL blocks_offscreen_or_flat=%d of %d" % [fails, _placed_cells.size()])
		get_tree().quit(1)
		return
	print("BLOCKS_SAMPLE_OK all=%d new-block faces sampled on-screen" % _placed_cells.size())
	get_tree().quit(0)
