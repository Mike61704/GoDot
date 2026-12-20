extends SceneTree
## No world boot or disk saves: start with only drops from wilderness logs.
var failures := 0
var recipes := {}


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		print("SHELTER_FAIL ", message)


func make(inv: PlayerInventory, key: String) -> bool:
	var ok := recipes.has(key) and Crafting.craft(inv, recipes[key]) == "CRAFTED"
	check(ok, "cannot hand craft " + key)
	return ok


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	for recipe in Recipes.hand_recipes():
		recipes[recipe.recipe] = recipe
	var inv := PlayerInventory.new()
	inv.ensure_ready()
	inv.set_creative(false)
	var log_drop := PlayerInventory.resolve_drop(Blocks.Id.LOG, Vector3i(8, 4, 8))
	inv.add(log_drop[0], log_drop[1])
	make(inv, "planks")
	make(inv, "stick")
	var before := inv.snapshot_slots()
	check(Crafting.craft(inv, recipes.torch) == "REFUSED_INPUT" and inv.snapshot_slots() == before,
		"torch without fuel consumed ingredients")
	inv.add(log_drop[0], log_drop[1])
	check(not recipes.has('charcoal'), 'hand charcoal bypass')
	inv.add(Blocks.Id.STONE,8)
	if not make(inv,'charcoal_furnace'):
		inv.free()
		quit(1)
		return
	check(inv.has(505) and not inv.has(Blocks.Id.STONE),'stone cost')
	var farm=preload('res://tests/homestead_test.gd').Farm.new()
	farm.world._inventory.free()
	farm.world._inventory=inv
	farm.decor.records.a[0]=505
	inv.remove(505)
	var home=preload('res://scripts/homestead.gd')
	inv.select_item(Blocks.Id.LOG)
	check('Charcoal' in home.hint(farm,'a',false) and farm.saves==0,'preview charcoal')
	var kiln=preload('res://scripts/kiln.gd')
	home.hint(farm,'a',true)
	check(farm.world.hud.furnace_key=='a' and kiln.start(farm,'a',6,15)=='','start charcoal')
	kiln.tick(farm,12)
	check(kiln.claim(farm,'a')=='','collect charcoal')
	check(not inv.has(Blocks.Id.LOG) and inv.count_of(301)==1 and inv.count_of(15)==1,'log plus plank')
	make(inv,'torch')
	check(not inv.has(301) and inv.count_of(100)==3 and inv.count_of(116)==4,'torch yield')
	inv.add(352)
	inv.select_item(352)
	check(kiln.start(farm,'a',352,15)=='','start beef')
	kiln.tick(farm,8)
	check(kiln.claim(farm,'a')=='','collect beef')
	check(inv.has(353) and not inv.has(15),'cook beef with plank')
	inv.add(6)
	inv.select_item(6)
	before=inv.snapshot_slots()
	check(kiln.start(farm,'a',6,6)!='','reject lone log')
	check(inv.snapshot_slots()==before,'one log cannot also be fuel')
	inv.add(6)
	check(kiln.start(farm,'a',6,6)=='','start with two logs')
	kiln.tick(farm,12)
	check(kiln.claim(farm,'a')=='','claim second charcoal')
	check(inv.has(301) and not inv.has(6),'second log as fuel')
	inv.add(15)
	check_build(inv, Blocks.Id.PLANKS)
	for id in [Blocks.Id.LOG_WALL, Blocks.Id.HEWN_OAK, Blocks.Id.TIMBER_FRAME, Blocks.Id.OAK_SHINGLES]:
		inv.add(log_drop[0], log_drop[1])
		make(inv, "planks")
		if make(inv, Blocks.NAMES[id]):
			check_build(inv, id)
	inv.free()
	if failures == 0:
		print("SHELTER_OK")
	quit(1 if failures else 0)


func check_build(inv: PlayerInventory, id: int) -> void:
	var world := WorldRoot.new()
	world.rd = preload("res://tests/mesher_test.gd")._blank_rd()
	world._inventory = inv
	# Mirror the live world’s raycast registration without starting the save manager.
	WorldRoot.torch_cells_ref = world._torch_cells
	WorldGen.set_block(world.rd, 8, 4, 6, Blocks.Id.STONE)
	world.player = CharacterBody3D.new()
	root.add_child(world.player)
	world.player.position = Vector3(8.5, 4.5, 10.5)
	var camera := Camera3D.new()
	camera.name = "Camera3D"
	world.player.add_child(camera)
	var total := inv.count_of(id)
	check(inv.select_item(id), "select block")
	world._apply_ray_edit(inv.selected_id())
	check(world.get_block_world(8, 4, 7) == id and Blocks.is_solid(id)
		and inv.count_of(id) == total - 1, "place " + Blocks.NAMES[id])
	check(inv.select_item(116), "select torch")
	world._apply_ray_edit(inv.selected_id())
	var pos := Vector3i(8, 4, 8)
	var torch = world._torch_entities.get(pos)
	check(torch != null and torch.light.visible and torch.light.light_energy > 0
		and inv.count_of(116) == 3 and world._torch_save_list() == [[8, 4, 8]], "lit wall torch")
	world._apply_ray_edit(Blocks.Id.AIR)
	check(world._torch_cells.is_empty() and world._torch_entities.is_empty(), "remove torch")
	world._apply_ray_edit(Blocks.Id.AIR)
	world.player.position = Vector3(8.5, 4.5, 8.5)
	world._tick_drops(0.016)
	world.player.position.z = 7.5
	world._tick_drops(0.016)
	check(world._drops.is_empty() and inv.count_of(116) == 4 and inv.count_of(id) == total,
		"recover torch and " + Blocks.NAMES[id])
	WorldRoot.torch_cells_ref = {}
	world.player.free()
	world.free()