extends SceneTree
## Check the shop timetable against the same actor/sight checks used for deals.
const Test = preload('res://tests/shop_shift_test.gd')
const Living = preload('res://scripts/living_world.gd')
const ID = 'court/quartermaster'
var failed := false

func _initialize(): run.call_deferred()

func check(value:bool,description:String):
	if value: return
	failed = true
	print('CITY_FAIL ',description)

func run():
	var gen := WorldGen.new()
	gen._setup(51708)
	var small := Vector2i.ZERO
	for i in range(1,3000):
		var cell := Vector2i(i%51-25,floori(i/51.0)-25)
		var plan := Living.Sites.plan(gen,cell.x,cell.y)
		if plan.get('town',false) and plan.keep and not plan.get('city',false) and cell!=Vector2i.ZERO:
			small = cell
			break
	assert(small!=Vector2i.ZERO)
	for cell in [Vector2i.ZERO,Vector2i(-1,-2),small]:
		await inspect(cell)
	if not failed: print('CITY_MARKET518_SITES_OK')
	quit(int(failed))

func inspect(cell:Vector2i):
	var w := Test.World.new()
	w._cfg_seed = 72039 if cell==Vector2i(-1,-2) else 51708
	w.player.free()
	w.player = Test.Guest.new()
	root.add_child(w)
	w.add_child(w.player)
	w.add_child(w._inventory)
	w.regions[cell] = WorldGen.generate_region(w._cfg_seed,cell.x,cell.y)
	var live := Living.new()
	w.add_child(live)
	live.set_physics_process(false)
	var site := live.Sites.plan(live.gen,cell.x,cell.y)
	var city:bool = site.get('city',false)
	var base := Vector3(site.center)+Vector3(cell.x*256+.5,1,cell.y*256+.5)
	var key := str(cell)+'/'
	w.player.position = base
	live.populate(base)
	var v:Node3D = live.homes[key]
	var children := v.get_child_count()
	live.populate(base)
	check(children==v.get_child_count(),'duplicate shop on rescan')
	var signs := []
	for label in v.find_children('*','Label3D',true,false):
		if label.visible and not label.no_depth_test: signs.append(label.text.to_lower())
	var paint := ' '.join(signs)
	print('CITY_SIGNS ',cell,' ',signs)
	check('quartermaster' in paint and 'buy' in paint and 'sell' in paint and 'always open' in paint,'unsigned court')
	check('08:00' in paint and '16:00' in paint,'no shop hours')
	var keeper:Dictionary = live.actors[key+ID]
	var smith:Dictionary = live.actors.get(key+('city/smith0' if city else 'court/smith'),{})
	var trader:Dictionary = live.actors[key+('city/merchant0' if city else 'merchant')]
	await physics_frame
	w._time = .5
	for i in 900:
		live.resident(trader,.05)
		if trader.has('shop_action'): break
	for minute in [479,480,959,960,1439,0]:
		w._time = minute/1440.0
		var open:bool = minute>=480 and minute<960
		live.resident(keeper,.05)
		check(live.ShopShift.available(live,keeper),'quartermaster closed at '+str(minute))
		check(live.ShopShift.available(live,trader)==open,'day merchant hours '+str(minute))
		if not smith.is_empty():
			check(live.ShopShift.keeper(smith) and live.ShopShift.available(live,smith)==open,'smith hours '+str(minute))
	live.alarms[key] = live.clock+2
	check(not live.ShopShift.available(live,keeper),'alarm did not close shop')
	live.alarms.clear()
	var at := Vector3i(keeper.home.floor())
	WorldGen.set_block(w.regions[cell],at.x&255,at.y,at.z&255,Blocks.Id.STONE)
	live.populate(base)
	var fallback := base+(Vector3(6,0,1) if city else Vector3(15,0,2))
	check(live.actors.has(key+ID) and live.actors[key+ID].node.position==fallback,'missing gate alternative in '+key)
	var other := Vector3i(fallback.floor())
	WorldGen.set_block(w.regions[cell],other.x&255,other.y,other.z&255,Blocks.Id.STONE)
	live.populate(base)
	check(not live.actors.has(key+ID) and not v.has_node('WatchCounter'),'spawned inside saved build')
	WorldGen.set_block(w.regions[cell],other.x&255,other.y,other.z&255,Blocks.Id.AIR)
	check(w.get_block_world(at.x,at.y,at.z)==Blocks.Id.STONE,'overwrote saved block')
	WorldGen.set_block(w.regions[cell],at.x&255,at.y,at.z&255,Blocks.Id.AIR)
	live.populate(base)
	keeper = live.actors[key+ID]
	w.regions.erase(cell)
	check(not live.ShopShift.available(live,keeper),'unloaded quartermaster accepted trade')
	w.queue_free()
	await process_frame
	await process_frame
