extends 'res://tests/party_sheet_live.gd'
## Walk the route from the gate, not a teleport onto a vendor. Compare the
## chartered starter keep with a procedurally rolled capital in another region.
const Sites = preload('res://scripts/realm_sites.gd')
const Market = preload('res://scripts/trade_panel.gd')
const ID = 'court/quartermaster'
var w: WorldRoot
var live
var city: bool
var cell: Vector2i
var key: String
var base: Vector3
var post: Vector3
var folder := 'user://city518_'+str(Time.get_ticks_usec())

func run():
	root.size = Vector2i(1280,720)
	var ok := true
	for large in [false,true]:
		city = large
		cell = Vector2i(-1,-2) if city else Vector2i.ZERO
		key = str(cell)+'/'
		post = Vector3(-4,0,11) if city else Vector3(8,0,11)
		if not await visit(): ok = false
		await finish()
	if ok: print('CITY_FIXTURE_READY' if 'prepare' in OS.get_cmdline_user_args() else 'CITY_MARKET518_OK')
	quit(0 if ok else 1)

func boot(resume:bool):
	w = load('res://scenes/world.tscn').instantiate()
	w.world_seed = 72039 if city else 51708
	w.load_radius = 0
	w.mesh_radius_blocks = 42
	w.save_root = folder
	var gen := WorldGen.new()
	gen._setup(w.world_seed)
	var site := Sites.plan(gen,cell.x,cell.y)
	assert(site.keep and site.get('city',false)==city)
	base = Vector3(site.center)+Vector3(cell.x*256+.5,1,cell.y*256+.5)
	w.spawn_valid = not resume
	w.spawn_point = base+Vector3(0 if city else 11,.88,0)
	root.add_child(w)
	current_scene = w
	w._cycle_on = false
	live = w._living
	for i in 480:
		await physics_frame
		if live.initialized and w.player.is_on_floor() and live.homes.has(key): break
	assert(w._inv_loaded and live.homes.has(key) and w.player.is_on_floor())
	w._inventory.set_creative(false)
	w.player.set_physics_process(false)
	print('CITY_BOOT ',w.world_seed,' ',base,' ',w._rmeta[cell].src,' feet=',feet())

func finish():
	if paused: await press(KEY_ESCAPE)
	await create_timer(.75).timeout
	w.queue_free()
	await process_frame
	await process_frame

func feet() -> Vector3:
	return w.player.position-Vector3.UP*.85

func shot(tag:String):
	if DisplayServer.get_name()=='headless': return
	for i in 5: await RenderingServer.frame_post_draw
	var path := OS.get_environment('APPDATA')+'/city518_'+str(w.world_seed)+'_'+tag+'.png'
	assert(root.get_texture().get_image().save_png(path)==OK)
	print('CITY_RENDER ',path)

func walk(target:Vector3,yaw:float) -> bool:
	for i in 300:
		await physics_frame
		var gap := base+target-feet()
		if absf(gap.y)>.16: break
		gap.y = 0
		if gap.length()<.1:
			w.player.move_and_turn(1.0/60,Vector2.ZERO,yaw,0)
			return w.player.is_on_floor()
		var direction := gap.normalized().rotated(Vector3.UP,-yaw)
		w.player.move_and_turn(1.0/60,Vector2(direction.x,-direction.z),yaw,0)
	print('CITY_BLOCKED ',feet()-base,' toward ',target)
	return false

