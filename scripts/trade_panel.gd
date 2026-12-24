extends CanvasLayer


const PanelScale = preload("res://scripts/panel_scale.gd")
const Issuers = preload('res://scripts/charter_issuers.gd')
const GOLD := Color("f4ce80")
const PAPER := Color("f1e9d7")
const MUTED := Color("aac2cc")
var live
var inv:PlayerInventory
var role:String
var key:String
var buy := true
var selected := -1
var quantity := 1
var card := Control.new()
var feedback := ""
var wear:Dictionary
var pad_nav := preload("res://scripts/pad_input.gd").PanelNavigation.new()
var max_lots := 64
var road_check:Callable
var keeper:Dictionary
var order_source:Dictionary
var viewing_orders := false
var active := false
var rows:ItemList
var finger := -1
var touch_start:Vector2
var scroll_start:float
var scrolled := false

func box(at:Vector2,size:Vector2,color:Color) -> void:
	var rect := ColorRect.new()
	rect.color = color
	rect.position = at
	rect.size = size
	card.add_child(rect)

func title(text:String,x:int,y:int,size:int,color:=PAPER) -> void:
	var label := Label.new()
	label.text = text
	label.position = Vector2(x,y)
	label.add_theme_color_override("font_color",color)
	label.add_theme_font_size_override("font_size",size)
	card.add_child(label)

