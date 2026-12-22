extends CanvasLayer

const PanelScale = preload("res://scripts/panel_scale.gd")
const P = preload('res://scripts/player_inventory.gd')
const PanelTheme = preload("res://scripts/panel_style.gd")
const GOLD := PanelTheme.GOLD
const IVORY := PanelTheme.IVORY
const SOFT := PanelTheme.SOFT
const LABELS := ['Head','Chest','Legs','Boots','Main hand','Off hand','Neck','Ring I','Ring II','Cloak','Belt']
const HINTS := ['+1 melee power','+3 maximum health','+10 mana, +1 spell, +2% ward','+1 bow power','+10 stamina, +3% resistance']
const Skills = preload('res://scripts/skill_paths.gd')
const PERKS := [['+1 melee power', '+1 bow power', '+1 spell power'], ['+6% physical resist', '+20% draw speed', 'Spells cost 5 less MP']]
var show_skills := false
var live
var inv:PlayerInventory
var card := Control.new()
var slot := 'weapon'
var feedback := ''
var portrait
var angle := -.35

func open(host) -> void:
	live = host
	inv = live.world._inventory
	layer = 85
	process_mode = Node.PROCESS_MODE_ALWAYS
	var veil := ColorRect.new()
	veil.color = PanelTheme.VEIL
	add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(card)
	card.size = Vector2(1060,630)
	get_viewport().size_changed.connect(fit)
	fit()
	live.hud.hide()
	live.label.hide()
	live.world.player.inventory_open = true
	live.world.player.release_capture()
	live.world._lmb_held = false
	get_tree().paused = true
	paint()
	card.get_node('Skills').grab_focus()

func fit() -> void:
	PanelScale.fit(card, get_viewport().get_visible_rect().size)

func close() -> void:
	get_tree().paused = false
	live.world.player.inventory_open = false
	live.world.player.resume_capture()
	queue_free()

