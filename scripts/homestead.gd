extends RefCounted

const Audio = preload("res://scripts/play_audio.gd")
const CAPACITY := 12

# Each furniture key owns a stack of inventory cursor records, newest first out.
static func has_contents(live, key: String) -> bool:
	return not live.world._inventory.storage.get(key, []).is_empty()

static func hint(live, key: String, use: bool) -> String:
	var record: Array = live.decor.records.get(key, [])
	if record.is_empty(): return ""
	var id := int(record[0])
	match id:
		504, 506, 531, 532, 533, 534, 535, 536, 550, 551:
			if use and live.world.hud != null: live.world.hud._toggle_craft()
			return "Craft at " + Items.item_name(id)
		516:
			return _sleep(live, use)
		505, 548, 549, 628, 734:
			return _cook(live, key, use)
		507, 521, 522, 615:
			return _storage(live, key, use)
	return ""

static func _refuse(live, use: bool, reason: String) -> String:
	if use: live.say(reason)
	return reason

static func _done(live, key: String, text: String, cue: String) -> void:
	live.save()
	live.say(text)
	var r: Array = live.decor.records[key]
	Audio.emit(live.field, cue, Vector3(r[1], r[2], r[3]))

static func _storage(live, key: String, use: bool) -> String:
	var inv = live.world._inventory
	var stacks: Array = inv.storage.get(key, [])
	var status := "  %d/%d" % [stacks.size(), CAPACITY]
	var id: int = inv.selected_id()
	if inv.is_creative(): return _refuse(live, use, "Switch to Survival for storage")
	if id > 0:
		if stacks.size() >= CAPACITY: return _refuse(live, use, "Full - empty hand to withdraw")
		var label := "%d %s" % [inv.selected_count(), Items.item_name(id)]
		if use:
			stacks.append(inv.op_slot(inv.selected_index(), {}, 0))
			inv.storage[key] = stacks
			_done(live, key, "Stored " + label, "workshop.chest_close")
		return "Store " + label + status
	if stacks.is_empty(): return _refuse(live, use, "Empty - select a stack to store")
	var top: Dictionary = stacks.back()
	var item := int(top.id)
	var count := int(top.count)
	var label := "%d %s" % [count, Items.item_name(item)]
	if use:
		if not inv.op_slot(inv.selected_index(), {"id":item, "count":count}, 0).is_empty():
			return _refuse(live, use, "Inventory full")
		stacks.pop_back()
		if stacks.is_empty(): inv.storage.erase(key)
		_done(live, key, "Took " + label, "workshop.chest_open")
	return "Take " + label + status

# Raw beef/pork and flour each cost one fuel. The last ingredient or fuel
# may free the only output slot, so roll back rather than prechecking space.
static func _cook(live, key: String, use: bool) -> String:
	var inv = live.world._inventory
	var output := int({352:353, 354:355, 541:351}.get(inv.selected_id(), 0))
	var furnace := int(live.decor.records[key][0]) == 505
	var charring:bool = furnace and inv.selected_id()==Blocks.Id.LOG
	if charring: output = 301
	if not output: return _refuse(live,use,"Select a log, raw meat or flour" if furnace else "Select raw meat or flour")
	# Reserve the selected log for charring. Never burn the product as its own fuel.
	var fuel := 0
	for candidate in ([Blocks.Id.PLANKS,Blocks.Id.LOG,300] if charring else [300,301,Blocks.Id.PLANKS,Blocks.Id.LOG]):
		if inv.has(candidate,2 if charring and candidate==Blocks.Id.LOG else 1):
			fuel = candidate
			break
	if not inv.is_creative() and not fuel: return _refuse(live,use,"Need a plank, extra log or coal" if charring else "Need wood, coal or charcoal")
	var food := Items.item_name(output)
	if use:
		var before = inv.snapshot_slots()
		if not inv.is_creative():
			var slot: int = inv.selected_index()
			var stack: Dictionary = inv.op_slot(slot, {}, 0)
			stack.count -= 1
			if stack.count > 0: inv.op_slot(slot, stack, 0)
			if not inv.remove(fuel):
				inv.restore_slots(before)
				return _refuse(live,use,"Missing fuel")
		if inv.add(output) != 1:
			inv.restore_slots(before)
			return _refuse(live, use, "Inventory full")
		_done(live, key, ("Made " if charring else "Cooked ") + food, "workshop.furnace_ignite")
	return ("Make " if charring else "Cook ") + food + ("" if inv.is_creative() else " - fuel: 1 " + Items.item_name(fuel))

static func _sleep(live, use: bool) -> String:
	var world = live.world
	# Match the living world's night window; after midnight it is already tomorrow.
	if world._time >= 0.23 and world._time <= 0.77: return _refuse(live, use, "Rest at night")
	if use:
		if world._time > 0.77: world._day += 1
		world._time = 0.25
		live.health = live.max_health
		live.stamina = live.max_stamina
		live.winded = false
		world._inventory.mark_dirty() # The player save owns the clock.
		live.save()
		live.say("Rested until dawn")
	return "Sleep until dawn"
