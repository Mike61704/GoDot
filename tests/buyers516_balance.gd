extends SceneTree
## Cheapest shop-funded unit cost, including substitutions and intermediate recipes.
## Ignore setup, time, limited stock and rounding up batches in the player's favor.
const Kiln = preload("res://scripts/kiln.gd")
const Stable = preload("res://scripts/castle_stable.gd")
const Jobs = preload("res://scripts/prop_use.gd").JOBS
const B = Blocks.Id
var econ = preload("res://scripts/economy.gd").new()
var cost := {}

func offer(id:int,amount:float) -> void:
	if amount < cost.get(id,INF): cost[id] = amount

func cheapest(ids:Array) -> float:
	var value := INF
	for id in ids: value = minf(value,cost.get(id,INF))
	return value

func refine(recipes:Array) -> void:
	for r in recipes:
		var total := 0.0
		for input in r.inputs:
			var unit := INF
			for option in input.get("any_of",[input]):
				unit = minf(unit,cost.get(int(option.id),INF))
			total += unit*input.count
		offer(int(r.output.id),total/r.output.count)
	for products in [Kiln.METALS,Kiln.PRODUCTS]:
		for input in products:
			var fuel := cheapest(Kiln.METAL_FUELS if input in Kiln.METALS else Kiln.FUELS)
			offer(products[input],cost.get(input,INF)+fuel*Kiln.fuel_cost(input,64)/64.0)
	for job in Jobs.values():
		# The trough returns its reusable bucket. Water is gathered, not purchased.
		if job.give.has(B.WATER): continue
		var total := 0.0
		for id in job.cost: total += cost.get(id,INF)*job.cost[id]
		for id in job.give: offer(id,total/job.give[id])

func _initialize() -> void:
	var recipes := Recipes.menu_recipes()
	var shop := {"trust":6}
	for role in econ.data.shops:
		for code in econ.data.shops[role]:
			var id := int(code)
			if id == 0: continue
			var buy:int = econ.price(shop,id,true)
			assert(buy == ceili(econ.data.goods[str(id)].buy*.9))
			assert(econ.price(shop,id,false) < buy,Items.item_name(id))
			offer(id,float(buy)/econ.lot(id))
	for i in range(1,Stable.ITEMS.size()):
		var id:int = Stable.ITEMS[i]
		assert(econ.price(shop,id,false) < Stable.COST[i])
		offer(id,Stable.COST[i])
	var previous := {}
	# Treat trough water as free for any subsequent craft.
	offer(B.WATER,0)
	# Breaking a placed iron ore block on a copper cell produces BOTH loose
	# ores. Allocate its 17g once, not the entire cost to each product.
	var copper_share := 3.0
	offer(307,cost[B.IRON_ORE]-copper_share)
	offer(638,copper_share)
	for pass_index in recipes.size():
		previous = cost.duplicate()
		refine(recipes)
		if cost == previous: break
	assert(cost == previous)
	assert(econ.price(shop,638,false) < cost[638] and econ.price(shop,309,false) < cost[309],
		"Selling both byproducts of a purchased iron ore block creates gold")
	# These predate the new buyers. Pin the original payouts; don't whitelist
	# other crafts or quietly make a legacy margin worse.
	var original := {B.STONE_BRICKS:[1.2,2],100:[.625,1],116:[1.71875,2],516:[6.25,20],
		517:[3.75,6],518:[7.5,12],539:[2.5,3],113:[21.375,25],202:[36.3125,45]}
	var margins := []
	for id in Items.catalog_ids():
		var pay:int = econ.price(shop,id,false)
		if Items.royal(id):
			assert(pay==0 and econ.price(shop,id,true)==0 and not cost.has(id))
			continue
		assert(pay == econ.price({"trust":0},id,false) and pay > 0)
		if not cost.has(id) or id == B.WATER: continue
		var per_unit := float(pay)/econ.lot(id)
		if per_unit >= cost[id]:
			print("MARGIN ",id," ",Items.item_name(id)," cost=",cost[id]," sale=",per_unit)
			assert(original.has(id),"New profitable or free shop-funded craft: "+Items.item_name(id))
			assert(cost[id] >= original[id][0] and per_unit == original[id][1])
			margins.append(id)
	assert(econ.lot(B.WATER) == 64 and econ.price(shop,B.WATER,false) == 1)
	print("BUYERS516_BALANCE_OK priced_paths=",cost.size()-1," legacy_margins=",margins," new=0")
	quit()