func button(text:String,x:int,y:int,width:int,call:Callable,on:=false) -> Button:
	var b := Button.new()
	b.text = text
	b.position = Vector2(x,y)
	b.custom_minimum_size = Vector2(width,43)
	b.add_theme_font_size_override("font_size",18)
	for state in ["normal","hover","pressed","hover_pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = (Color("eac074") if on else Color("254154")) if state=="normal" else (Color("ffdd9a") if on else Color("376178"))
		style.set_corner_radius_all(5)
		b.add_theme_stylebox_override(state,style)
		b.add_theme_color_override("font_"+state+"_color",Color("152533") if on else PAPER)
	b.add_theme_color_override("font_color",Color("152533") if on else PAPER)
	b.add_theme_color_override("font_focus_color",Color("152533") if on else PAPER)
	b.pressed.connect(call)
	card.add_child(b)
	return b

func show_shop(host,a:Dictionary) -> void:
	if active: return
	if get_tree().paused or host.world.player.inventory_open or host.health<=0:
		card.free()
		queue_free()
		return
	active = true
	live = host
	inv = live.world._inventory
	role = a.kind
	key = a.key
	road_check = a.get("road_check",Callable())
	keeper = a
	order_source = Issuers.shop(a.get('issuer',a))
	layer = 85
	process_mode = Node.PROCESS_MODE_ALWAYS
	var veil := ColorRect.new()
	add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.color = Color(.02,.05,.08,.82)
	add_child(card)
	card.size = Vector2(940,622)
	card.pivot_offset = Vector2.ZERO
	get_viewport().size_changed.connect(fit)
	fit()
	live.world.player.inventory_open = true
	live.world.player.release_capture()
	live.world._cancel_world_input()
	get_tree().paused = true
	draw_shop()

func fit() -> void:
	PanelScale.fit(card, get_viewport().get_visible_rect().size)

func close() -> void:
	if not active: return
	active = false
	get_tree().paused = false
	live.world.player.inventory_open = false
	live.world.player.resume_capture()
	queue_free()

func _input(e:InputEvent) -> void:
	if not active: return
	if not buy and rows.visible and _list_touch(e):
		get_viewport().set_input_as_handled()
		return
	if e is InputEventJoypadButton or e is InputEventJoypadMotion:
		pad_nav.route(self,e)
		return
	if e is InputEventKey and e.pressed and e.keycode in [KEY_ESCAPE,Bindings.key("interact")]:
		get_viewport().set_input_as_handled()
		if not e.echo: close()

# ItemList selects on mouse-down. Wait for lift so a swipe doesn't rebuild
# the list underneath the finger or activate a neighbouring control.
func _list_touch(e:InputEvent) -> bool:
	if e is InputEventMouseButton and e.device==InputEvent.DEVICE_ID_EMULATION:
		return e.pressed and rows.get_global_rect().has_point(e.position)
	if e is InputEventScreenTouch:
		if e.pressed and rows.get_global_rect().has_point(e.position):
			if finger>=0: return true
			finger = e.index
			touch_start = e.position
			scroll_start = rows.get_v_scroll_bar().value
			scrolled = false
			return true
		if e.index==finger:
			finger = -1
			if not scrolled and not e.canceled and rows.get_global_rect().has_point(e.position):
				var index := rows.get_item_at_position(rows.get_global_transform_with_canvas().affine_inverse()*e.position,true)
				if index>=0: choose(rows.get_item_metadata(index),false)
			return true
	if e is InputEventScreenDrag and e.index==finger:
		if touch_start.distance_to(e.position)>6: scrolled = true
		if scrolled: rows.get_v_scroll_bar().value = scroll_start + (touch_start.y-e.position.y)/card.scale.y
		return true
	return false

func choose(id:int,mode:bool) -> void:
	if not active: return
	buy = mode
	selected = id
	feedback = ""
	quantity = 1
	draw_shop()

func adjust(delta:int) -> void:
	quantity = clampi(quantity+delta,1,max_lots)
	feedback = ""
	draw_shop()

func _trade_sound() -> void:
	var cue := "trade.buy" if buy else "trade.sell"
	preload("res://scripts/play_audio.gd").emit(self, cue if feedback.is_empty() else "ui.error")

func _near(a:Dictionary) -> bool:
	return a.kind==role and Issuers.near_actor(live,a)

func _orders() -> void:
	if not active: return
	viewing_orders = get_tree().paused and live.world.player.inventory_open and Issuers.in_reach(live,order_source)
	close()
	if viewing_orders: live.open_character(order_source)
	else: live.say('Return to the keeper during shop hours.')

func _reachable() -> bool:
	if not road_check.is_null(): return road_check.is_valid() and road_check.call()
	# Red Stag shifts share a ledger, not an actor key.
	if role=="innkeeper" and not keeper.has("node"):
		for a in live.actors.values():
			if a.has("stag") and a.village+"innkeeper"==key and _near(a): return true
		return false
	return is_same(live.actors.get(key),keeper) and _near(keeper)

func transact() -> void:
	if not active or selected<0 or max_lots<1: return
	# Selection signals are deferred during ItemList input. Never sell the previous row.
	var chosen := rows.get_selected_items()
	if chosen.is_empty() or rows.get_item_metadata(chosen[0])!=selected: return
	if not get_tree().paused or not live.world.player.inventory_open or live.health<=0 or not _reachable():
		close()
		live.say("Move closer to the keeper")
		return
	feedback = live.economy.trade(live,key,role,selected,buy,quantity)
	_trade_sound()
	if feedback.is_empty():
		feedback = "Purchase complete" if buy else "Sale complete"
	draw_shop()

func item_name(id:int) -> String:
	if id==0: return "Restore health"
	if id==307 or id==308: return PlayerInventory.item_name(id)+" (raw)"
	return PlayerInventory.item_name(id).capitalize()

func _row_text(id:int,count:int,lot:int,price:int) -> String:
	if buy:
		var suffix := " ×%d" % lot if lot>1 else ""
		return "  %s%s    ·    %d g" % [item_name(id),suffix,price]
	var pack := "  %s ×%d" % [item_name(id),count]
	var text := pack+"  ·  %d g" % price+(" / %d" % lot if lot>1 else " each")
	# Prioritize the full name and count. The detail pane always quotes the lot.
	if rows.get_theme_font("font").get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x>366:
		return pack
	return text

func _sale_counts() -> Dictionary:
	# Named and modified copies cannot be traded as ordinary stock.
	var available := {}
	for slot in inv.snapshot_slots():
		var id := int(slot.get("id",0))
		if PlayerInventory._plain_stack(slot,id):
			available[id] = available.get(id,0) + int(slot.count)
	return available

func draw_shop() -> void:
	var focus := get_viewport().gui_get_focus_owner()
	var previous:String = focus.text if focus is Button else ""
	for c in card.get_children():
		card.remove_child(c)
		c.queue_free()
	var econ = live.economy
	wear = econ.merchant(inv,key,role,live.world._day)
	box(Vector2.ZERO,card.size,Color("102332"))
	box(Vector2.ZERO,Vector2(940,4),GOLD)
	if keeper.has('quartermaster_yaw'):
		title('Royal Quartermaster',30,26,21)
	else:
		title(role.capitalize(),30,17,33)
	title("Trust %d    /    %d%% discount" % [wear.trust,mini(10,int(wear.trust)/3*5)],300,30,17,MUTED)
	title("%d gold" % inv.gold,670,22,24,GOLD)
	if not live.world.player.touch_mode: button("Esc   Close",797,17,117,close)
	var width := 218 if order_source.is_empty() else 142
	var buy_tab := button("Buy",28,82,width,choose.bind(-1,true),buy)
	var sell_tab := button("Sell",37+width,82,width,choose.bind(-1,false),not buy)
	if not order_source.is_empty():
		var orders := button('Orders',330,82,width,_orders)
		orders.name = 'Orders'
		sell_tab.focus_neighbor_right = sell_tab.get_path_to(orders)
		orders.focus_neighbor_left = orders.get_path_to(sell_tab)
	finger = -1
	rows = ItemList.new()
	rows.position = Vector2(28,142)
	rows.size = Vector2(444,408)
	rows.fixed_icon_size = Vector2i(36,36)
	rows.add_theme_font_size_override("font_size",18)
	rows.add_theme_constant_override("v_separation",10)
	rows.add_theme_color_override("font_color",PAPER)
	card.add_child(rows)
	buy_tab.focus_neighbor_right = buy_tab.get_path_to(sell_tab)
	sell_tab.focus_neighbor_left = sell_tab.get_path_to(buy_tab)
	if buy and selected<0: buy_tab.grab_focus()
	else: rows.grab_focus()
	if not buy:
		rows.focus_neighbor_top = rows.get_path_to(sell_tab)
	var goods:Array = econ.data.shops[role] if buy else econ.sale_ids(inv,role)
	var available := {} if buy else _sale_counts()
	if not buy and selected not in goods:
		selected = -1
		quantity = 1
	for value in goods:
		var id := int(value)
		var lot := int(econ.lot(id))
		var count := int(wear.stock[str(id)]) if buy else inv.count_of(id)
		var text := _row_text(id,count,lot,econ.price(wear,id,buy))
		var idx := rows.add_item(text,live.world.hud._tile_tex(id if id else 577))
		rows.set_item_metadata(idx,id)
		if count==0: rows.set_item_custom_fg_color(idx,Color("8495a2"))
		if selected<0: selected = id
		if id==selected: rows.select(idx)
	rows.item_selected.connect(func(i): choose.call_deferred(rows.get_item_metadata(i),buy))
	rows.ensure_current_is_visible.call_deferred()
	box(Vector2(495,82),Vector2(417,468),Color("1b3545"))
	if buy:
		title("Day %d    •    Restocks daily" % live.world._day,28,570,17,MUTED)
	else:
		rows.size.y = 366
		var y := 518
		if goods.is_empty():
			rows.hide()
			sell_tab.grab_focus()
			title("Who buys what?",30,211,24,GOLD)
			y = 262
		title("Blacksmith: all weapons and equipment",28,y,18,MUTED)
		title("Healer at the Apothecary: gems",28,y+31,18,MUTED)
		title("Merchant: crafts and dungeon loot",28,y+62,18,MUTED)
	title(feedback,514,568,19,GOLD)
	if selected < 0:
		title("Nothing to sell here",520,241,26,GOLD)
		title("This shop can’t buy what’s in your pack.",520,286,17,MUTED)
		title("Equipped and custom items stay with you.",520,314,16,MUTED)
		return
	var preview := TextureRect.new()
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.position = Vector2(641,104)
	preview.size = Vector2(124,124)
	preview.texture = live.world.hud._tile_tex(selected if selected else 577)
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	card.add_child(preview)
	var item := item_name(selected)
	var font := rows.get_theme_font("font")
	var px := 26
	while px>16 and font.get_string_size(item,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>366: px -= 1
	title(item,520,242,px,GOLD)
	var units := int(econ.lot(selected))
	var owned := inv.count_of(selected)
	max_lots = 64
	if buy:
		title("In stock   %d     /     In pack   %d" % [int(wear.stock[str(selected)])*units,owned],520,286,18,MUTED)
	else:
		var plain := int(available[selected])
		max_lots = mini(64,plain/units)
		quantity = clampi(quantity,1,maxi(1,max_lots))
		title("In pack   %d     /     Can sell   %d" % [owned,plain-plain%units],520,286,18,MUTED)
		if owned>plain: title("%d custom items protected" % (owned-plain),520,312,16,MUTED)
		if max_lots == 0:
			title("Bring %d to earn %d gold." % [units,econ.price(wear,selected,false)],520,358,21,GOLD)
			return
	title("Quantity",520,348,18)
	if selected!=0:
		var minus := button("−",647,340,52,adjust.bind(-1))
		var plus := button("+",831,340,52,adjust.bind(1))
		if not buy:
			minus.disabled = quantity==1
			plus.disabled = quantity==max_lots
			for b in [minus,plus]:
				if b.disabled: b.modulate.a = .55
		if previous=="−" and not minus.disabled: minus.grab_focus()
		if previous=="+" and not plus.disabled: plus.grab_focus()
	title(str(quantity*units),736,345,22)
	var amount:int = econ.price(wear,selected,buy)*quantity
	title(("You pay    " if buy else "You receive    ")+str(amount)+" gold",520,405,23)
	var deal := button("Buy now" if buy else "Sell now",519,474,368,transact,true)
	rows.focus_neighbor_right = rows.get_path_to(deal)
	deal.focus_neighbor_left = deal.get_path_to(rows)