func visit() -> bool:
	# Optional replay against the disposable GDR and player files saved before
	# this feature was installed. Never use the active world's save root.
	var legacy := 'legacy' in OS.get_cmdline_user_args()
	var prepare := 'prepare' in OS.get_cmdline_user_args()
	if prepare or legacy: folder = 'user://city518_fixture'
	await boot(legacy)
	if prepare:
		w._inventory.gold = 73
		return w._save_player() and w._flush_cell(cell)
	if legacy: assert(w._rmeta[cell].src=='disk' and w._inventory.gold==73)
	w._time = .5
	var inv:PlayerInventory = w._inventory
	var lane := 0 if city else 11
	var front := Vector3.RIGHT if city else Vector3.BACK
	var yaw := PI/2 if city else 0.0
	w.player.move_and_turn(1.0/60,Vector2.ZERO,PI,.07)
	await shot('gate')
	if not city:
		if not await walk(Vector3(0,0,-1.25),PI/2): return false
		w.player.move_and_turn(1.0/60,Vector2.ZERO,-2.2,.25)
		await shot('hub')
	if not await walk(Vector3(-6,0,0) if city else Vector3(6.8,0,.9),PI): return false
	w.player.move_and_turn(1.0/60,Vector2.ZERO,PI,.26)
	await shot('directions')
	if not await walk(Vector3(lane,0,0),PI): return false
	if not await walk(Vector3(lane,0,7),PI): return false
	w.player.move_and_turn(1.0/60,Vector2.ZERO,2.57,.05)
	await shot('approach')
	# In the home keep turn at the cross street, clear of the mage patrol.
	if not await walk(Vector3(lane,0,11 if city else 14),PI): return false
	if not city and not await walk(Vector3(8,0,14),PI/2): return false
	if not await walk(post+front*2.25,yaw): return false
	w.player.move_and_turn(1.0/60,Vector2.ZERO,yaw,.1)
	inv._reset_slots()
	inv.gold = 500
	assert(inv.add(Blocks.Id.DIAMOND_ORE)==1)
	var at:Vector3 = w.player.position
	for t in [.5,.83]:
		w._time = t
		for i in 30: await physics_frame
		var hint:String = live.interact(feet(),false)
		print('CITY_HINT ',w.world_seed,' ',t,' ',feet(),' ',hint)
		if 'Trade with' not in hint or 'Quartermaster' not in hint: return false
		await shot('day' if t==.5 else 'night')
		if t>.8 and DisplayServer.get_name()!='headless':
			for i in 240:
				if live.speech.owner=='': break
				await physics_frame
			for width in [577,1920,1280]:
				root.size = Vector2i(width,360 if width==577 else (1080 if width==1920 else 720))
				await shot('open_'+str(width))
	await press(KEY_F)
	if not paused or not live.get_child(-1) is Market or live.get_child(-1).key!=key+ID:
		print('CITY_MISSING: F at the court after hours did not open the quartermaster')
		return false
	var panel:Market = live.get_child(-1)
	var item:int = panel.selected
	var price:int = live.economy.price(panel.wear,item,true)
	var count:int = live.economy.lot(item)
	var stock:int = panel.wear.stock[str(item)]
	await shot('buy')
	await click(button(panel,'Buy now'))
	assert(price>0 and inv.gold==500-price and inv.count_of(item)==count)
	await click(button(panel,'Sell'))
	assert(not panel.buy)
	for i in panel.rows.item_count:
		if panel.rows.get_item_metadata(i)==Blocks.Id.DIAMOND_ORE:
			var pos := panel.rows.get_global_transform_with_canvas()*panel.rows.get_item_rect(i).get_center()
			for down in [true,false]:
				var e := InputEventMouseButton.new()
				e.position = pos
				e.button_index = MOUSE_BUTTON_LEFT
				e.pressed = down
				root.push_input(e,true)
			await process_frame
			await process_frame
			break
	assert(panel.selected==Blocks.Id.DIAMOND_ORE)
	var paid:int = live.economy.price(panel.wear,panel.selected,false)
	await shot('sell')
	var art:TextureRect=panel.card.get_children().filter(func(c): return c is TextureRect).front()
	print('CITY_ORE_PREVIEW ',art.size,' texture=',art.texture.get_size())
	assert(art.size==Vector2(124,124) and art.get_rect().end.y<242,'Ore obscures the trade details')
	assert(panel.card.get_children().any(func(c): return c is Label and c.text=='Royal Quartermaster' and c.get_rect().end.x<300),'Missing or overlapping quartermaster title')
	await click(button(panel,'Sell now'))
	assert(paid>0 and inv.gold==500-price+paid and not inv.has(Blocks.Id.DIAMOND_ORE))
	assert(inv.shops[key+ID].trust==2)
	print('CITY_EXCHANGE ',key+ID,' item=',item,' cost=',price,' ore paid=',paid,' balance=',inv.gold)
	await press(KEY_ESCAPE)
	await finish()
	await boot(true)
	inv = w._inventory
	assert(w.player.position.distance_to(at)<.1 and inv.shops[key+ID].trust==2 and inv.gold==500-price+paid)
	assert(inv.count_of(item)==count and not inv.has(Blocks.Id.DIAMOND_ORE) and inv.shops[key+ID].stock[str(item)]==stock-1)
	print('CITY_AUTOSAVE_OK ',key+ID)
	await refuse_remote(at,front)
	return await day_shops()

