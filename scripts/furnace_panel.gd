extends CanvasLayer
## A live workstation, not a pause menu: the world keeps the furnace clock.

signal closed

const PanelScale = preload("res://scripts/panel_scale.gd")
const PanelTheme = preload("res://scripts/panel_style.gd")
const GOLD := PanelTheme.GOLD
const IVORY := PanelTheme.IVORY
const SOFT := PanelTheme.SOFT

const Kiln = preload("res://scripts/kiln.gd")
const Audio = preload("res://scripts/play_audio.gd")

var recipes: Dictionary
var station_id: int
var station_name: String
var station: Array
var reach_timer := 0.0
var count := 1
var price: Label
var quantity: Label
var controls: Array[Button] = []

var live
var key: String
var inv: PlayerInventory
var ingredient: int
var fuel: int
var choices: Array[Button] = []
var feedback: Label
var result: Label
var icon: TextureRect
var action: Button
var progress: ProgressBar
var hearth: Control
var burning := false
var phase := 0.0
var card: Control

func open(host, station_key: String) -> void:
	live = host
	key = station_key
	inv = live.world._inventory
	recipes = Kiln.products(live,key)
	var fuels := Kiln.fuels(live,key)
	var job := Kiln.status(live,key)
	var wrong_station: bool = job.output != 0 and (recipes.get(job.input) != job.output or job.fuel not in fuels)
	if recipes.is_empty() or fuels.is_empty() or wrong_station:
		# HUD finishes switching input modes after open() returns.
		set_process(false)
		_dismiss.call_deferred()
		return
	station = live.decor.records[key]
	station_id = station[0]
	station_name = "Bloomery" if station_id == 637 else "Furnace"
	if station_id == 505:
		# Keep planks first so making charcoal won't default to burning spare logs.
		fuels = fuels.duplicate()
		fuels.erase(Blocks.Id.PLANKS)
		fuels.push_front(Blocks.Id.PLANKS)
	card = Control.new()
	progress = ProgressBar.new()
	hearth = Control.new()
	ingredient = inv.selected_id()
	if not recipes.has(ingredient) or not inv.has(ingredient):
		ingredient = recipes.keys()[0]
		for id in recipes:
			if inv.has(id):
				ingredient = id
				break
	fuel = fuels[0]
	for id in fuels:
		if inv.has(id,2 if ingredient == id else 1):
			fuel = id
			break
	layer = 85
	var veil := ColorRect.new()
	veil.color = PanelTheme.VEIL
	veil.mouse_force_pass_scroll_events = false
	add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(card)
	card.size = Vector2(880,510)
	card.mouse_force_pass_scroll_events = false
	get_viewport().size_changed.connect(_fit)
	_fit()
	PanelTheme.frame(card)
	PanelTheme.nav(card,"Esc   Close",closed.emit,730,124,"Close")
	_label(station_name,26,12,30,IVORY)
	var guide := "Ore to ingots   •   Iron to steel" if station_id == 637 else "Charcoal   •   Cooking   •   Glass & masonry"
	_label(guide,220,23,17,SOFT)
	_label("1   INGREDIENT",26,78,17,GOLD)
	_label("2   FUEL",288,78,17,GOLD)
	_column("Ingredient",26,recipes.keys())
	_column("Fuel",288,fuels)
	PanelTheme.strip(card,486,82,1,350,PanelTheme.LINE)
	PanelTheme.strip(card,506,78,348,224,PanelTheme.BAND)
	hearth.position = Vector2(600,80)
	hearth.size = Vector2(160,120)
	hearth.draw.connect(_draw_hearth)
	card.add_child(hearth)
	progress.position = Vector2(526,212)
	progress.show_percentage = false
	progress.max_value = 1.0
	progress.step = 0.0
	progress.add_theme_stylebox_override("background",PanelTheme.tile(PanelTheme.BASE,PanelTheme.LINE))
	progress.add_theme_stylebox_override("fill",PanelTheme.tile(Color("ee9442"),GOLD))
	card.add_child(progress)
	progress.size = Vector2(308,12)
	icon = TextureRect.new()
	icon.position = Vector2(526,236)
	icon.size = Vector2(58,58)
	icon.texture_filter = Control.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	card.add_child(icon)
	result = _label("",596,248,22,IVORY)
	price = _label("",506,308,17,IVORY)
	price.size.x = 348
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_batch_button("1",506,56,"One",_set_count.bind(1))
	_batch_button("−",570,52,"Minus",_step.bind(-1))
	quantity = _label("",622,347,21,GOLD)
	quantity.size.x = 98
	quantity.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_batch_button("+",720,52,"Plus",_step.bind(1))
	_batch_button("Max",780,74,"Max",_maximum)
	action = PanelTheme.nav(card,"",_activate,506,348,"Action")
	action.position.y = 390
	action.size.y = 46
	action.add_theme_font_size_override("font_size",19)
	PanelTheme.skin(action,true)
	action.add_theme_color_override("font_disabled_color",IVORY)
	feedback = _label("",26,466,17,SOFT)
	_refresh()

