extends CanvasLayer

const Grimoire = preload('res://scripts/grimoire.gd')
const PanelScale = preload("res://scripts/panel_scale.gd")
const P = preload('res://scripts/player_inventory.gd')
const PanelTheme = preload("res://scripts/panel_style.gd")
const GOLD := PanelTheme.GOLD
const IVORY := PanelTheme.IVORY
const SOFT := PanelTheme.SOFT
const LABELS := ['Head','Chest','Legs','Boots','Main hand','Off hand','Neck','Ring I','Ring II','Cloak','Belt']
const LevelCurve = preload('res://scripts/progression.gd')

static func stat_hint(index:int, raw:int) -> String:
	var rank := LevelCurve.effective(raw)
	return ['+%d melee power'%rank, '+%d maximum health'%(3*rank),
		'+%d mana, +%d spell, +%d%% ward'%[10*rank,mini(raw,10),2*rank],
		'+%d bow power'%rank, '+%d stamina, +%d%% resist'%[10*rank,3*rank]][index]

static func stat_title(key:String, raw:int) -> String:
	if raw >= LevelCurve.ATTRIBUTE_LIMIT: return key + '  ·  Max'
	var next := raw+1
	while next < LevelCurve.ATTRIBUTE_LIMIT and LevelCurve.effective(next) == LevelCurve.effective(raw):
		next += 1
	return key + ('  ·  Next rank in %d'%(next-raw) if next > raw+1 else '')
const Art = preload('res://scripts/party_sheet_art.gd')
const Skills = preload('res://scripts/skill_paths.gd')
const PERKS := [['+1 melee power', '+1 bow power', '+1 spell power'], ['+6% physical resist', '+20% draw speed', 'Spells cost 5 less MP']]
const SPIRIT_HINTS := {
	'Spirit Knight':'A swordsman for close melee combat.',
	'Spectral Beast':'A swift hunter with a rapid bite.',
	'Ghost Monster':'A ranged attacker with a long reach.'
}
const TABS := ['Equipment','Skills','Companions','Conjuration']
var journal = preload('res://scripts/writ_page.gd').new()
var talent_page := 0
var pad_nav := preload('res://scripts/pad_input.gd').PanelNavigation.new()
var page := 'Equipment'
var live
var inv:PlayerInventory
var card := Control.new()
var slot := 'weapon'
var feedback := ''
var portrait
var angle := -.35

func open(host,issuer:Dictionary={}) -> void:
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
	# Shield release during a pause cannot reach the combat physics loop.
	if 'guarding' in live: live.guarding = false
	get_tree().paused = true
	if not issuer.is_empty():
		page='Journal'
		journal.begin(self,issuer)
	paint()
	if page=='Journal': journal.focus(self)
	else: card.get_node('Skills').grab_focus()

func fit() -> void:
	PanelScale.fit(card, get_viewport().get_visible_rect().size)

func close() -> void:
	journal.silence()
	get_tree().paused = false
	live.world.player.inventory_open = false
	live.world.player.resume_capture()
	queue_free()

func _input(e:InputEvent) -> void:
	if e is InputEventJoypadButton or e is InputEventJoypadMotion:
		pad_nav.route(self,e)
	elif e is InputEventKey and e.pressed and live.get('arcana') != null and e.keycode == Bindings.key('grimoire'):
		get_viewport().set_input_as_handled()
		if not e.echo: Grimoire.from_character(self)
	elif e is InputEventKey and e.pressed and e.keycode in [KEY_ESCAPE,Bindings.key('character')]:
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
	focus_button('Slot_'+slot)

func equip(id:int) -> void:
	if inv.wear(slot,id):
		live.mana = minf(live.mana,live.max_mana)
		live.save()
		feedback = 'Equipped '+Items.item_name(id) if id else 'Returned to pack'
	else: feedback = 'Make room in your pack'
	paint()
	focus_button('Draw' if card.has_node('Draw') else 'Slot_'+slot)

func draw_weapon() -> void:
	if inv.draw_equipped(): feedback='Drew '+Items.item_name(inv.active_item())
	else: feedback='Free a pack slot to draw your weapon.'
	paint()
	focus_button('Slot_weapon')

func spend(key:String) -> void:
	if live.allocate(key): feedback = key+' increased'
	paint()
	focus_button('Add_'+key)

func rotate_body(step:float) -> void:
	angle += step
	portrait.turn = angle

