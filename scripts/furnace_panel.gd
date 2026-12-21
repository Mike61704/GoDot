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
const FUELS := [Blocks.Id.PLANKS,Blocks.Id.LOG,300,301]

var live
var key: String
var inv: PlayerInventory
var ingredient := Blocks.Id.LOG
var fuel := Blocks.Id.PLANKS
var choices: Array[Button] = []
var feedback: Label
var result: Label
var icon: TextureRect
var action: Button
var progress := ProgressBar.new()
var hearth := Control.new()
var burning := false
var phase := 0.0
var card := Control.new()

func open(host, station: String) -> void:
	live = host
	key = station
	inv = live.world._inventory
	ingredient = inv.selected_id()
	if not Kiln.PRODUCTS.has(ingredient) or not inv.has(ingredient):
		ingredient = Blocks.Id.LOG
		for id in Kiln.PRODUCTS:
			if inv.has(id):
				ingredient = id
				break
	for id in FUELS:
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
	card.size = Vector2(848,480)
	card.mouse_force_pass_scroll_events = false
	get_viewport().size_changed.connect(_fit)
	_fit()
	PanelTheme.frame(card)
	PanelTheme.nav(card,"Esc   Close",closed.emit,698,124,"Close")
	_label("Furnace",26,12,30,IVORY)
	_label("1   INGREDIENT",26,80,17,GOLD)
	_label("2   FUEL",246,80,17,GOLD)
	_column("Ingredient",26,Kiln.PRODUCTS.keys())
	_column("Fuel",246,FUELS)
	PanelTheme.strip(card,474,82,1,316,PanelTheme.LINE)
	PanelTheme.strip(card,494,84,328,238,PanelTheme.BAND)
	hearth.position = Vector2(578,96)
	hearth.size = Vector2(160,120)
	hearth.draw.connect(_draw_hearth)
	card.add_child(hearth)
	progress.position = Vector2(514,224)
	progress.show_percentage = false
	progress.max_value = 1.0
	progress.step = 0.0
	progress.add_theme_stylebox_override("background",PanelTheme.tile(PanelTheme.BASE,PanelTheme.LINE))
	progress.add_theme_stylebox_override("fill",PanelTheme.tile(Color("ee9442"),GOLD))
	card.add_child(progress)
	progress.size = Vector2(288,12)
	icon = TextureRect.new()
	icon.position = Vector2(514,244)
	icon.size = Vector2(58,58)
	icon.texture_filter = Control.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	card.add_child(icon)
	result = _label("",588,256,22,IVORY)
	action = PanelTheme.nav(card,"Light furnace",_activate,494,328,"Action")
	action.position.y = 346
	action.size.y = 50
	action.add_theme_font_size_override("font_size",19)
	PanelTheme.skin(action,true)
	action.add_theme_color_override("font_disabled_color",IVORY)
	feedback = _label("",26,435,17,SOFT)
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
	for i in ids.size():
		var id: int = ids[i]
		var b := PanelTheme.nav(card,"",_select.bind(tag,id),x,208,tag+str(id))
		var compact := tag == "Ingredient"
		b.position.y = 118+i*(41 if compact else 72)
		b.size.y = 36 if compact else 62
		b.icon = get_parent().icon_for(id)
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width",28 if compact else 42)
		b.add_theme_constant_override("h_separation",9)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.set_meta("item",id)
		b.set_meta("ingredient",tag == "Ingredient")
		choices.append(b)

func _select(tag: String,id: int) -> void:
	if tag == "Ingredient": ingredient = id
	else: fuel = id
	Audio.emit(self,"ui.select")
	_refresh()

func _activate() -> void:
	var claim: bool = Kiln.status(live,key).output != 0
	var reason := Kiln.claim(live,key) if claim else Kiln.start(live,key,ingredient,fuel)
	_refresh()
	if not reason.is_empty():
		Audio.emit(self,"ui.error")
		if claim or ingredient != fuel or inv.has(fuel,2) or inv.is_creative():
			feedback.text = reason
	elif claim:
		feedback.text = "Added 1 %s to your inventory." % result.text

func _process(dt: float) -> void:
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
	for b in choices:
		var id: int = b.get_meta("item")
		var selected := id == (ingredient if b.get_meta("ingredient") else fuel)
		var count := inv.count_of(id)
		b.text = "%s  ×%d" % [Items.item_name(id).capitalize(),count]
		b.disabled = loaded
		PanelTheme.skin(b,selected)
		for mode in ["normal","hover","pressed","disabled"]:
			b.get_theme_stylebox(mode).content_margin_left = 10
		b.add_theme_color_override("font_disabled_color",GOLD if selected else SOFT)
		b.modulate = Color.WHITE if selected or (count and not loaded) else Color("99acb2")
	var output: int = Kiln.PRODUCTS[ingredient]
	icon.texture = get_parent().icon_for(output)
	result.text = Items.item_name(output).capitalize()
	burning = job.remaining > 0
	hearth.queue_redraw()
	action.disabled = burning
	action.text = "Claim " + result.text if loaded else "Light furnace"
	_update_time(job)
	if loaded:
		feedback.text = "You can leave while it burns. Return here to claim the result." if burning else "Ready! Claim your batch to make room for another."
		return
	feedback.text = "Choose one ingredient and one fuel from your inventory."
	if inv.is_creative(): feedback.text = "Switch to Survival to use the furnace."
	elif not inv.has(ingredient): feedback.text = "You need 1 " + Items.item_name(ingredient).capitalize() + "."
	elif ingredient == fuel and not inv.has(fuel,2): feedback.text = "You need two logs: one for charcoal and one for fuel."
	elif not inv.has(fuel): feedback.text = "You need fuel. Choose a plank, an extra log, coal or charcoal."

func _fit() -> void:
	PanelScale.fit(card, get_viewport().get_visible_rect().size)
