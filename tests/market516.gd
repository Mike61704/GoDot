extends SceneTree

const Market = preload('res://scripts/trade_panel.gd')
var w: WorldRoot
var live
var inv: PlayerInventory
var panel: Market

func _initialize(): run.call_deferred()

func key(code:Key):
	for pressed in [true,false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = pressed
		root.push_input(e,true)

func click(at:Vector2):
	var motion := InputEventMouseMotion.new()
	motion.position = at
	root.push_input(motion,true)
	for pressed in [true,false]:
		var e := InputEventMouseButton.new()
		e.position = at
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		root.push_input(e,true)
	await process_frame
	await process_frame

func button(text:String) -> Button:
	for b in panel.card.find_children('*','Button',false,false):
		if b.text == text: return b
	return null

func pad(code:JoyButton,states:=[true,false]):
	for down in states:
		var e := InputEventJoypadButton.new()
		e.device = 1
		e.button_index = code
		e.pressed = down
		root.push_input(e,true)
	await process_frame
	await process_frame

func tap(at:Vector2):
	if not w.player.touch_mode:
		await click(at)
		return
	for down in [true,false]:
		var e := InputEventScreenTouch.new()
		e.position = root.get_final_transform()*at
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await process_frame
	await process_frame

func rows() -> ItemList:
	return panel.card.find_children('*','ItemList',false,false)[0]

func ids() -> Array:
	var result := []
	for i in rows().item_count: result.append(rows().get_item_metadata(i))
	return result

func swipe():
	var rect := rows().get_global_rect()
	var at := root.get_final_transform()*(rect.get_center()+Vector2.DOWN*rect.size.y*.35)
	var touch := InputEventScreenTouch.new()
	touch.position = at
	touch.pressed = true
	Input.parse_input_event(touch)
	Input.flush_buffered_events()
	await process_frame
	for i in 6:
		var drag := InputEventScreenDrag.new()
		drag.relative = Vector2.UP*rect.size.y*.1
		touch.position += drag.relative
		drag.position = touch.position
		Input.parse_input_event(drag)
		Input.flush_buffered_events()
		await process_frame
	touch.pressed = false
	Input.parse_input_event(touch)
	Input.flush_buffered_events()
	await process_frame
	print('MARKET_SWIPE ',rows().get_v_scroll_bar().value)
	assert(rows().get_v_scroll_bar().value>0 and panel.selected==ids()[0])
	var at_row := rows().get_item_at_position(rows().size*.5,true)
	assert(at_row>0)
	var id:int = ids()[at_row]
	await tap(rect.get_center())
	assert(panel.selected==id)

func visit(role:String):
	var a:Dictionary = live.actors['(0, 0)/'+role]
	for tick in 800:
		live.resident(a,.05)
		if a.has('shop_action'): break
	assert(live.ShopShift.available(live,a),role)
	var p:Vector3 = a.node.position+Vector3.BACK*1.4
	w.player.global_position = p+Vector3.UP*.85
	w.player.velocity = Vector3.ZERO
	var hint:String = live.interact(p,false)
	print('MARKET_HINT ',hint)
	if w.player.touch_mode: assert(hint.begins_with('Interact ') and not 'Shift+' in hint,hint)
	assert('Trade with '+role.capitalize() in hint,hint)
	key(Bindings.key('interact'))
	assert(paused and w.player.inventory_open)
	panel = live.get_child(-1)
	assert(panel.key==a.key and panel.buy)
	assert(ids()==live.economy.data.shops[role].map(func(code):return int(code)))
	await process_frame
	await tap(button('Sell').get_global_rect().get_center())
	assert(not panel.buy)

func capture(tag:String):
	if DisplayServer.get_name()=='headless': return
	await RenderingServer.frame_post_draw
	var path := 'user://market516_%s_%d.png'%[tag,root.size.x]
	assert(root.get_texture().get_image().save_png(path)==OK)
	print('MARKET_CAPTURE ',ProjectSettings.globalize_path(path))

func run():
	w = (load('res://scenes/world.tscn') as PackedScene).instantiate()
	w.world_seed = 1337
	w.save_root = 'user://market516_'+str(Time.get_ticks_usec())
	w.load_radius = 0
	root.add_child(w)
	current_scene = w
	w._time = .5
	live = w._living
	inv = w._inventory
	for frame in 180:
		await physics_frame
		if live.initialized and not live.actors.is_empty(): break
	w.player.global_position = Vector3(live.sites[Vector2i.ZERO].center)+Vector3(.5,1.85,.5)
	for frame in 50: await physics_frame

	inv._reset_slots()
	inv.add(582)
	await visit('blacksmith')
	await capture('smith')
	var font := rows().get_theme_font('font')
	var widest := 0.0
	var longest := 0
	for code in Items.catalog_ids():
		var width := font.get_string_size('  '+panel.item_name(code)+' ×2560',HORIZONTAL_ALIGNMENT_LEFT,-1,18).x
		if width>widest:
			widest = width
			longest = code
	assert(widest<=366)
	print('MARKET_LONGEST ',panel.item_name(longest),' ',widest)
	print('MARKET_ROWS ',ids())
	assert(ids()==[582] and panel.selected==582,'Expected only the Rune Blade in my pack')
	var price:int = live.economy.price(panel.wear,582,false)
	await click(button('Sell now').get_global_rect().get_center())
	print('MARKET_SALE ',panel.feedback,' ',inv.gold,' g / ',price)
	assert(inv.gold==price and price>0 and not inv.has(582))
	assert(panel.feedback=='Sale complete' and ids().is_empty() and panel.selected==-1)
	assert(not button('Sell now'))
	await capture('empty')
	key(KEY_ESCAPE)
	assert(not paused and w.player.captured() and not w.player.inventory_open)
	await process_frame
	inv.add(305,3)
	var slots := inv.snapshot_slots()
	slots[1] = {'id':305,'count':2,'rune':'keep'}
	inv.restore_slots(slots)
	await visit('healer')
	assert(ids()==[305] and not panel.wear.stock.has('305'))
	for i in 3: await click(button('+').get_global_rect().get_center())
	assert(panel.quantity==3,'Limit the sale to items in this pack')
	await tap(button('−').get_global_rect().get_center())
	var before := inv.gold
	price = live.economy.price(panel.wear,305,false)
	await click(button('Sell now').get_global_rect().get_center())
	assert(inv.gold==before+price*2 and inv.count_of(305)==3 and panel.quantity==1)
	await capture('healer')
	before = inv.gold
	inv.remove(305)
	await click(button('Sell now').get_global_rect().get_center())
	assert(inv.gold==before and panel.feedback=='Custom items are protected' and ids().is_empty())
	assert(inv.snapshot_slots()[1]==slots[1])
	await capture('refusal')
	key(KEY_ESCAPE)
	await process_frame
	inv._reset_slots()
	inv.add(Blocks.Id.DIAMOND_ORE)
	await visit('merchant')
	w.player.global_position += Vector3.RIGHT*12
	await click(button('Sell now').get_global_rect().get_center())
	assert(inv.gold==before and inv.has(Blocks.Id.DIAMOND_ORE) and not paused and w.player.captured())
	await process_frame
	# The dungeon reliquary gives diamond ore. Sell it and a hand-crafted lot.
	var recipe := Recipes.family_recipe(1273)
	inv.add(recipe.inputs[0].id,recipe.inputs[0].count)
	assert(Crafting.craft(inv,recipe)=='CRAFTED')
	await visit('merchant')
	var id := 1273
	var i := ids().find(id)
	assert(i>=0)
	await tap(rows().get_global_transform_with_canvas()*rows().get_item_rect(i).get_center())
	assert(panel.selected==id)
	price = live.economy.price(panel.wear,id,false)
	await capture('craft')
	await tap(button('Sell now').get_global_rect().get_center())
	assert(inv.gold==before+price and not inv.has(id) and panel.selected==Blocks.Id.DIAMOND_ORE)
	before = inv.gold
	price = live.economy.price(panel.wear,panel.selected,false)
	await capture('loot')
	await click(button('Sell now').get_global_rect().get_center())
	assert(inv.gold==before+price and not inv.has(Blocks.Id.DIAMOND_ORE))
	key(KEY_ESCAPE)
	await process_frame
	inv.add(1273,3)
	await visit('merchant')
	assert(panel.selected==1273 and not button('Sell now'))
	await capture('short')
	key(KEY_ESCAPE)
	await process_frame
	inv._reset_slots()
	for n in range(1200,1216): inv.add(n,8)
	await visit('merchant')
	if w.player.touch_mode:
		await swipe()
		await tap(button('Sell').get_global_rect().get_center())
	var target:int = ids()[-1]
	before = inv.gold
	for n in ids().size()-1: await pad(JOY_BUTTON_DPAD_DOWN)
	print('MARKET_PAD ',panel.selected,' / ',target,' focus=',root.gui_get_focus_owner(),' scroll=',rows().get_v_scroll_bar().value)
	assert(panel.selected==target and rows().get_v_scroll_bar().value>0)
	await capture('scroll')
	await pad(JOY_BUTTON_DPAD_RIGHT)
	assert(root.gui_get_focus_owner()==button('Sell now'))
	await pad(JOY_BUTTON_BACK,[true])
	assert(root.get_node('GraphicsBoot/PadInput/Guide').visible)
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_BACK,[false])
	assert(inv.gold==before and inv.count_of(target)==8)
	price = live.economy.price(panel.wear,target,false)
	await pad(JOY_BUTTON_A)
	assert(inv.gold==before+price and inv.count_of(target)==8-live.economy.lot(target))
	await pad(JOY_BUTTON_B)
	assert(not paused)
	var road := {'here':true,'checks':0}
	var check := func():
		road.checks += 1
		return road.here
	panel = Market.new()
	live.add_child(panel)
	panel.show_shop(live,{'kind':'merchant','key':'road_market','road_check':check})
	await process_frame
	await pad(JOY_BUTTON_DPAD_RIGHT)
	await pad(JOY_BUTTON_A)
	assert(not panel.buy)
	before = inv.gold
	await click(button('Sell now').get_global_rect().get_center())
	assert(road.checks==1 and inv.gold>before and paused)
	before = inv.gold
	road.here = false
	await click(button('Sell now').get_global_rect().get_center())
	assert(road.checks==2 and inv.gold==before and not paused)
	print('MARKET_ROAD_OK')
	await create_timer(.7).timeout
	print('MARKET516_OK touch=',w.player.touch_mode,' size=',root.size)
	quit()
