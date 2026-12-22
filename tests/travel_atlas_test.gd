extends SceneTree

const Atlas = preload("res://scripts/travel_atlas.gd")
const B = Blocks.Id
var world := WorldRoot.new()
var failed := false

func check(ok: bool, why: String) -> void:
	if not ok:
		failed = true
		push_error(why)

func _initialize() -> void:
	world._save_base = "user://travel_atlas_test_%d" % Time.get_ticks_usec()
	world._cfg_seed = 1337
	visit_and_reload()
	roads_and_bridges()
	world.free()
	if not failed: print("TRAVEL_ATLAS_OK")
	quit(1 if failed else 0)

func visit_and_reload() -> void:
	var book = Atlas.new()
	var live := {"world":world}
	var cell := Vector2i(-1,-2)
	var p := Vector3(-.125,100,-256.125)
	var rd := WorldGen.generate_region(1337,cell.x,cell.y)
	world.regions[Vector2i.ZERO] = rd
	for pending in [null, true, {}, {"blocks":PackedByteArray(), "heightmap":PackedByteArray()}]:
		world.regions[cell] = pending
		book.tick(live,p)
		check(book.atlas(live).is_empty(), "Placeholder or unvisited terrain leaked into the atlas")
	world.regions[cell] = rd
	book.tick(live,p)
	var pages: Dictionary = book.atlas(live)
	check(pages.keys() == [cell], "Visit must floor both axes, ignoring prefetched neighbors")
	if not pages.has(cell): return
	var tile: Image = pages[cell]
	check(tile.get_size() == Vector2i(64,64), "Wrong scale")
	# A truncated page must not poison another valid discovery.
	var dir := world._seed_save_dir().path_join("travel_atlas_v1")
	var broken := FileAccess.open(dir.path_join("2_4.rgb"),FileAccess.WRITE)
	broken.store_8(0)
	broken.close()
	world.regions.clear()
	book = Atlas.new()
	var saved: Dictionary = book.atlas(live)
	check(saved.keys() == [cell] and saved[cell].get_data() == tile.get_data(), "Eviction or reload lost terrain")
	check(world.regions.is_empty(), "Opening the atlas streamed new regions")
	world._cfg_seed += 1
	check(book.atlas(live).is_empty(), "Cross-world discovery leak")

func roads_and_bridges() -> void:
	var live := {"world":world}
	var book := Atlas.new()
	var cell := Vector2i(-8,11)
	var origin := Vector3(cell.x*256,0,cell.y*256)
	var rd := WorldGen.generate_region(world._cfg_seed,cell.x,cell.y)
	var route := PackedVector3Array()
	# A one-block lane at z=37 misses the usual 4x4 centre sample. Its
	# middle spans a river. A legacy gravel track below has no route record.
	for x in 256:
		var crossing := x >= 104 and x < 136
		for z in range(20,76):
			var id := B.WATER if crossing else B.GRASS
			if z == 37 and crossing: id = B.PLANKS
			if z == 67: id = B.PLANKS if crossing else B.GRAVEL
			var col := x + z*256
			rd.heightmap[col] = 91
			rd.blocks[(col<<8)+91] = id
		if x % 3 == 0: route.append(origin + Vector3(x+.5,92,37.5))
	rd.king_roads = [route, PackedVector3Array([origin + Vector3(-1,92,41)])]
	world.regions[cell] = rd
	book.tick(live,origin + Vector3(128,92,128))
	var tile: Image = book.atlas(live)[cell]
	if OS.has_environment("ATLAS_VIEW"):
		var preview := tile.duplicate() as Image
		preview.resize(384,384,Image.INTERPOLATE_NEAREST)
		check(preview.save_png(OS.get_environment("ATLAS_VIEW").path_join("routes.png")) == OK, "Preview failed")
	check(tile.get_pixel(30,7).b > tile.get_pixel(30,7).r, "Water must stay blue")
	check(tile.get_pixel(63,10).g > tile.get_pixel(63,10).r, "Off-region route wrapped around")
	for x in 64:
		var road := tile.get_pixel(x,9)
		var lane := tile.get_pixel(x,16)
		if road.r < road.g or lane.r < lane.g:
			check(false, "Lost road or legacy lane at %d" % x)
			break
	var deck := tile.get_pixel(30,9).get_luminance()
	check(deck > tile.get_pixel(30,7).get_luminance() + .15, "Bridge fades into the water")
	check(deck < tile.get_pixel(14,9).get_luminance() - .12, "Road obscured a bridge")
	# On disk, older .gdr files lack king_roads. Crossing back should not
	# erase a previously traced route or re-survey the region every tick.
	rd.erase("king_roads")
	book = Atlas.new()
	book.tick(live,origin + Vector3(1,92,1))
	var reloaded: Image = book.atlas(live)[cell]
	check(reloaded.get_data() == tile.get_data(), "Return visit erased the recorded route")
	# Simulate unavailable storage without modifying permissions or personal saves.
	world._cfg_seed += 1
	var dir := world._seed_save_dir()
	DirAccess.make_dir_recursive_absolute(dir)
	var blocked := FileAccess.open(dir.path_join("travel_atlas_v1"),FileAccess.WRITE)
	blocked.close()
	book.tick(live,origin + Vector3(1,92,1))
	check(book.atlas(live).has(cell), "No current page with storage unavailable")
	world.regions.clear()