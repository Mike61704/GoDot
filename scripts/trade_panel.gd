extends CanvasLayer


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
	b.pressed.connect(call)
	card.add_child(b)
	return b

func show_shop(host,a:Dictionary) -> void:
	live = host
	inv = live.world._inventory
	role = a.kind
	key = a.key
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
	live.world._lmb_held = false
	get_tree().paused = true
	draw_shop()

func fit() -> void:
	var viewport := get_viewport().get_visible_rect().size
	var factor := minf(1.25,minf(viewport.x/980,viewport.y/660))
	card.scale = Vector2.ONE*factor
	card.position = (viewport-card.size*factor)*.5

func close() -> void:
	get_tree().paused = false
	live.world.player.inventory_open = false
	live.world.player.resume_capture()
	queue_free()

func _input(e:InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.keycode in [KEY_ESCAPE,Bindings.key("interact")]:
		get_viewport().set_input_as_handled()
		if not e.echo: close()

func choose(id:int,mode:bool) -> void:
	buy = mode
	selected = id
	feedback = ""
	quantity = 1
	draw_shop()

func adjust(delta:int) -> void:
	quantity = clampi(quantity+delta,1,64)
	feedback = ""
	draw_shop()

func _trade_sound() -> void:
	var cue := "trade.buy" if buy else "trade.sell"
	preload("res://scripts/play_audio.gd").emit(self, cue if feedback.is_empty() else "ui.error")

func transact() -> void:
	feedback = live.economy.trade(live,key,role,selected,buy,quantity)
	_trade_sound()
	if feedback.is_empty():
		feedback = "Purchase complete" if buy else "Sale complete"
	draw_shop()

func item_name(id:int) -> String:
	if id==0: return "Restore health"
	if id==307 or id==308: return PlayerInventory.item_name(id)+" (raw)"
	return PlayerInventory.item_name(id).capitalize()

func draw_shop() -> void:
	for c in card.get_children():
		card.remove_child(c)
		c.queue_free()
	var econ = live.economy
	wear = econ.merchant(inv,key,role,live.world._day)
	box(Vector2.ZERO,card.size,Color("102332"))
	box(Vector2.ZERO,Vector2(940,4),GOLD)
	title(role.capitalize(),30,17,33)
	title("Trust %d    /    %d%% discount" % [wear.trust,mini(10,int(wear.trust)/3*5)],300,30,17,MUTED)
	title("%d gold" % inv.gold,670,22,24,GOLD)
	button("Esc   Close",797,17,117,close)
	button("Buy",28,82,218,choose.bind(-1,true),buy)
	button("Sell",255,82,217,choose.bind(-1,false),not buy)
	var rows := ItemList.new()
	rows.position = Vector2(28,142)
	rows.size = Vector2(444,408)
	rows.fixed_icon_size = Vector2i(36,36)
	rows.add_theme_font_size_override("font_size",18)
	rows.add_theme_constant_override("v_separation",10)
	rows.add_theme_color_override("font_color",PAPER)
	card.add_child(rows)
	for value in econ.data.shops[role]:
		var id := int(value)
		if not buy and id==0: continue
		var lot := int(econ.data.goods[str(id)].lot)
		var suffix := " ×%d" % lot if lot>1 else ""
		var count := int(wear.stock[str(id)]) if buy else inv.count_of(id)
		var idx := rows.add_item("  %s%s    ·    %d g" % [item_name(id),suffix,econ.price(wear,id,buy)],live.world.hud._tile_tex(id if id else 577))
		rows.set_item_metadata(idx,id)
		if count==0: rows.set_item_custom_fg_color(idx,Color("8495a2"))
		if selected<0: selected = id
		if id==selected: rows.select(idx)
	rows.item_selected.connect(func(i): choose.call_deferred(rows.get_item_metadata(i),buy))
	rows.ensure_current_is_visible.call_deferred()
	box(Vector2(495,82),Vector2(417,468),Color("1b3545"))
	var preview := TextureRect.new()
	preview.texture = live.world.hud._tile_tex(selected if selected else 577)
	preview.position = Vector2(641,104)
	preview.size = Vector2(124,124)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	card.add_child(preview)
	title(item_name(selected),520,242,26,GOLD)
	var units := int(econ.data.goods[str(selected)].lot)
	title("In stock   %d     /     In pack   %d" % [int(wear.stock[str(selected)])*units,inv.count_of(selected)],520,286,18,MUTED)
	title("Quantity",520,348,18)
	if selected!=0:
		button("−",647,340,52,adjust.bind(-1))
		button("+",831,340,52,adjust.bind(1))
	title(str(quantity*units),736,345,22)
	var amount:int = econ.price(wear,selected,buy)*quantity
	title(("You pay    " if buy else "You receive    ")+str(amount)+" gold",520,405,23)
	button("Buy now" if buy else "Sell now",519,474,368,transact,true)
	title("Day %d    •    Restocks daily" % live.world._day,28,570,17,MUTED)
	title(feedback,514,568,19,GOLD)