func _input(e:InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.keycode in [KEY_ESCAPE,Bindings.key('character')]:
		get_viewport().set_input_as_handled()
		if not e.echo: close()

func box(x:int,y:int,w:int,h:int,c:String) -> void:
	var b := ColorRect.new()
	b.position = Vector2(x,y)
	b.size = Vector2(w,h)
	b.color = Color(c)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(b)

func label(s:String,x:int,y:int,px:=17,c:=IVORY) -> void:
	var l := Label.new()
	l.text = s
	l.position = Vector2(x,y)
	l.add_theme_font_size_override('font_size',px)
	l.add_theme_color_override('font_color',c)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(l)

func btn(s:String,x:int,y:int,w:int,action:Callable,on:=false) -> Button:
	var b := Button.new()
	b.text = s
	b.position = Vector2(x,y)
	b.size = Vector2(w,37)
	b.add_theme_font_size_override('font_size',16)
	PanelTheme.skin(b,on)
	b.pressed.connect(action)
	card.add_child(b)
	return b

func choose(which:String) -> void:
	slot = which
	feedback = ''
	paint()

func equip(id:int) -> void:
	if inv.wear(slot,id):
		live.mana = minf(live.mana,live.max_mana)
		live.save()
		feedback = 'Equipped '+Items.item_name(id) if id else 'Returned to pack'
	else: feedback = 'Make room in your pack'
	paint()

func spend(key:String) -> void:
	if live.allocate(key): feedback = key+' increased'
	paint()

func rotate_body(step:float) -> void:
	angle += step
	portrait.turn = angle

func paint() -> void:
	for child in card.get_children():
		card.remove_child(child)
		child.queue_free()
	box(0,0,1060,630,'bf9659')
	box(2,2,1056,626,'0e1e27')
	box(8,8,1044,67,'182f39')
	label('Character',28,18,31)
	label('LEVEL  %d     /     %d of %d XP' % [live.level,live.xp,live.threshold],253,29,18,GOLD)
	label('%d gold' % inv.gold,765,26,21,GOLD)
	btn('Esc   Close',909,22,121,close)
	var tab := btn('Equipment' if show_skills else 'Skills   •   %d' % Skills.available(live),580,17,158,toggle_skills,show_skills)
	tab.size.y = 48
	tab.name = 'Skills'
	if show_skills:
		paint_skills()
		return
	label('EQUIPMENT',28,90,16,GOLD)
	for i in P.SLOTS.size():
		var key:String = P.SLOTS[i]
		var id := int(inv.equipped.get(key,0))
		var y := 124+i*39
		var b := btn('',26,y,348,choose.bind(key),key==slot)
		b.name = 'Slot_'+key
		label(LABELS[i],37,y+7,15,SOFT)
		if id:
			var icon := TextureRect.new()
			icon.texture = Items.icon(id)
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.size = Vector2(30,30)
			icon.position = Vector2(128,y+3)
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			card.add_child(icon)
			label(Items.item_name(id),165,y+7,15,Color(P.TINT[P.tier(id)]))
			b.tooltip_text = P.TIERS[P.tier(id)]+'  /  '+Items.item_name(id)
		else: label('Empty',165,y+7,15,SOFT)
	box(391,96,245,316,'203842')
	portrait = preload('res://scripts/gear_portrait.gd').new()
	card.add_child(portrait)
	portrait.position = Vector2(396,96)
	portrait.turn = angle
	portrait.build(inv.equipped)
	btn('<',400,363,38,rotate_body.bind(-.7))
	btn('>',588,363,38,rotate_body.bind(.7))
	label('HP  %d / %d' % [live.health,live.max_health],397,425,16,Color('ffa38f'))
	label('MP  %d / %d' % [int(live.mana),live.max_mana],513,425,16,Color('8bcdf5'))
	label('Armor  %d      /      Ward  %d%%' % [live.armor_rating(),live.resist(true)],397,460,16)
	label('Physical resistance   %d%%' % live.resist(),397,491,16)
	label('Weapon power   %d' % live.attack_power(int(inv.equipped.get('weapon',0))),397,522,16)
	label('ATTRIBUTES',659,90,16,GOLD)
	label('%d points left' % live.points(),911,90,16,GOLD)
	var index := 0
	for key in live.stats:
		var y := 122+index*49
		label(key,659,y,17)
		label(HINTS[index],659,y+21,14,SOFT)
		label(str(live.stats[key]),937,y+6,18,GOLD)
		var add := btn('+',977,y,52,spend.bind(key))
		add.name = 'Add_'+key
		add.disabled = live.points()==0 or inv.is_creative()
		index += 1
	box(657,370,374,1,'466369')
	label('PACK   /   '+LABELS[P.SLOTS.find(slot)].to_upper(),659,382,15,GOLD)
	var old := int(inv.equipped.get(slot,0))
	if old:
		var take := btn('Remove',921,376,108,equip.bind(0))
		take.name = 'Remove'
		take.disabled = inv.is_creative()
	var list := ItemList.new()
	list.position = Vector2(658,419)
	list.size = Vector2(372,130)
	list.fixed_icon_size = Vector2i(29,29)
	list.add_theme_font_size_override('font_size',16)
	list.name = 'Pack'
	card.add_child(list)
	for id in Items.catalog_ids():
		if id==old or not inv.compatible(slot,id) or not inv.has(id): continue
		var tier := P.tier(id)
		var row := list.add_item('  '+Items.item_name(id)+'   /   '+P.TIERS[tier],Items.icon(id))
		list.set_item_custom_fg_color(row,Color(P.TINT[tier]))
		list.set_item_metadata(row,id)
	if list.item_count==0: list.add_item('No matching gear in pack',null,false)
	list.item_activated.connect(func(i):
		if not inv.is_creative() and list.get_item_metadata(i)!=null: equip.call_deferred(list.get_item_metadata(i)))
	box(26,566,1005,1,'466369')
	label('Survival only  /  switch out of Creative to edit' if inv.is_creative() else 'Select slot, then double-click pack item. Empty hotbar slot draws your weapon.',26,583,16,SOFT)
	label(feedback,740,581,17,GOLD)

func toggle_skills() -> void:
	show_skills = not show_skills
	feedback = ''
	paint()
	focus_skill('')

func focus_skill(preferred:String) -> void:
	if preferred != '':
		var target := card.get_node(preferred) as Button
		if target.disabled: target = card.get_node('Skills')
		target.grab_focus()
		return
	for b in card.get_children():
		if b is Button and not b.disabled and String(b.name).begins_with('Learn_'):
			b.grab_focus()
			return
	card.get_node('Skills').grab_focus()

func pick_skill(tier:int, path:String) -> void:
	if Skills.select(live, tier, path):
		paint()
		card.get_node('Skills').grab_focus()

func learn(key:String) -> void:
	if Skills.buy(live,key):
		paint()
		focus_skill('Learn_'+key)

func paint_skills() -> void:
	label('SKILL POINTS    %d' % Skills.available(live),28,86,23,GOLD)
	label('Survival only' if inv.is_creative() else 'Earn 1 per level. Purchases are permanent.',276,88,20)
	label('MOVEMENT',30,132,18,SOFT)
	label('MINING',542,132,18,SOFT)
	for branch in [['double_jump','stride'],['efficiency','fieldwork']]:
		var x := 28 if branch[0] == 'double_jump' else 540
		for key in branch:
			var y:int = 161 + 87 * branch.find(key)
			var spec:Dictionary = Skills.TALENTS[key]
			var n := Skills.rank(live,key)
			var b := btn('',x,y,492,learn.bind(key),n > 0)
			b.name = 'Learn_'+key
			b.size.y = 79
			b.disabled = not Skills.can_buy(live,key)
			label(spec.title,x+16,y+7,22)
			label(spec.hint,x+16,y+40,18,SOFT)
			label('Rank %d / %d' % [n,spec.limit],x+366,y+10,17,GOLD)
			var cost := '%d pt' % spec.cost if spec.cost == 1 else '%d pts' % spec.cost
			var action := ('Need ' if b.disabled else 'Buy  ') + cost
			if inv.is_creative(): action = 'Survival'
			if n == spec.limit: action = 'Learned'
			label(action,x+366,y+40,18,SOFT if b.disabled and n == 0 else GOLD)
	box(26,347,1005,1,'466369')
	label('FREE PATHS',28,360,20,GOLD)
	label('Choose one per level. Switch freely without spending points.',208,360,19)
	for i in Skills.PATHS.size():
		var path:String = Skills.PATHS[i]
		var x := 176 + i * 288
		for j in Skills.TIERS.size():
			var tier:int = Skills.TIERS[j]
			var y := 404 + j * 100
			var selected := Skills.choice(live,tier) == path
			var locked:bool = live.level < tier
			if i == 0:
				label('Level %d' % tier,32,y+13,22,GOLD)
				label('Locked' if locked else 'Choose one',32,y+47,17,SOFT)
			var b := btn('',x,y,278,pick_skill.bind(tier,path),selected)
			b.name = path + str(tier)
			b.size.y = 90
			b.disabled = locked or inv.is_creative() or selected
			label(path,x+18,y+10,22,GOLD if selected else IVORY)
			label(PERKS[j][i],x+18,y+47,19,SOFT)
			if selected: label('Active',x+188,y+13,17,GOLD)