func paint() -> void:
	if page!='Journal': journal.silence()
	for child in card.get_children():
		card.remove_child(child)
		child.queue_free()
	box(0,0,1060,630,'bf9659')
	box(2,2,1056,626,'0e1e27')
	box(8,8,1044,69,'182f39')
	var book := live.get('arcana') != null
	var has_journal := live.get('writs') != null
	var step := 143 if has_journal and book else (172 if book or has_journal else 215)
	for index in TABS.size():
		var key:String = TABS[index]
		var title := 'Skills   •   %d' % Skills.available(live) if key == 'Skills' else key
		var tab := btn(title,17+index*step,15,step-8,change_tab.bind(key),key==page)
		tab.name = key
		tab.size.y = 55
		tab.add_theme_font_size_override('font_size',18 if has_journal else (21 if book else 23))
		if page == key: box(int(tab.position.x)+4,66,step-16,4,'ebc582')
	if book:
		var hint := PanelTheme.shortcut('grimoire','Grimoire')
		var title := 'Grimoire' if live.world.player.get('touch_mode') or hint.length()>14 else hint
		var link := btn(title,17+TABS.size()*step,15,step-8,Grimoire.from_character.bind(self),true)
		link.tooltip_text = hint
		link.name = 'Grimoire'
		link.size.y = 55
		link.add_theme_font_size_override('font_size',17 if has_journal else 21)
	if has_journal:
		var active:int=live.writs.active(live).size()
		var title:='Journal  •  %d'%active if active else 'Journal'
		var tab := btn(title,17+(TABS.size()+int(book))*step,15,step-8,change_tab.bind('Journal'),true)
		tab.name='Journal'
		tab.size.y=55
		tab.add_theme_font_size_override('font_size',18 if active else 20)
		if page=='Journal': box(int(tab.position.x)+4,66,step-16,4,'ebc582')
	# The global touch Back action already occupies this corner at 577x360.
	if not (live.world is Node and live.world.has_node('TouchControls')):
		var exit := btn('Esc   Close',887,15,154,close)
		exit.size.y = 55
		exit.add_theme_font_size_override('font_size',21)
		exit.name = 'Close'
	match page:
		'Journal': journal.paint(self)
		'Skills': paint_skills()
		'Companions': paint_companions()
		'Conjuration': paint_conjuration()
		_: paint_equipment()

# The axe hits harder but the sword recovers faster. Show both values before
# taking a writ and when deciding what to carry into a fight.
static func swing_rate(id:int) -> String:
	var frames:Vector3i=ArmSwing.WEAPONS[ArmSwing.STYLES[id]]
	return '%.1f/s'%(60.0/(frames.y+frames.z))

static func prize_stats(id:int,full:=false) -> String:
	var armor:Dictionary=Items.prop(id,'armor',{})
	var saving:int=Items.prop(id,'mana_saving',0)
	var cost:='  -%d MP'%saving if saving else ''
	if full and saving: cost+=' per cast while equipped'
	if armor: return '%d armor  +%d%% ward'%[armor.points,Items.prop(id,'ward',0)]+cost
	var weapon:Dictionary=Items.prop(id,'weapon')
	if saving and not full: return '%d dmg  %s'%[weapon.damage,swing_rate(id)]+cost
	var kind:String=weapon.get('title',weapon.type.capitalize())
	return '%s  %d dmg  ·  %s'%[kind,weapon.damage,swing_rate(id)]+cost

