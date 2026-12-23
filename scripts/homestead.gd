extends RefCounted

const Audio = preload("res://scripts/play_audio.gd")
const Kiln = preload("res://scripts/kiln.gd")
const Store = preload("res://scripts/chest_store.gd")
const Home = preload("res://scripts/home_spawn.gd")
const CAPACITY := Store.CAPACITY

# Loaded containers cannot be removed.
static func has_contents(live, key: String) -> bool:
	return contents_at(live.world._inventory, key, live.decor.records.get(key, []))

static func contents_at(inv, key: String, record: Array) -> bool:
	if not inv.storage.get(key, []).is_empty(): return true
	return inv.kilns.has(key) and Kiln.replacement(inv,key,record).is_empty()

static func hint(live, key: String, use: bool) -> String:
	var record: Array = live.decor.records.get(key, [])
	if record.is_empty(): return ""
	var id := int(record[0])
	if id in Store.IDS: return _storage(live, key, use)
	match id:
		504, 506, 531, 532, 533, 534, 535, 536, 550, 551:
			if use and live.world.hud != null:
				live.world.hud._toggle_craft()
				if id in [504,506] and "_craft" in live.world.hud and live.world.hud._craft and live.world.hud._craft.is_open():
					live.world.hud._craft.show_station(id)
			return "Craft at " + Items.item_name(id)
		516, 940, 1152:
			return _sleep(live, key, use)

		505, 637:
			var station := "Bloomery" if id == 637 else "Furnace"
			var needed := Kiln.replacement(live.world._inventory,key,record)
			if needed != '': return 'Place a %s here to recover batch' % needed
			var batch=Kiln.status(live,key)
			if use and live.world.hud!=null: live.world.hud.open_furnace(live,key)
			if batch.remaining>0: return '%s - %ds' % [station, ceili(batch.remaining)]
			if batch.output: return 'Collect %d x %s' % [batch.get('count',1),Items.item_name(batch.output)]
			if id == 637: return 'Bloomery - Ore or iron ingots + coal or charcoal'
			return 'Furnace - Charcoal or food + fuel'
		548, 549, 628, 734:
			return _cook(live, key, use)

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
	if use and live.world.hud != null: live.world.hud.open_chest(live, key)
	return "Open " + Items.item_name(int(live.decor.records[key][0])) + status

# Raw beef/pork and flour each cost one fuel. The last ingredient or fuel
# may free the only output slot, so roll back rather than prechecking space.
static func _cook(live, key: String, use: bool) -> String:
	var inv = live.world._inventory
	var output := int({352:353, 354:355, 541:351}.get(inv.selected_id(), 0))
	if not output: return _refuse(live,use,"Select raw meat or flour")
	var fuel := 0
	for candidate in [300,301,Blocks.Id.PLANKS,Blocks.Id.LOG]:
		if inv.has(candidate):
			fuel = candidate
			break
	if not inv.is_creative() and not fuel: return _refuse(live,use,"Need wood, coal or charcoal")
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
		_done(live, key, "Cooked " + food, "workshop.furnace_ignite")
	return "Cook " + food + ("" if inv.is_creative() else " - fuel: 1 " + Items.item_name(fuel))

static func _sleep(live, key: String, use: bool) -> String:
	var world = live.world
	# Match the living world's night window; after midnight it is already tomorrow.
	if world._time >= 0.23 and world._time <= 0.77:
		if use: Home.bind_home(live, key)
		return "Set home (respawn)"
	if use:
		if world is WorldRoot and is_instance_valid(world.player) and live.is_inside_tree():
			preload("res://scripts/rest513.gd").new().begin(live, _dawn.bind(live,key))
		else:
			_dawn(live,key)
	return "Set home + Sleep until dawn"

static func _dawn(live, key:String) -> void:
	var world = live.world
	if world._time > 0.77: world._day += 1
	world._time = 0.25
	live.health = live.max_health
	live.stamina = live.max_stamina
	live.winded = false
	world._inventory.mark_dirty() # The player save owns the clock.
	if Home.bind_home(live, key):
		live.say("Home set • Rested until dawn")
	else:
		live.save()
		live.say("Rested • Home not set: no safe space")
	if world is WorldRoot: world._apply_daylight()
