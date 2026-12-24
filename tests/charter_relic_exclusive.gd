extends SceneTree
## In particular try to sell an owned copy and forge one in Creative.
const RELICS = {664:'head',665:'weapon',666:'weapon',667:'chest'}
const Hunt = preload('res://scripts/hunt_rewards.gd')

func _initialize(): run.call_deferred()

func run():
	var w:=preload('res://tests/realms_test.gd').Fixture.new()
	root.add_child(w)
	w.add_child(w.player)
	w.add_child(w._inventory)
	var live:=preload('res://scripts/living_world.gd').new()
	w.add_child(live)
	live.set_physics_process(false)
	var inv:PlayerInventory=w._inventory
	var econ=live.economy
	var common:=Items.common_ids()
	var missing:=[]
	for id in RELICS:
		if not Items.exists(id) or not Items.royal(id): missing.append(id)
	if missing:
		print('CHARTER_RELIC_MISSING ',missing)
		quit(1)
		return
	assert(inv.add(Blocks.Id.LOG)==1)
	inv.select_slot(1)
	for id in RELICS:
		assert(id not in common and inv.gear_slot(id)==RELICS[id] and Items.stack_size(id)==1)
		var fake:={recipe='counterfeit',output={id=id,count=1,label=Items.item_name(id)},inputs=[{id=Blocks.Id.LOG,count=1}]}
		assert('royal' in Recipes.error_for(fake))
		for mode in [false,true]:
			inv.set_creative(mode)
			var before:=inv.snapshot_slots()
			assert(not Crafting.can_craft(inv,fake) and Crafting.max_batches(inv,fake,0)==0)
			assert(Crafting.craft(inv,fake)=='REFUSED_INPUT' and inv.snapshot_slots()==before)
		inv.pick(202)
		inv.pick(id)
		assert(inv.active_item()==202)
		var payload:=inv.save_data()
		payload.picks={'1':id}
		inv.load_data(payload)
		assert(inv.active_item()==0 and not inv.has(id))
		inv.set_creative(false)
		assert(inv.add(id)==1 and inv.active_item()==id and not inv.wear('feet',id))
		inv.set_creative(true)
		assert(inv.active_item()==0 and not inv.wear(RELICS[id],id))
		inv.set_creative(false)
		var saved:=inv.save_data()
		for role in econ.data.shops:
			assert(id not in econ.sale_ids(inv,role) and float(id) not in econ.data.shops[role])
			for buy in [true,false]:
				assert(econ.price({},id,buy)==0 and econ.trade(live,role,role,id,buy,1)=='Unavailable')
		assert(inv.save_data()==saved and inv.remove(id,1))
	for row in Recipes.menu_recipes(): assert(int(row.output.id) not in RELICS)
	var kiln=preload('res://scripts/kiln.gd')
	for id in kiln.PRODUCTS.values()+kiln.METALS.values(): assert(int(id) not in RELICS)
	var kinds:=preload('res://scripts/fauna.gd').SPECIES + preload('res://scripts/predators_model.gd').KINDS
	kinds+=preload('res://scripts/monsters.gd').KINDS + ['witch','sorcerer']
	seed(518)
	for kind in kinds:
		for roll in 256:
			for id in Hunt.drops(kind): assert(id not in RELICS,kind)
	print('CHARTER_RELIC_EXCLUSIVE_OK roles=',econ.data.shops.size(),' quest-only=',RELICS.keys())
	quit()