func paint_equipment() -> void:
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
			if Items.royal(id): b.tooltip_text += '\n'+prize_stats(id,true)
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
	var weapon:=int(inv.equipped.get('weapon',0))
	var power:='Weapon power   %d' % live.attack_power(weapon)
	if Items.royal(weapon): power+='   ·   '+swing_rate(weapon)
	label(power,397,522,16)
	label('ATTRIBUTES',659,90,16,GOLD)
	label('%d points left' % live.points(),911,90,16,GOLD)
	var index := 0
	for key in live.stats:
		var y := 122+index*49
		label(stat_title(key,live.stats[key]),659,y,17)
		label(stat_hint(index,live.stats[key]),659,y+21,14,SOFT)
		label(str(live.stats[key]),937,y+6,18,GOLD)
		var add := btn('+',977,y,52,spend.bind(key))
		add.name = 'Add_'+key
		add.disabled = live.points()==0 or inv.is_creative() or live.stats[key]>=LevelCurve.ATTRIBUTE_LIMIT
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
		var detail:String=prize_stats(id) if Items.royal(id) else P.TIERS[tier]
		var row := list.add_item('  '+Items.item_name(id)+'   /   '+detail,Items.icon(id))
		list.set_item_custom_fg_color(row,Color(P.TINT[tier]))
		list.set_item_metadata(row,id)
	if list.item_count==0: list.add_item('No matching gear in pack',null,false)
	list.item_activated.connect(func(i):
		if not inv.is_creative() and list.get_item_metadata(i)!=null: equip.call_deferred(list.get_item_metadata(i)))
	box(26,566,1005,1,'466369')
	label('Level %d    /    %d of %d XP    /    %d gold' % [live.level,live.xp,live.threshold,inv.gold],26,581,18,GOLD)
	var hint := 'Pick a slot, then double-click a pack item.'
	if live.world.player.get('touch_mode'): hint = 'Pick a slot, then double-tap a pack item.'
	if inv.is_creative(): hint = 'Switch out of Creative to edit.'
	label(feedback if feedback else hint,510,571,17,GOLD if feedback else IVORY)
	var advice:='An empty hotbar slot draws your weapon.'
	if slot=='shield' and not inv.is_creative():
		advice='Hold %s to guard with a shield. Face the attack.'%OS.get_keycode_string(Bindings.key('guard'))
	elif weapon and inv.selected_id()==0 and not inv.is_creative():
		advice='Drawn on slot %d • %s'%[inv.selected_index()+1,Items.item_name(weapon)]
	if slot=='weapon' and weapon!=0 and inv.selected_id()!=0 and not inv.is_creative():
		var draw_button:=btn('Draw',912,573,117,draw_weapon)
		draw_button.name='Draw'
		draw_button.size.y=46
		advice='Draw selects an empty hotbar slot.'
		if inv.first_empty_slot()<0:
			advice='Draw stows slot %d in your pack.'%(inv.selected_index()+1)
			if not inv.snapshot_slots().has({}): advice='Pack full. Clear a slot to draw.'
	label(advice,510,594,16,SOFT)

func change_tab(key:String) -> void:
	# Re-enter ordinary Journal on the tracked writ, not a page browsed earlier.
	# Issuer sessions retain their filters, receipt and audience.
	var reopen:bool=key=='Journal' and page!=key and journal.source.is_empty()
	# Keep the original Skills toggle and Enter-to-learn flow.
	talent_page = 0
	page = 'Equipment' if key == 'Skills' and key == page else key
	feedback = ''
	if reopen:
		journal.history=-1
		journal.turn(self,'')
		return
	paint()
	if page == 'Skills': focus_skill('')
	elif page == 'Journal': journal.focus(self)
	else: card.get_node(key).grab_focus()

func profile(service:String) -> Dictionary:
	var source = live.get(service)
	if source is Object and source.has_method('profile'):
		var data = source.profile(live)
		if data is Dictionary: return data
	return {}

func banner(x:int,kind:int,title:String,tag:String) -> void:
	box(x-1,91,498,522,'426067')
	box(x,92,496,520,'172e39')
	var art := Art.new(kind)
	art.position = Vector2(x,92)
	art.clip_contents = true
	card.add_child(art)
	box(x,254,496,3,'bc975f')
	label(title,x+21,267,29,GOLD)
	label(tag,x+342,273,21,SOFT)

func gauge(x:int,y:int,value:float,total:float,tint:String) -> void:
	box(x,y,452,10,'0a1a24')
	if total > 0: box(x,y,roundi(452*clampf(value/total,0,1)),10,tint)

func progress(x:int,data:Dictionary) -> void:
	label('Level %d' % data.level,x+22,315,22)
	if data.threshold > 0:
		label('%d / %d XP' % [data.xp,data.threshold],x+255,315,22)
		gauge(x+22,353,data.xp,data.threshold,'e0ad59')
	else:
		label('Max level',x+255,315,22,GOLD)
		gauge(x+22,353,1,1,'e0ad59')

var selected_horse := ''

func next_horse(key:String) -> void:
	selected_horse = key
	paint()
	focus_button('NextHorse')

func order_horse(order:String,key:String) -> void:
	var accepted:bool = live.horse_ride.command(live,order,key)
	preload('res://scripts/play_audio.gd').emit(self,'ui.select' if accepted else 'ui.error')
	paint()
	focus_button('Horse_'+order)

