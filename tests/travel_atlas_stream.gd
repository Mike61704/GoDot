extends SceneTree
## Real WorldRoot streaming, including negative coordinates and disjoint visits.
## ATLAS_VIEW=<disposable output directory> with a renderer captures the result.
const Atlas = preload("res://scripts/travel_atlas.gd")
const VISITS := [Vector2i.ZERO,Vector2i.LEFT,Vector2i(-1,-1),Vector2i(0,-1),Vector2i(17,-19)]
var world := WorldRoot.new()

func _initialize() -> void:
	run.call_deferred()

func fail(message: String) -> void:
	push_error(message)
	world.free()
	quit(1)

func run() -> void:
	world.streaming = true
	world.threaded_streaming = false
	world.make_player = false
	world.scripted_drive = true
	world.load_radius = 0
	world.unload_margin = 0
	world.mesh_radius_blocks = 38
	world.world_seed = 1337
	world.save_root = "user://atlas_stream_%d" % Time.get_ticks_usec()
	root.add_child(world)
	var live := {"world":world}
	var book := Atlas.new()
	var worst := 0
	for cell: Vector2i in VISITS:
		world.position = Vector3(cell.x*256+128,120,cell.y*256+128)
		for frame in 80:
			await physics_frame
			if world._cols.has(cell*16+Vector2i(8,8)): break
		if world.regions.keys() != [cell]:
			fail("Stream did not evict the preceding region at " + str(cell))
			return
		var start := Time.get_ticks_usec()
		book.tick(live,world.position)
		worst = maxi(worst,Time.get_ticks_usec()-start)
	var t := Time.get_ticks_usec()
	for i in 10000: book.tick(live,world.position)
	var repeated := Time.get_ticks_usec()-t
	var regions := world.regions.keys()
	var generated := world._gen_n
	t = Time.get_ticks_usec()
	var pages := Atlas.new().atlas(live)
	var opened := Time.get_ticks_usec()-t
	print("TRAVEL_ATLAS_TIMING_US max_visit=%d repeated_10k=%d open=%d" % [worst,repeated,opened])
	if repeated > 500000 or pages.size() != VISITS.size() or not pages.has_all(VISITS):
		fail("Repeated tick too costly or reload lost a visit: " + str(pages.keys()))
		return
	if world.regions.keys() != regions or generated != world._gen_n:
		fail("Reading the atlas generated more terrain")
		return
	if OS.has_environment("ATLAS_VIEW") and DisplayServer.get_name() != "headless":
		await capture(pages)
	world.free()
	print("TRAVEL_ATLAS_STREAM_OK")
	quit()

func capture(pages: Dictionary) -> void:
	root.size = Vector2i(640,480)
	var backdrop := ColorRect.new()
	backdrop.size = root.size
	backdrop.color = Color("132831")
	root.add_child(backdrop)
	for key: Vector2i in pages:
		if key.x > 0: continue
		var texture := ImageTexture.create_from_image(pages[key])
		for side in [64,224]:
			var card := TextureRect.new()
			card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			card.texture = texture
			card.position = Vector2(24,176) if side == 64 else Vector2(176,16)
			card.position += Vector2(key+Vector2i.ONE)*side
			card.size = Vector2.ONE*side
			backdrop.add_child(card)
	for frame in 4: await RenderingServer.frame_post_draw
	var path := OS.get_environment("ATLAS_VIEW").path_join("streamed.png")
	assert(root.get_texture().get_image().save_png(path) == OK)
	print("TRAVEL_ATLAS_VIEW ",path)
