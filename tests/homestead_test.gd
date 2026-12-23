extends SceneTree


class BenchHUD:
	var opens := 0
	var chest_key := ''
	func open_chest(_live,key): chest_key=key
	var furnace_key := ''
	func open_furnace(_live,key): furnace_key=key
	func _toggle_craft(): opens += 1

class Farm:
	var world := {"_inventory": PlayerInventory.new(), "_time":0.85, "_day":4, "hud":BenchHUD.new()}
	var health := 5
	var max_health := 20
	var stamina := 0.0
	var max_stamina := 100
	var winded := true
	var decor := {"records": {"a": [507,1,2,3,0], "b": [521,4,5,6,0]}}
	var field: Node
	var saves := 0
	var message := ""
	func say(text: String): message = text
	func save(): saves += 1

func _initialize():
	var home = load("res://scripts/homestead.gd")
	assert(home != null, "Furniture has no use handler")
	var live := Farm.new()
	var inv = live.world._inventory
	inv.ensure_ready()
	inv.add(2, 6)
	inv.select_slot(1)
	inv.op_slot(1, {"id":2, "count":3}, 0)
	var store=preload("res://scripts/chest_store.gd")
	assert("Open" in home.hint(live, "a", false))
	assert(live.saves == 0 and inv.count_of(2) == 9)
	home.hint(live, "a", true)
	assert(live.world.hud.chest_key=='a' and inv.count_of(2)==9)
	assert(store.transfer(live,'a',false,1,true,0))
	assert(inv.selected_id() == 0 and inv.count_of(2) == 6)
	assert(home.has_contents(live, "a") and not home.has_contents(live, "b"))
	var data: Dictionary = JSON.parse_string(JSON.stringify(inv.save_data()))
	assert(data.has("storage"))
	inv.storage.clear()
	inv.load_data(data)
	assert(home.has_contents(live, "a"))
	home.hint(live, "b", true)
	assert(live.saves == 1 and inv.count_of(2) == 6)
	home.hint(live, "a", true)
	assert(store.transfer(live,'a',true,0,false,1))
	assert(inv.selected_count() == 3) # Returned to the empty hand, not another stack.
	assert(inv.count_of(2) == 9 and not home.has_contents(live, "a"))
	assert(live.saves == 2)
	live.decor.records.a[0] = 505
	home.hint(live,'a',true)
	assert(live.world.hud.furnace_key=='a' and live.saves==2,'F opens furnace without consuming items')
	# Other cooking stations still operate directly on the selected stack.
	live.decor.records.a[0] = 548
	inv.add(352, 5)
	inv.select_slot(6)
	inv.op_slot(6, {"id":352, "count":2}, 0)
	assert("coal" in home.hint(live, "a", true).to_lower())
	assert(inv.count_of(352) == 7 and live.saves == 2)
	inv.add(301, 1)
	assert("Cook" in home.hint(live, "a", false) and inv.count_of(301) == 1)
	home.hint(live, "a", true)
	assert(inv.count_of(353) == 1 and inv.selected_count() == 1 and inv.count_of(301) == 0)
	inv.select_slot(7)
	inv.op_slot(7, {"id":354, "count":2}, 0)
	inv.add(300, 2)
	inv.add(2, 5000)
	var before = inv.snapshot_slots()
	assert("full" in home.hint(live, "a", true))
	assert(inv.snapshot_slots() == before and live.saves == 3)
	assert("full" in live.message)
	live.decor.records.a[0] = 516
	assert("Sleep" in home.hint(live, "a", false) and live.world._day == 4)
	inv.take_dirty()
	home.hint(live, "a", true)
	assert(live.world._time == 0.25 and live.world._day == 5 and inv.take_dirty())
	assert(live.health == 20 and live.stamina == 100 and not live.winded)
	home.hint(live, "a", true)
	assert(live.saves == 4 and live.world._day == 5)
	live.world._time = 0.1
	home.hint(live, "a", true)
	assert(live.saves == 5 and live.world._day == 5 and live.world._time == 0.25)
	for station in [504, 506, 531, 535]:
		live.decor.records.a[0] = station
		var opens: int = live.world.hud.opens
		assert("Craft" in home.hint(live, "a", false) and live.world.hud.opens == opens)
		home.hint(live, "a", true)
		assert(live.world.hud.opens == opens + 1)
	assert(home.hint(live, "gone", true) == "" and live.saves == 5)
	inv.set_creative(true)
	live.world.hud.chest_key = ''
	home.hint(live,'b',true)
	assert(live.world.hud.chest_key=='b' and live.saves==5,'Creative opens read-only storage')
	inv.free()
	print("HOMESTEAD_OK")
	quit()