func paint_companions() -> void:
	var horse:Dictionary = profile('horse_ride') if selected_horse.is_empty() else live.horse_ride.profile(live,selected_horse)
	var wolf := profile('wolf_friend')
	var touch:bool = live.world.player.get('touch_mode') == true
	var interact := 'Interact' if touch else OS.get_keycode_string(Bindings.key('interact'))
	var use := 'Use' if touch else 'RMB'
	banner(22,0,horse.get('name','Find a mount'),'' if horse.get('count',0)>1 else 'HORSE')
	banner(542,1,wolf.get('name','Tame a wolf'),'WOLF')
	if horse.is_empty():
		label('Castle Stable',44,335,26)
		label('Buy a tame horse or pick up a lasso.',44,379,22,SOFT)
		label('In the wild',44,451,26)
		label('Equip the lasso. Aim at a wild horse.',44,493,22,SOFT)
		label('%s   Lasso, then pull twice on green.' % use,44,530,21,SOFT)
	else:
		if horse.get('count',0)>1:
			var cycle := btn('Next   %d / %d  ›' % [horse.number,horse.count],320,263,176,next_horse.bind(horse.next))
			cycle.name = 'NextHorse'
			cycle.size.y = 47
			cycle.add_theme_font_size_override('font_size',21)
		progress(22,horse)
		label('Speed',44,374,20,SOFT)
		label('Jump height',299,374,20,SOFT)
		label('%.2f blocks/s' % horse.speed,44,400,25)
		label('%.2f blocks' % horse.jump,299,400,25)
		var ridden:bool = horse.get('ridden',false)
		var following:bool = horse.get('follow',false)
		var status := 'Following' if following else 'Waiting'
		if horse.tied: status = 'Tied'
		elif ridden: status = 'Mounted'
		elif horse.has('distance'): status += '  ·  %d blocks' % horse.distance
		label('Saddled' if horse.saddled else 'No saddle',44,445,22,GOLD)
		label(status,220,445,22,GOLD)
		for i in 2:
			var order:String = ['Follow','Wait'][i]
			var active:bool = not horse.tied and following==(i==0)
			var x := 44+i*232
			var choice := btn(order,x,485,220,order_horse.bind(order,horse.get('key','')),active)
			choice.name = 'Horse_'+order
			choice.size.y = 58
			choice.add_theme_font_size_override('font_size',23)
			choice.disabled = horse.tied or ridden or not live.horse_ride.has_method('command')
			if active: box(x+9,539,202,4,'ebc582')
		var action := interact + '   Ride'
		if ridden: action = interact + '   Dismount to give orders.'
		elif horse.tied: action = use + '   Use a lasso on the post to untie.'
		elif not horse.saddled: action = use + '   Fit a saddle.'
		label(action,44,558,21,SOFT)
	if wolf.is_empty():
		label('Wild wolves',564,335,26)
		label('Hold a Bone and aim at a wild wolf.',564,379,22,SOFT)
		label('%s   Offer the Bone to tame it.' % use,564,416,22,SOFT)
		label('Training',564,488,26)
		label('Spend wolf points here as it levels up.',564,530,22,SOFT)
		return
	progress(542,wolf)
	label('HP   %d / %d' % [wolf.hp,wolf.max_hp],564,377,22,Color('ffb09f'))
	var armor := str(wolf.armor)
	if wolf.armor is bool: armor = 'On' if wolf.armor else 'Off'
	label('Armor   '+armor,797,377,22)
	gauge(564,411,wolf.hp,wolf.max_hp,'e87d69')
	var current := 'Guard' if wolf.get('guard',false) else ('Stay' if wolf.stay else 'Follow')
	label('1 wolf point' if wolf.points == 1 else '%d wolf points' % wolf.points,714,273,21,GOLD)
	for i in 3:
		var order:String = ['Follow','Stay','Guard'][i]
		var x := 561+i*155
		var choice := btn(order,x,428,147,order_wolf.bind(order),order==current)
		choice.name = 'Order_'+order
		choice.size.y = 46
		choice.add_theme_font_size_override('font_size',21)
		choice.disabled = wolf.hp<=0 or not live.wolf_friend.has_method('command')
		if order==current: box(x+9,470,129,4,'ebc582')
	for i in 3:
		var key:String = ['fangs','hide','spirit'][i]
		var x := 561+i*155
		var b := btn('',x,481,147,train.bind(key))
		b.name = 'Train_'+key
		b.size.y = 94
		b.disabled = wolf.points <= 0 or wolf[key] >= 3 or not live.wolf_friend.has_method('learn')
		label(key.capitalize(),x+16,486,23)
		label('Rank %d / 3' % wolf[key],x+16,516,19,SOFT)
		label(['+1 damage','+6 max HP','Fast recovery'][i],x+13,543,18,GOLD)
		if not b.disabled: label('+',x+105,484,26,GOLD)
	var hint := '%s at your wolf opens its pack.' % interact
	if inv.is_creative(): hint = 'Wolf pack   •   Survival only'
	elif wolf.hp<=0: hint = 'Recovering · Orders available when healed.'
	label(feedback if feedback else hint,564,578,19,GOLD if feedback else SOFT)

