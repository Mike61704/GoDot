extends CanvasLayer
## Browsing never commits an exchange. The counter owns its reach test; the
## transaction rechecks it even while the world is paused.
const Style = preload('res://scripts/panel_style.gd')
const Issuers = preload('res://scripts/charter_issuers.gd')
const Scale = preload('res://scripts/panel_scale.gd')
const Notes = preload('res://scripts/craft_notes_core.gd')
const Audio = preload('res://scripts/play_audio.gd')
const Spells = preload('res://scripts/player_magic.gd').SPELLS
const Skills = preload('res://scripts/skill_paths.gd')
var pad_nav := preload('res://scripts/pad_input.gd').PanelNavigation.new()
var join_button: Button
var reset_button: Button
var refund_button: Button
var orders: Button
var order_source: Dictionary

var live
var inv: PlayerInventory
var reachable: Callable
var active := false
var hud_visible: bool
var prompt_visible: bool
var card := Control.new()
var balance: Label
var preview: TextureRect
var item_title: Label
var detail: Label
var count: Label
var feedback: Label
var deal: Button
var rows := {}
var selected: int
var key: String
var role: String
var page := 'Horses'
var tabs := {}
var stock := {}

static func start(host,title:String,check:Callable,first:int,merchant:='',profession:='hunter') -> void:
	var player = host.world.player
	if host.get_tree().paused or host.health<=0 or player.inventory_open or not player.captured(): return
	if not check.call(): return
	var panel := new()
	panel._open(host,title,check,first,merchant,profession)