func refuse_remote(at:Vector3,front:Vector3):
	var inv:PlayerInventory = w._inventory
	var before := inv.gold
	var slots := inv.snapshot_slots()
	for wall in [false,true]:
		w.player.position = at
		await press(KEY_F)
		assert(paused)
		var panel:Market = live.get_child(-1)
		assert(panel.key==key+ID)
		if wall:
			await click(button(panel,'Sell'))
			assert(not panel.buy and panel.rows.item_count>0)
			var block := Vector3i((base+post+front).floor())
			for i in 2: w.edit_block(block.x,block.y+i,block.z,Blocks.Id.STONE)
		else:
			w.player.position += front*6
		await click(button(panel,'Sell now' if wall else 'Buy now'))
		assert(not paused and inv.gold==before and inv.snapshot_slots()==slots and inv.shops[key+ID].trust==2)
		assert('Quartermaster' not in live.interact(feet(),false))
		await press(KEY_F)
		assert(not paused or not live.get_child(-1) is Market or live.get_child(-1).key!=key+ID)
		if paused: await press(KEY_ESCAPE)
	print('CITY_REFUSAL_OK remote + wall ',key)

func button(panel:Market,label:String) -> Button:
	for b in panel.card.find_children('*','Button',false,false):
		if b.text==label: return b
	return null

func day_shops() -> bool:
	w._time = .5
	var smith := key+('city/smith0' if city else 'court/smith')
	var trader := key+('city/merchant0' if city else 'merchant')
	for id in [smith,trader]:
		var a:Dictionary = live.actors[id]
		for i in 900:
			live.resident(a,.05)
			if live.ShopShift.available(live,a): break
		assert(live.ShopShift.available(live,a))
	for id in [smith,trader]:
		var forge:bool = id==smith
		var start := Vector3(-15,0,17) if city else Vector3(14,0,16)
		var end := Vector3(-13.3,0,9.1) if city else Vector3(9.9,0,19)
		var yaw := 0.0 if city else PI/2
		if not forge:
			start = Vector3(0,0,-7) if city else Vector3(7,0,-34)
			end = Vector3(-2.6,0,-7) if city else Vector3(7,0,-43)
			yaw = PI/2 if city else 0.0
		w.player.position = base+start+Vector3.UP*.86
		w.player.velocity = Vector3.ZERO
		w.player.move_and_turn(1.0/60,Vector2.ZERO,2.0 if forge and not city else yaw,.21 if forge else .09)
		for i in 20: await physics_frame
		await shot('forge' if forge else 'market')
		if forge and city and not await walk(Vector3(-13.3,0,15),0): return false
		if forge and not city:
			if not await walk(Vector3(11,0,16),PI/2): return false
			if not await walk(Vector3(11,0,19),PI): return false
		if not await walk(end,yaw): return false
		var hint:String = live.interact(feet(),false)
		print('CITY_DAY ',id,' ',hint)
		if 'Trade with' not in hint: return false
		await press(KEY_F)
		if not paused or not live.get_child(-1) is Market or live.get_child(-1).key!=id: return false
		await press(KEY_ESCAPE)
	if not city:
		var door:Dictionary = live.homes[key].doors[0]
		w.player.position = base+door.point+Vector3(0,.86,1.1)
		var before:bool = door.manual
		await press(KEY_F)
		assert(not paused and door.manual!=before)
		print('CITY_DOOR_OK')
	return true