func order_wolf(order:String) -> void:
	if not live.wolf_friend.has_method('command'): return
	var accepted:bool = live.wolf_friend.command(live,order)
	feedback = 'Call your wolf with Follow first.'
	if accepted:
		feedback = {'Follow':'Roam nearby and follow when you move.', 'Stay':'Wait here without engaging foes.', 'Guard':'Defend this spot against enemies.'}[order]
	preload('res://scripts/play_audio.gd').emit(self,'ui.select' if accepted else 'ui.error')
	paint()
	focus_button('Order_'+order)

func train(key:String) -> void:
	var wolf = live.get('wolf_friend')
	if not wolf is Object or not wolf.has_method('learn'): return
	feedback = key.capitalize()+' increased' if wolf.learn(live,key) else 'Cannot train this rank.'
	paint()
	focus_button('Train_'+key)

func focus_button(id:String) -> void:
	var b := card.get_node_or_null(id) as Button
	if not b or b.disabled: b = card.get_node(page)
	b.grab_focus()

func paint_conjuration() -> void:
	var guild := profile('conjure')
	if not guild.get('joined',false):
		banner(282,2,'Mages Guild','LOCKED')
		label('Learn to summon a spirit ally.',304,343,25)
		label('Speak to the wizard at the Mages Guild',304,414,22,SOFT)
		label('and join the guild.',304,451,22,SOFT)
		label('Return here to choose and cast.',304,530,22,GOLD)
		return
	banner(22,2,'Conjuration','GUILD')
	progress(22,guild)
	label('Mana   %d / %d' % [live.mana,live.max_mana],44,382,23,Color('a6dfff'))
	gauge(44,419,live.mana,live.max_mana,'64b9ed')
	label('Cost',44,451,21,SOFT)
	label('Duration',286,451,21,SOFT)
	label('Free' if inv.is_creative() else '%d MP' % guild.mana_cost,44,482,28)
	label('%ds' % guild.duration,286,482,28)
	var wait := ceili(guild.cooldown)
	var full:bool = guild.active >= guild.capacity
	var low:bool = not inv.is_creative() and live.mana < guild.mana_cost
	var status := 'Ready to cast'
	if low: status = 'Need %d more mana' % ceili(guild.mana_cost-live.mana)
	if full:
		label('Spirit slots full   •   %d/%d' % [guild.active,guild.capacity],44,532,22,GOLD)
		status = 'Resume play until a spirit fades.'
	if wait: status = 'Cooldown   %ds • paused' % wait
	if feedback and not full: status = feedback
	label(status,44,568 if full else 552,22,GOLD)
	label('Choose a spirit',545,99,26,GOLD)
	var service = live.get('conjure')
	var forms:Array = guild.unlocked
	var detailed := forms.size() <= 3
	var step := 109 if detailed else floori(362.0/forms.size())
	for i in forms.size():
		var key:String = forms[i]
		var chosen:bool = key == guild.selected
		var y := 154 + step*i
		var b := btn('',543,y,494,select_summon.bind(key,i),chosen)
		b.name = 'Summon_'+str(i)
		b.size.y = step-9
		b.disabled = not service.has_method('choose')
		var hint:String = SPIRIT_HINTS.get(key,'') if detailed else ''
		var top := y+12 if hint else y+roundi((b.size.y-32)*.5)
		label(key.capitalize(),567,top,24,GOLD if chosen else IVORY)
		if chosen: label('Selected',916,top+2,21,GOLD)
		if hint: label(hint,567,y+55,20,SOFT)
	if detailed and not full: label('Leave clear ground beside you to cast.',546,485,20,SOFT)
	var cast := btn('Cast   •   '+str(guild.selected).capitalize(),543,532,494,cast_summon,true)
	cast.name = 'Cast'
	cast.size.y = 80
	cast.add_theme_font_size_override('font_size',25)
	cast.disabled = full or low or wait > 0 or guild.selected not in guild.unlocked or not service.has_method('cast')

