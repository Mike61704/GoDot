extends RefCounted
## A page is a snapshot of a visited region, not a second copy of RegionData.
## Keep it separate from living.json and from the streamer's editable .gdr files.

const SIDE := 64
const BYTES := SIDE*SIDE*3
const DIAGONAL := [-2*257,-257,257] # offsets from (2,2) within a 4x4 square
const B = Blocks.Id
# Match the chart without importing the UI. Lighter oak separates
# one-pixel bridge decks from blue water at the smallest scale.
const INKS := {
	B.GRASS: Color("799655"), B.DIRT: Color("936743"), B.WATER: Color("397ea9"),
	B.LOG: Color("304f39"), B.LEAF: Color("335c3d"), B.SAND: Color("debb76"),
	B.GRAVEL: Color("ffe2a1"), B.COBBLESTONE: Color("c7bba4"), B.PLANKS: Color("eba353"),
	B.OAK_SHINGLES: Color("913e2e"), B.THATCH: Color("da8436"), B.BRICK: Color("cb5842"),
	B.ASHLAR: Color("dfddcc"), B.STONE_BRICKS: Color("74748b"), B.AIR: Color("171720")
}

var _dir := ""
var _last: Variant
var _pending: Image
var _retry_at := 0

func _bind(live) -> void:
	var path: String = live.world._seed_save_dir().path_join("travel_atlas_v1")
	if _dir != path:
		_dir = path
		_last = null
		_pending = null

func tick(live, p: Vector3) -> void:
	_bind(live)
	var cell := Vector2i(floori(p.x) >> 8, floori(p.z) >> 8)
	if cell == _last:
		if _pending and Time.get_ticks_msec() >= _retry_at: _store()
		return
	var rd: Variant = live.world.regions.get(cell)
	if not rd is Dictionary: return
	var heights: Variant = rd.get("heightmap")
	var blocks: Variant = rd.get("blocks")
	if not heights is PackedByteArray or heights.size() != 256*256: return
	if not blocks is PackedByteArray or blocks.size() != 256*256*WorldGen.REGION_HEIGHT: return
	_last = cell
	_pending = null
	# First visit wins. Streamed .gdr files need not contain route metadata.
	if _read(_path(cell)): return
	_pending = _draw_page(heights,blocks)
	_roads(_pending,cell,rd.get("king_roads",[]),blocks)
	_store()

func _path(cell: Vector2i) -> String:
	return _dir.path_join("%d_%d.rgb" % [cell.x, cell.y])

# On unavailable storage retain only the current page. Never redraw or
# hammer a failed save path at physics frequency.
func _store() -> void:
	_retry_at = Time.get_ticks_msec() + 5000
	if DirAccess.make_dir_recursive_absolute(_dir) != OK: return
	var file := FileAccess.open(_path(_last), FileAccess.WRITE)
	if file and file.store_buffer(_pending.get_data()): _pending = null

# Fixed-size raw RGB pages avoid parsing untrusted image dimensions.
func _read(path: String) -> Image:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() != BYTES: return null
	var data := file.get_buffer(BYTES)
	if data.size() != BYTES: return null
	return Image.create_from_data(SIDE,SIDE,false,Image.FORMAT_RGB8,data)

# Only the open chart owns the returned images. No resident world-sized cache.
func atlas(live) -> Dictionary:
	_bind(live)
	var pages := {}
	if _pending: pages[_last] = _pending
	var folder := DirAccess.open(_dir)
	if not folder: return pages
	for name in folder.get_files():
		if name.get_extension() != "rgb": continue
		var xy := name.get_basename().split("_")
		if xy.size() != 2 or not xy[0].is_valid_int() or not xy[1].is_valid_int(): continue
		var image := _read(_dir.path_join(name))
		if image: pages[Vector2i(int(xy[0]),int(xy[1]))] = image
	return pages

func _draw_page(heights: PackedByteArray, blocks: PackedByteArray) -> Image:
	var image := Image.create(SIDE,SIDE,false,Image.FORMAT_RGB8)
	for v in SIDE:
		var last := -1
		for u in SIDE:
			var col := (v*4 + 2)*256 + u*4 + 2
			var y := heights[col]
			var id := blocks[(col << 8) + y]
			if Blocks.is_plant(id) and y > 0:
				y -= 1
				id = blocks[(col << 8) + y]
			# Probe each row and column once to retain narrow legacy roads
			# and wooden crossings that lack route metadata.
			if id != B.GRAVEL and id != B.PLANKS:
				for delta in DIAGONAL:
					var side: int = col + delta
					var surface := blocks[(side << 8) + heights[side]]
					if surface == B.GRAVEL or surface == B.PLANKS:
						id = surface
						break
			var ink: Color = INKS.get(id,Color("94928b"))
			if last >= 0 and y != last:
				ink = ink.lightened(.17) if y > last else ink.darkened(.25)
			image.set_pixel(u,v,ink)
			last = y
	return image

# Consecutive feet centres are closer than a pixel (four blocks). Clip
# rather than wrap samples at seams. Keep the deck distinct from gravel.
func _roads(image: Image, cell: Vector2i, roads: Array, blocks: PackedByteArray) -> void:
	for road in roads:
		if not road is PackedVector3Array: continue
		for point: Vector3 in road:
			var x := floori(point.x) - cell.x*256
			var z := floori(point.z) - cell.y*256
			if x < 0 or x >= 256 or z < 0 or z >= 256: continue
			var y := floori(point.y) - 1
			if y < 0 or y >= WorldGen.REGION_HEIGHT: continue
			var deck := blocks[WorldGen._idx(x,y,z)] == B.PLANKS
			image.set_pixel(x >> 2,z >> 2,INKS[B.PLANKS] if deck else INKS[B.GRAVEL])