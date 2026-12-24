extends SceneTree

const Living = preload('res://scripts/living_world.gd')

# Skip terrain streaming, but keep both real save paths and the dirty-inventory callback.
class Clinic extends WorldRoot:
	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_DISABLED
		_inventory = PlayerInventory.new()
		_inventory.save_path_override = _seed_save_dir().path_join('player_save.json')
		add_child(_inventory)
		_living = Living.new()
		add_child(_living)

func _initialize() -> void:
	run.call_deferred()

func snapshot(w:Clinic) -> Array:
	var live = w._living
	var inv := w._inventory
	var shop:Dictionary = inv.shops.apoth
	return [live.health, int(live.state.health), inv.gold, int(shop.stock['0']), int(shop.trust)]

func run() -> void:
	var folder := 'user://healer_'+str(Time.get_ticks_usec())
	var failed := false
	for blocked in ['living.json.tmp','player_save.json.tmp','']:
		var w := Clinic.new()
		w._save_base = folder.path_join('case_'+blocked.get_basename())
		root.add_child(w)
		var live = w._living
		var inv := w._inventory
		inv.set_creative(false)
		inv.gold = 40
		live.health = 7
		var shop:Dictionary = live.economy.merchant(inv,'apoth','healer',w._day)
		shop.stock['0'] = 3
		shop.trust = 2
		assert(w._save_player() and live.try_save())
		var expected := snapshot(w)
		var path := w._seed_save_dir().path_join(blocked)
		if blocked.is_empty():
			expected = [live.max_health, live.max_health, inv.gold-live.economy.price(shop,0,true), 2, 3]
		else:
			assert(DirAccess.make_dir_absolute(path)==OK)
		inv.mark_dirty()
		var result:String = live.economy.trade(live,'apoth','healer',0,true,1)
		var memory := snapshot(w)
		if shop.stock['0']!=expected[3] or shop.trust!=expected[4]:
			failed = true
			print('Open merchant has stale stock or trust: ',shop)
		if not blocked.is_empty(): assert(DirAccess.remove_absolute(path)==OK)
		# Reload before any autosave could mask a partial transaction.
		assert(inv.load_from_disk())
		live.free()
		w._living = Living.new()
		w.add_child(w._living)
		var disk := snapshot(w)
		print('HEALER_SAVE blocked=',blocked,' result=',result,' memory=',memory,' reload=',disk)
		if memory!=expected or disk!=expected or result.is_empty()!=blocked.is_empty():
			failed = true
			print('Expected health, cached health, gold, stock, trust: ',expected)
		w.free()
	if not failed: print('HEALER_SAVE_OK')
	quit(1 if failed else 0)