func _batch_button(text: String,x: int,width: int,tag: String,callback: Callable) -> void:
	var b := PanelTheme.nav(card,text,callback,x,width,tag)
	b.position.y = 342
	b.size.y = 40
	b.add_theme_font_size_override("font_size",19)
	controls.append(b)

func _maximum() -> void:
	_set_count(Kiln.max_batch(live,key,ingredient,fuel))

func _step(delta: int) -> void:
	_set_count(count + delta)

func _set_count(value: int) -> void:
	count = clampi(value,1,Kiln.MAX_BATCH)
	_refresh()

func _label(text: String,x: int,y: int,px: int,tint: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.position = Vector2(x,y)
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",tint)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(label)
	return label

func _column(tag: String,x: int,ids: Array) -> void:
	var row := floori(330.0/ids.size())
	for i in ids.size():
		var id: int = ids[i]
		var b := PanelTheme.nav(card,"",_select.bind(tag,id),x,248 if tag == "Ingredient" else 180,tag+str(id))
		var compact := tag == "Ingredient"
		b.position.y = 114+i*row
		b.size.y = row-7
		b.icon = get_parent().icon_for(id)
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width",32 if compact else 40)
		b.add_theme_constant_override("h_separation",9)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.set_meta("item",id)
		b.set_meta("ingredient",tag == "Ingredient")
		choices.append(b)

func _select(tag: String,id: int) -> void:
	if tag == "Ingredient": ingredient = id
	else: fuel = id
	Audio.emit(self,"ui.select")
	_set_count(1)

func _dismiss() -> void:
	if not is_queued_for_deletion(): closed.emit()

func _same_station() -> bool:
	return is_same(live.decor.records.get(key),station) and not station.is_empty() and station[0] == station_id

func _in_reach() -> bool:
	if live.decor is Node:
		var player = live.world.player
		if not is_instance_valid(player): return false
		return live.decor.target(player.get_node_or_null("Camera3D")) == key
	return true

func _activate() -> void:
	if not _same_station() or not _in_reach():
		_dismiss()
		return
	var claim: bool = Kiln.status(live,key).output != 0
	var collected := result.text
	var reason := Kiln.claim(live,key) if claim else Kiln.start(live,key,ingredient,fuel,count)
	if claim and reason.is_empty(): count = 1
	_refresh()
	if not reason.is_empty():
		Audio.emit(self,"ui.error")
		if claim or ingredient != fuel or inv.has(fuel,2) or inv.is_creative():
			feedback.text = reason
	elif claim:
		feedback.text = "Added %s to your inventory." % collected

func _process(dt: float) -> void:
	if is_queued_for_deletion(): return
	# Targeting scans nearby furnishings; always recheck on commit, not every frame.
	reach_timer -= dt
	if not _same_station() or (reach_timer <= 0.0 and not _in_reach()):
		_dismiss()
		return
	if reach_timer <= 0.0: reach_timer = 0.2
	if not burning: return
	var job := Kiln.status(live,key)
	if job.remaining <= 0:
		_refresh()
		return
	_update_time(job)
	phase += dt
	hearth.queue_redraw()

func _update_time(job: Dictionary) -> void:
	progress.value = 1.0-job.remaining/job.duration if job.duration > 0 else 0.0
	if burning: action.text = "Burning   •   %d s left" % ceili(job.remaining)

# A small pixel hearth: a cool stone surround, a bed of coals, then three
# nested bands of flame. Only this control redraws during the burn.
func _draw_hearth() -> void:
	hearth.draw_rect(Rect2(8,12,144,104),Color("0c171d"))
	for row in 5:
		for col in 5:
			if row > 0 and col > 0 and col < 4: continue
			var x := 12+col*28
			var y := 16+row*20
			hearth.draw_rect(Rect2(x,y,24,16),Color("526269") if (row+col)%2 else Color("455760"))
			hearth.draw_rect(Rect2(x,y,24,4),Color("7f8985"))
			if burning and row > 0:
				hearth.draw_rect(Rect2(x+(20 if col==0 else 0),y,4,16),Color("bc6941"))
	hearth.draw_rect(Rect2(0,112,160,8),Color("88918a"))
	for i in 9:
		var x := 44+i*8
		var y := 100-4*(i%2)
		hearth.draw_rect(Rect2(x,y,8,8),Color("b74525") if burning else Color("58413a"))
		if not burning: continue
		var height := 12-2*absi(i-4)+roundi(2*sin(phase*13+i*3)+1.5*sin(phase*21+i))
		for color in [Color("ee5320"),Color("ffad24"),Color("fff19a")]:
			if height>0: hearth.draw_rect(Rect2(x,104-height*4,8,height*4),color)
			height -= 4
	if burning:
		for i in 6:
			var rise := fposmod(phase*49+i*13,54)
			hearth.draw_rect(Rect2(48+i*12,94-int(rise),4,4),GOLD)

func _refresh() -> void:
	var job := Kiln.status(live,key)
	var loaded: bool = job.output != 0
	if loaded:
		ingredient = job.input
		fuel = job.fuel
		count = job.count
	for b in choices:
		var id: int = b.get_meta("item")
		var selected := id == (ingredient if b.get_meta("ingredient") else fuel)
		var owned := inv.count_of(id)
		b.text = "%s  ×%d" % [_item(id),owned]
		b.disabled = loaded
		PanelTheme.skin(b,selected)
		for mode in ["normal","hover","pressed","disabled"]:
			b.get_theme_stylebox(mode).content_margin_left = 10
			b.get_theme_stylebox(mode).content_margin_right = 8
		b.add_theme_color_override("font_disabled_color",GOLD if selected else SOFT)
		b.modulate = Color.WHITE if selected or (owned and not loaded) else Color("99acb2")
	var output: int = recipes[ingredient]
	icon.texture = get_parent().icon_for(output)
	result.text = Items.item_name(output).capitalize()
	if count > 1: result.text += " ×%d" % count
	var cost := Kiln.fuel_cost(ingredient,count)
	price.text = "%d %s  +  %d %s" % [count,Items.item_name(ingredient).capitalize(),cost,Items.item_name(fuel).capitalize()]
	quantity.text = "%d / %d" % [count,Kiln.MAX_BATCH]
	var limit := Kiln.max_batch(live,key,ingredient,fuel)
	for b in controls:
		b.disabled = loaded or (count <= 1 if b.name in [&"One",&"Minus"] else count >= limit)
	burning = job.remaining > 0
	hearth.queue_redraw()
	action.disabled = burning
	action.text = "Claim " + result.text if loaded else "Light %s   •   %d s" % [station_name.to_lower(),ceili(Kiln.duration(ingredient,count))]
	_update_time(job)
	if loaded:
		feedback.text = "You can leave while it burns. Return here to claim the result." if burning else "Ready! Claim your batch to make room for another."
		return
	feedback.text = "One fuel per item. Max uses what you have, up to 64 items."
	if station_id == 637:
		feedback.text = "One fuel smelts up to four ore. Steel needs one fuel per iron ingot."
	if inv.is_creative(): feedback.text = "Switch to Survival to use the %s." % station_name.to_lower()
	elif not inv.has(ingredient,count): feedback.text = "You need %d %s." % [count,_item(ingredient)]
	elif ingredient == fuel and not inv.has(fuel,count+cost): feedback.text = "You need %d logs: %d for charcoal and %d for fuel." % [count+cost,count,cost]
	elif not inv.has(fuel,cost): feedback.text = "You need %d %s for fuel." % [cost,_item(fuel)]

func _item(id: int) -> String:
	var title := Items.item_name(id).capitalize()
	if id in [Blocks.Id.IRON_ORE,Blocks.Id.GOLD_ORE,638]: return "Mined " + title
	if id in [307,308]: return "Loose " + title
	return title

func _fit() -> void:
	PanelScale.fit(card, get_viewport().get_visible_rect().size)