func _open(host,title:String,check:Callable,first:int,merchant:String,profession:String) -> void:
	name = 'Merchant'
	process_mode = PROCESS_MODE_ALWAYS
	layer = 85
	live = host
	inv = live.world._inventory
	reachable = check
	key = merchant
	role = profession
	var player = live.world.player
	live.add_child(self)
	active = true
	hud_visible = live.hud.visible
	prompt_visible = live.label.visible
	live.hud.hide()
	live.label.hide()
	player.inventory_open = true
	player.release_capture()
	live.world._cancel_world_input()
	get_tree().paused = true
	var veil := ColorRect.new()
	veil.color = Style.VEIL
	add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(card)
	card.size = Vector2(960,580)
	get_viewport().size_changed.connect(_fit)
	_fit()
	Style.frame(card)
	_label(title,28,12,280 if role=='mage' else 460,44,28,Style.IVORY)
	balance = _label('',640,14,152,40,24,Style.GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
	_button('Close','Close',800,512,132,50,close)
	Style.strip(card,488,76,444,424,Style.BAND)
	Style.strip(card,488,76,444,3,Style.TRIM)
	preview = _icon(card,638,88,144)
	item_title = _label('',502,230,416,40,28,Style.GOLD,HORIZONTAL_ALIGNMENT_CENTER)
	detail = _label('',512,278,396,82,19,Style.IVORY,HORIZONTAL_ALIGNMENT_CENTER)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	count = _label('',500,374,420,36,18,Style.SOFT,HORIZONTAL_ALIGNMENT_CENTER)
	deal = _button('Deal','',510,424,400,58,transact)
	Style.skin(deal,true)
	feedback = _label('',28,514,758,46,19,Style.SOFT)
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if role=='mage':
		_tab('Spells','Books & staves',28,182)
		_tab('Armory','Gear',220,120)
		_tab('Sell','Sell',350,120)

		join_button = _button('Join','Join guild',544,512,242,50,_membership)
		order_source = Issuers.guild(live)
		orders = _button('Orders','Guild work',310,14,174,42,_orders)
		reset_button = _button('Retrain','Retrain',498,14,140,42,_toggle_reset)
		refund_button = _button('Refund','Refund',390,512,140,50,_refund)
		refund_button.hide()
		refund_button.focus_neighbor_top = ^'../Retrain'
		Style.skin(join_button,true)
		feedback.size.x = 502
		_membership_title()
		_page('Spells',first)
		return
	order_source = Issuers.stable(live) if key.is_empty() else Issuers.shop(live.actors[key])
	orders = _button('Orders','Orders',498,14,140,42,_orders)
	if key.is_empty():
		_label('HORSES  &  TACK',28,74,450,42,18,Style.GOLD)
	else:
		_tab('Horses','Stable',28,141)
		_tab('Hunting','Hunting',178,141)
		_tab('Sell','Sell',328,142)
		tabs.Sell.focus_neighbor_top = ^'../Orders'
	_page('Horses',first)
	if not key.is_empty():
		var greeting:String=live.speech.greet(live,'hunter',live.actors[key].node)
		if greeting!='': feedback.text='Hunter: '+greeting+'    •    '+feedback.text

func _membership_title() -> void:
	reset_button.visible = live.arcana.joined(live)
	orders.visible = reset_button.visible
	if orders.visible: tabs.Sell.focus_neighbor_top = ^'../Orders'
	if live.conjure.profile(live).joined:
		join_button.text = 'Grimoire' if live.world.player.touch_mode else Style.shortcut('grimoire','Grimoire')

func _orders() -> void:
	if not active: return
	if not get_tree().paused or not live.world.player.inventory_open or not Issuers.in_reach(live,order_source):
		close()
		live.say('Return to the Archmage as a guild member.' if role=='mage' else 'Return to the stable keeper.')
		return
	close(false)
	live.open_character(order_source)

func _cancel_reset() -> void:
	if not refund_button or not refund_button.visible: return
	refund_button.hide()
	reset_button.text = 'Retrain'
	reset_button.focus_neighbor_bottom = NodePath()
	feedback.size.x = 502

func _toggle_reset() -> void:
	if not _can_trade() or not live.arcana.joined(live): return
	if refund_button.visible:
		_select(selected)
		return
	reset_button.text = 'Cancel'
	refund_button.show()
	reset_button.focus_neighbor_bottom = ^'../Refund'
	feedback.size.x = 350
	feedback.text = 'Refund all spell ranks? You keep your spirit bond and XP.'
	feedback.add_theme_color_override('font_color',Style.GOLD)

func _refund() -> void:
	if not refund_button.visible or not _can_trade(): return
	_cancel_reset()
	reset_button.grab_focus()
	if live.arcana.retrain(live):
		feedback.text = 'Refunded · %d guild points available' % live.arcana.points(live)
	else:
		Audio.emit(live,'ui.error')
		feedback.text = 'No ranks to refund, or magic still active. Wait for cooldowns.'

func _membership() -> void:
	if not _can_trade(): return
	if live.conjure.profile(live).joined:
		close()
		live.open_grimoire()
	elif live.conjure.join(live):
		_membership_title()
		feedback.text = 'Spirit Knight learned · Spend guild points in the Grimoire'
		feedback.add_theme_color_override('font_color',Style.GOLD)

func _fit() -> void:
	Scale.fit(card,get_viewport().get_visible_rect().size)

func _restore() -> void:
	if not active: return
	active = false
	get_tree().paused = false
	live.hud.visible = hud_visible
	live.label.visible = prompt_visible
	live.world.player.inventory_open = false
	live.world.player.resume_capture()

func _exit_tree() -> void:
	_restore()

func close(leaving:=true) -> void:
	if leaving and active and role=='hunter' and live.actors.has(key):
		live.speech.farewell(live,'hunter',key,live.actors[key].node)
	_restore()
	hide()
	queue_free()

func _input(event: InputEvent) -> void:
	if not active: return
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		pad_nav.route(self,event)
		return
	if not event.is_pressed(): return
	if role=='mage' and event is InputEventKey and live.arcana.joined(live):
		if event.keycode==Bindings.key('grimoire'):
			get_viewport().set_input_as_handled()
			if not event.echo: _membership()
			return
		if event.keycode==Bindings.key('character'):
			get_viewport().set_input_as_handled()
			if not event.echo and _can_trade():
				close()
				live.open_character()
				live.get_node('CharacterSheet').change_tab('Conjuration')
			return
	if event.is_action_pressed('ui_cancel') or (event is InputEventKey and event.keycode in [KEY_ESCAPE,Bindings.key('interact')]):
		get_viewport().set_input_as_handled()
		if not event.is_echo(): close()

func _label(text:String,x:int,y:int,w:int,h:int,px:int,tint:Color,align:=HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = text
	label.position = Vector2(x,y)
	label.size = Vector2(w,h)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.horizontal_alignment = align
	label.add_theme_font_size_override('font_size',px)
	label.add_theme_color_override('font_color',tint)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(label)
	return label

func _button(tag:String,text:String,x:int,y:int,w:int,h:int,action:Callable) -> Button:
	var b := Button.new()
	b.name = tag
	b.text = text
	b.position = Vector2(x,y)
	b.size = Vector2(w,h)
	b.add_theme_font_size_override('font_size',20)
	Style.skin(b)
	var focus := Style.tile(Color.TRANSPARENT,Style.IVORY)
	focus.set_border_width_all(3)
	b.add_theme_stylebox_override('focus',focus)
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(action)
	card.add_child(b)
	return b

func _icon(parent:Control,x:int,y:int,px:int) -> TextureRect:
	var icon := TextureRect.new()
	icon.position = Vector2(x,y)
	icon.size = Vector2.ONE*px
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = Control.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(icon)
	return icon

# A haltered chestnut in profile. The horse is a living actor, not an item.
func _horse_icon() -> Texture2D:
	var art := [
		'     kk   k     ',
		'     kbkkkbk    ',
		'    khhhhbbkk   ',
		'   khbhhhbbkkk  ',
		'  khkwhhhbbkkk  ',
		' khbhhhggbbkkk  ',
		'khbhhggghhbbkkk ',
		'kccggghhhhbkkbk ',
		'kckgkbghhhbbkkk ',
		' kkk  gghhhbbkk ',
		'      kghhhbbkk ',
		'     kgggghhbbk ',
		'    kbhhggggggk ',
		'   kbbhhhhhbbbk ',
		'   kbbbbbbbbbbk ',
		'    kkkkkkkkkk  '
	]
	var palette := {'k':'241824','b':'7d3927','h':'bc6034','c':'e4ac77','g':'ffce68','w':'fff8dc'}
	var image := Image.create(16,16,false,Image.FORMAT_RGBA8)
	for y in art.size():
		for x in 16:
			var pixel: String = art[y][x]
			if pixel != ' ': image.set_pixel(x,y,Color(palette[pixel]))
	return ImageTexture.create_from_image(image)

func _tab(tag:String,text:String,x:int,w:int) -> void:
	var tab := _button(tag,text,x,69,w,44,_page.bind(tag,-1))
	# Without explicit neighbours, Right jumps diagonally to the wide first row.
	if not tabs.is_empty():
		var previous:Button = tabs.values().back()
		previous.focus_neighbor_right = previous.get_path_to(tab)
		tab.focus_neighbor_left = tab.get_path_to(previous)
	tabs[tag] = tab

func _page(tag:String,first:int) -> void:
	page = tag
	for name_key in tabs: Style.skin(tabs[name_key],name_key==tag)
	for row in rows.values():
		card.remove_child(row.button)
		row.button.queue_free()
	rows.clear()
	var ids: Array = live.castle_stable.ITEMS
	if page!='Horses':
		ids = live.economy.data.shops[role]
		if role=='mage': ids = ids.filter(func(value): return Spells.has(int(value)) == (tag!='Armory'))
		stock = live.economy.merchant(inv,key,role,live.world._day)
	if first<0: first = int(ids[0])
	var step := floori(382.0/ids.size())
	for i in ids.size():
		var id := int(ids[i])
		var b := _button('Item'+str(id),'',28,120+step*i,442,step-6,_select.bind(id))
		var side := mini(72,step-12)
		var picture := _icon(b,10,(step-6-side)/2,side)
		picture.texture = _horse_icon() if id==0 else live.world.hud._tile_tex(id)
		var lot := _lot(id)
		var display := _name(id)+(' ×%d' % lot if lot>1 else '')
		var left := _label(display,side+22,0,254,step-6,20,Style.IVORY)
		left.reparent(b,false)
		var price := _label('',336,0,86,step-6,19,Style.GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
		price.reparent(b,false)
		rows[id] = {'button':b,'picture':picture,'price':price}
		if i==0: b.focus_neighbor_top = b.get_path_to(tabs.get(page,orders))
		b.focus_neighbor_right = b.get_path_to(deal)
		b.focus_entered.connect(_select.bind(id))
	_select(first)
	rows[first].button.grab_focus()

func _name(id:int) -> String:
	return 'Tame horse' if id==0 else PlayerInventory.item_name(id).capitalize()

func _lot(id:int) -> int:
	return 1 if page=='Horses' else int(live.economy.data.goods[str(id)].lot)

func _price(id:int) -> int:
	if page!='Horses': return live.economy.price(stock,id,page!='Sell')
	return live.castle_stable.COST[live.castle_stable.ITEMS.find(id)]

func _select(id:int) -> void:
	_cancel_reset()
	selected = id
	preview.texture = rows[id].picture.texture
	item_title.text = _name(id)
	detail.text = 'Your horse will wait outside. Buy a saddle to ride it.' if id==0 else Notes.describe(id,live.world.player.touch_mode)
	feedback.text = 'Choose an item, then confirm the price.' if page=='Horses' else 'Hunting supplies · Restocked daily'
	if role=='mage':
		feedback.text = 'Join to learn magic · 3 starting guild points'
		if live.arcana.joined(live): feedback.text = '%d guild points · Learn spells in the Grimoire' % live.arcana.points(live)
		if page=='Sell': feedback.text = 'Sell casting items from your pack.'
		if Spells.has(id):
			var spell: Dictionary = Spells[id]
			detail.text += '\n%d mana per cast' % Skills.mana_cost(live,spell.cost)
		elif id==582:
			detail.text += '\n%d base damage' % preload('res://scripts/weapon_stats.gd').base_damage(id)
	feedback.add_theme_color_override('font_color',Style.SOFT)
	deal.focus_neighbor_left = deal.get_path_to(rows[id].button)
	_refresh()

func _refresh() -> void:
	balance.text = '%d gold' % inv.gold
	for id in rows:
		Style.skin(rows[id].button,id==selected)
		var empty := page not in ['Horses','Sell'] and int(stock.stock[str(id)])<=0
		rows[id].price.text = 'Sold out' if empty else '%d g' % _price(id)
		rows[id].picture.modulate = Color('92a2ac') if empty else Color.WHITE
	var lot := _lot(selected)
	deal.text = ('Sell' if page=='Sell' else 'Buy')+(' ×%d' % lot if lot>1 else '')+'   ·   %d gold' % _price(selected)
	count.text = 'Horses owned   %d' % live.state.get('steeds',{}).size() if selected==0 else 'In pack   %d' % inv.count_of(selected)
	if page!='Horses':
		var available := int(stock.stock[str(selected)])*lot
		count.text += '      In stock   %d' % available
		if available<=0 and page!='Sell': deal.text = 'Sold out   ·   Back tomorrow'

func _can_trade() -> bool:
	if not active: return false
	if not get_tree().paused or not live.world.player.inventory_open or live.health<=0 or not reachable.call():
		close()
		live.say('Move closer to the keeper')
		return false
	return true

func transact() -> void:
	if not rows.has(selected) or not _can_trade(): return
	_cancel_reset()
	var error: String
	var buy := page!='Sell'
	if page=='Horses': error = live.castle_stable._buy(live,live.castle_stable.ITEMS.find(selected),key)
	else: error = live.economy.trade(live,key,role,selected,buy,1)
	_refresh()
	if not error.is_empty():
		Audio.emit(live,'ui.error')
		feedback.text = error
		feedback.add_theme_color_override('font_color',Color('ffac90'))
		return
	Audio.emit(live,'trade.buy' if buy else 'trade.sell')
	feedback.text = ('Bought ' if buy else 'Sold ')+_name(selected)
	if selected==0: feedback.text = 'Your horse is outside. Equip a saddle.'
	feedback.add_theme_color_override('font_color',Style.GOLD)