func select_summon(key:String,index:int) -> void:
	var service = live.get('conjure')
	if not service is Object or not service.has_method('choose'): return
	feedback = '' if service.choose(live,key) else 'Cannot select this spirit.'
	paint()
	focus_button('Summon_'+str(index))

func cast_summon() -> void:
	var service = live.get('conjure')
	if not service is Object or not service.has_method('cast') or is_queued_for_deletion(): return
	if service.cast(live):
		close()
		return
	feedback = 'Cast failed. Try open ground.'
	paint()
	focus_button('Cast')

func focus_skill(preferred:String) -> void:
	if preferred != '':
		focus_button(preferred)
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

func more_talents() -> void:
	talent_page = (talent_page + 1) % ceili(Skills.TALENTS.size() / 8.0)
	paint()
	focus_skill('')

func paint_skills() -> void:
	var left := Skills.available(live)
	label('1 skill point' if left == 1 else '%d skill points' % left,25,83,24,GOLD)
	label('Survival only' if inv.is_creative() else 'Earn 1 per level. Purchases are permanent.',262,86,20,SOFT)
	var talents := Skills.TALENTS.keys()
	if talents.size() > 8:
		var more := btn('More   %d / %d' % [talent_page+1,ceili(talents.size()/8.0)],827,80,210,more_talents)
		more.size.y = 42
		more.name = 'MoreTalents'
	var visible_keys := talents.slice(talent_page*8,talent_page*8+8)
	for index in visible_keys.size():
		var key:String = visible_keys[index]
		var spec:Dictionary = Skills.TALENTS[key]
		var n := Skills.rank(live,key)
		var x := 22 + (index%2)*520
		var y := 126 + floori(index*.5)*74
		var b := btn('',x,y,496,learn.bind(key),n > 0)
		b.name = 'Learn_'+key
		b.size.y = 68
		b.disabled = not Skills.can_buy(live,key)
		label(spec.title,x+17,y+3,22)
		label(spec.hint,x+17,y+34,19,SOFT)
		for pip in spec.limit:
			box(x+222+pip*24,y+16,18,8,'ebc582' if pip < n else '456069')
		box(x+353,y+9,2,50,'375158')
		label('Rank %d / %d' % [n,spec.limit],x+370,y+5,19,SOFT)
		var cost := '%d pt' % spec.cost if spec.cost == 1 else '%d pts' % spec.cost
		var action := ('Need ' if b.disabled else 'Buy ') + cost
		if inv.is_creative(): action = 'Survival'
		if n == spec.limit: action = 'Learned'
		label(action,x+370,y+34,19,SOFT if b.disabled and n == 0 else GOLD)
	if visible_keys.size() < 8:
		label('Level %d' % live.level,562,353,21,GOLD)
		label('%d / %d XP' % [live.xp,live.threshold],797,353,21)
		gauge(562,390,live.xp,live.threshold,'e0ad59')
	label('Free paths',23,424,23,GOLD)
	label('Choose one per tier. Switch freely without spending points.',262,426,20,SOFT)
	for i in Skills.PATHS.size():
		var path:String = Skills.PATHS[i]
		var x := 159 + i * 296
		for j in Skills.TIERS.size():
			var tier:int = Skills.TIERS[j]
			var y := 463 + j * 79
			var selected := Skills.choice(live,tier) == path
			var locked:bool = live.level < tier
			if i == 0:
				label('Level %d' % tier,24,y+4,21,GOLD)
				label('Locked' if locked else 'Choose one',24,y+37,18,SOFT)
			var b := btn('',x,y,287,pick_skill.bind(tier,path),selected)
			b.name = path + str(tier)
			b.size.y = 72
			b.disabled = locked or inv.is_creative() or selected
			label(path,x+17,y+4,22,GOLD if selected else IVORY)
			label(PERKS[j][i],x+17,y+36,19,SOFT)
			if selected: label('Active',x+202,y+7,18,GOLD)