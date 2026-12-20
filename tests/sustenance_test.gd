extends SceneTree

const Food = preload("res://scripts/sustenance.gd")

class Session:
	var world := {"_inventory": PlayerInventory.new()}
	var state := {}
	var health := 17
	var clock := 10.0
	var hurt_until := 0.0
	var max_health := 24
	var message := ""
	var saved := ""
	var saves := 0

	func say(text:String) -> void:
		message = text

	func save() -> void:
		saves += 1
		saved = JSON.stringify({"state":state, "inventory":world._inventory.save_data()})

var failures := 0

func check(ok:bool, reason:String) -> void:
	if not ok:
		failures += 1
		push_error(reason)

func _initialize() -> void:
	var live := Session.new()
	var inv:PlayerInventory = live.world._inventory
	inv.ensure_ready()
	inv.add(350, 2)
	inv.op_slot(2, {"id":350, "count":1}, 0)
	inv.select_slot(2)
	check(not Food.eat(live) and inv.count_of(350)==3, "Legacy saves start full")
	live.state.hunger = 90
	check(Food.eat(live) and live.message.contains("Apple"), "Confirm eating an apple")
	check(live.saves==1, "Only a successful meal saves")
	var restored:Dictionary = JSON.parse_string(live.saved)
	live.state = restored.state
	inv.load_data(restored.inventory)
	check(live.state.hunger==100 and inv.selected_id()==0 and inv.count_of(350)==2, "Reload capped hunger and exact selected stack")
	live.state.hunger = 0
	check(not Food.eat(live), "Empty hand cannot consume another stack")
	inv.add(1)
	inv.select_item(1)
	check(not Food.eat(live) and inv.count_of(1)==1, "Nonfood is untouched")
	for id in [350,351,352,353,354,355,356,357,358,556,557,558,559,560,561]:
		inv.add(id)
		inv.select_item(id)
		live.state.hunger = 0
		var before := inv.count_of(id)
		check(Food.eat(live) and live.state.hunger>0 and inv.count_of(id)==before-1, "Eat one %s" % id)
	inv.select_item(350)
	inv.set_creative(true)
	check(not Food.eat(live) and inv.count_of(350)==2, "Creative never consumes food")
	live.state.hunger=90
	Food.tick(live,9)
	check(live.health==17 and live.state.hunger==90, "Creative bypass")
	inv.set_creative(false)
	Food.tick(live,9)
	check(live.health==18 and live.state.hunger<90, "Fed regeneration")
	live.state.hunger=0
	Food.tick(live,60)
	check(live.health==18 and live.state.hunger==0, "No starvation or hungry healing")
	inv.free()
	if not failures: print('SUSTENANCE_OK')
	print("SUSTENANCE failures=", failures)
	quit(int(failures>0))
