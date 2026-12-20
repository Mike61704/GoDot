extends SceneTree
const Fixture = preload("res://tests/realms_test.gd").Fixture
const Living = preload("res://scripts/living_world.gd")
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var w := Fixture.new()
	root.add_child(w)
	w.setup()
	var live := Living.new()
	w.add_child(live)
	live.set_physics_process(false)
	var inv := w._inventory
	var econ = live.economy
	for role in econ.data.shops:
		for id in econ.data.shops[role]:
			var row:Dictionary = econ.data.goods[str(int(id))]
			assert(row.sell>=0 and row.buy*.90>row.sell and row.lot>=1 and row.stock>0)
			assert(id==0 or PlayerInventory.item_name(int(id))!="?")
	var smith := "smith"
	var role := "blacksmith"
	assert(econ.trade(live,smith,role,103,true,1)!="")
	assert(econ.trade(live,smith,role,2,false,1)!="")
	assert(econ.trade(live,smith,role,28,false,-1)!="")
	var ore := Blocks.Id.GOLD_ORE
	inv.add(ore,5)
	assert(econ.trade(live,smith,role,ore,false,5)=="")
	assert(inv.gold==125 and not inv.has(ore))
	assert(econ.trade(live,smith,role,103,true,1)=="")
	assert(inv.gold==40 and inv.has(103))
	inv.add(303,20)
	assert(econ.trade(live,smith,role,303,false,20)=="")
	assert(inv.gold==840 and econ.price(inv.shops[smith],255,true)==238)
	assert(econ.trade(live,smith,role,255,true,2)=="")
	assert(econ.trade(live,smith,role,255,true,1)!="")
	assert(inv.gold==364)
	w._day += 1
	assert(econ.merchant(inv,smith,role,w._day).stock["255"]==2)
	var snapshot := inv.save_data()
	inv.add(2,5000)
	assert(econ.trade(live,smith,role,202,true,1)!="")
	assert(inv.gold==364 and not inv.has(202))
	inv.load_data(snapshot)
	var p := Vector3(128.5,94,128.5)
	live.add_actor("reward","enemy","skeleton",p)
	live.hit(live.actors.reward,100,true)
	assert(inv.gold==379 and inv.coins.size()==1)
	var path := w.folder.path_join("test.json")
	assert(inv.save_to_disk(path))
	inv.load_data({})
	assert(inv.load_from_disk(path))
	assert(inv.gold==379 and inv.coins.size()==1 and inv.shops[smith].trust==4)
	assert(econ.reward(inv,"first_hunt","world")==0)
	live.collect(p)
	assert(live.piles.size()==1)
	live.piles.values()[0].get_child(0).age = 1
	live.collect(p)
	assert(inv.gold>=381 and inv.gold<=385 and inv.coins.is_empty())
	var balance := inv.gold
	live.collect(p)
	assert(inv.gold==balance)
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(live.path)
	DirAccess.remove_absolute(w.folder)
	print("ECONOMY_OK rewards=once saves=ok merchants=",econ.data.shops.size())
	quit()
