extends SceneTree
## Walk live catalogs and commit each listed sale through the production economy.
const Fixture = preload("res://tests/realms_test.gd").Fixture
const Living = preload("res://scripts/living_world.gd")
const Weapons = preload("res://scripts/weapon_stats.gd")
const Spells = preload("res://scripts/player_magic.gd").SPELLS
const Hunt = preload("res://scripts/hunt_rewards.gd")
const Vault = preload("res://scripts/deep_vault.gd")
const Packs = preload("res://scripts/trail_packs.gd")
const B = Blocks.Id

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var w := Fixture.new()
	root.add_child(w)
	var gen := WorldGen.new()
	for world_seed in range(1337,1390):
		gen._setup(world_seed)
		if not Vault.plan(gen,0,0).is_empty():
			w._cfg_seed = world_seed
			break
	w.setup()
	var live := Living.new()
	w.add_child(live)
	live.set_physics_process(false)
	var inv := w._inventory
	var econ = live.economy
	var catalog := Items.catalog_ids()
	var roles := {}
	for role in econ.data.shops:
		roles[role] = []
		var shop:Dictionary = econ.merchant(inv,role,role,w._day)
		assert(shop.stock.size() == econ.data.shops[role].size())
		for code in econ.data.shops[role]:
			var id := int(code)
			var row:Dictionary = econ.data.goods[str(id)]
			assert(shop.stock[str(id)] == row.stock and econ.lot(id) == row.lot)
			assert(econ.price(shop,id,true) == row.buy and econ.price(shop,id,false) == row.sell)
	for id in catalog:
		var lot:int = econ.lot(id)
		assert(lot > 0 and lot <= PlayerInventory.MAX_STACK)
		assert(inv.add(id,lot) == lot)
		for role in roles:
			var stocked:bool = float(id) in econ.data.shops[role]
			var listed:Array = econ.sale_ids(inv,role)
			if Items.royal(id):
				assert(not stocked and listed.is_empty())
				assert(econ.trade(live,role,role,id,true,1)=="Unavailable")
			if stocked: assert(listed == [id])
			if listed.is_empty():
				assert(econ.trade(live,role,role,id,false,1) != "" and inv.has(id,lot))
				continue
			assert(listed == [id] and listed[0] is int)
			roles[role].append(id)
			var shop:Dictionary = inv.shops[role]
			var stock:Dictionary = shop.stock.duplicate()
			var pay:int = econ.price(shop,id,false)
			var gold := inv.gold
			if not stocked: assert(econ.trade(live,role,role,id,true,1) == "Unavailable")
			assert(pay > 0 and econ.trade(live,role,role,id,false,1) == "")
			assert(inv.gold == gold+pay and not inv.has(id))
			if stocked: stock[str(id)] += 1
			assert(shop.stock == stock and shop.trust == roles[role].size())
			assert(inv.add(id,lot) == lot)
		assert(inv.remove(id,lot))
		if Items.royal(id): continue
		if Weapons.base_damage(id) > 0 or Spells.has(id) or inv.gear_slot(id) != "" \
				or Items.category(id) in ["weapon","armor","tool"] or id in [206,554,555,572,644]:
			assert(id in roles.blacksmith,Items.item_name(id))
	assert(roles.merchant == Items.common_ids() and roles.merchant.size() == 751 and 721 in roles.merchant)
	var recipes := Recipes.menu_recipes()
	for r in recipes: assert(int(r.output.id) in roles.merchant)
	var kiln = preload("res://scripts/kiln.gd")
	for id in kiln.PRODUCTS.values()+kiln.METALS.values(): assert(id in roles.merchant)
	for id in [B.DIAMOND_BLOCK,B.DIAMOND_ORE,304,305,306,312,406,577,578,579,1050,1051]:
		assert(id in roles.healer and econ.lot(id) == (3 if id == 406 else 1))
	for id in [0,-1,99,999999]:
		assert(econ.price({},id,false) == 0 and econ.trade(live,"merchant","merchant",id,false,1) != "")
	assert(econ.sale_ids(inv,"unknown").is_empty())
	for role in roles: print("BUYERS516_ROLE ",role,"=",roles[role].size())
	print("BUYERS516_CATALOG_OK ids=",catalog.size()," recipes=",recipes.size())

	# Include predators and hostile townsfolk rigs which aren't in Monsters.KINDS.
	var kinds := preload("res://scripts/fauna.gd").SPECIES + preload("res://scripts/predators_model.gd").KINDS
	kinds += preload("res://scripts/monsters.gd").KINDS + ["witch","sorcerer"]
	var seen := {}
	var drops := {}
	seed(516)
	for kind in kinds:
		if seen.has(kind): continue
		seen[kind] = true
		for draw in 256:
			var goods := Hunt.drops(kind)
			goods.erase("gold")
			assert(not goods.is_empty(),kind)
			for id in goods:
				assert(id in roles.merchant and econ.lot(id) == 1,kind)
				drops[id] = 1
	assert(drops.has_all([562,565,566,567,305,306,311,312,352,354,358]))
	Packs.leave(inv,Vector3.ZERO,drops)
	assert(not Packs.take(inv,0).is_empty() and inv.packs.is_empty())
	for id in drops: assert(econ.trade(live,"merchant","merchant",id,false,1) == "")
	var cart := Vector3(w.regions[Vector2i.ZERO].old_mine.cart)+Vector3(.5,0,.5)
	live.old_mines.tick(live,cart)
	assert("Take iron ore" in live.interact(cart,true))
	assert(econ.trade(live,"merchant","merchant",307,false,1) == "")
	assert(live.old_mines.hint(live,cart,true).is_empty() and not inv.has(307))

	# Generate a solved vault, defeat its actual warden and sell the chest drop.
	var plan := Vault.plan(live.gen,0,0)
	var key := "vault/(0, 0)/"
	for i in 2: live.state[key+str(i)] = live.vaults.answer(plan,i)
	var chest := Vector3(plan.loot)+Vector3(.5,0,.5)
	live.populate(chest)
	assert(live.actors.has(key+"warden"))
	live.hit(live.actors[key+"warden"],10000,true)
	live.populate(chest)
	assert("reliquary" in live.interact(chest,true))
	assert(econ.sale_ids(inv,"merchant") == [B.DIAMOND_ORE])
	assert(econ.trade(live,"merchant","merchant",B.DIAMOND_ORE,false,1) == "")
	live.populate(chest)
	assert(not live.actors.has(key+"loot"))
	DirAccess.remove_absolute(live.path)
	DirAccess.remove_absolute(w.folder)
	print("BUYERS516_LOOT_OK kinds=",seen.size()," drops=",drops.size()," vault_seed=",w._cfg_seed," mine=once")
	quit()
