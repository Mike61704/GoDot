extends CanvasLayer
## A paused spellbook. The services own all ranks, costs, effects and saves.
const Style = preload('res://scripts/panel_style.gd')
const Scale = preload('res://scripts/panel_scale.gd')
const Audio = preload('res://scripts/play_audio.gd')
const Art = preload('res://scripts/grimoire_art.gd')
const SCHOOLS := ['Conjuration','Binding','Restoration','Elements']
const MANA := Color('95dfff')
var selected := 'summon'
var feedback := ''
var pad_nav := preload('res://scripts/pad_input.gd').PanelNavigation.new()
var live
var card := Control.new()

static func open(host) -> void:
	var player = host.world.player
	if host.get_tree().paused or player.inventory_open or not player.captured(): return
	if host.health <= 0 or host.has_node('Grimoire'): return
	new()._open(host)

static func from_character(sheet) -> void:
	# Transfer the pause and cursor atomically, without a gameplay frame.
	var host = sheet.live
	if sheet.is_queued_for_deletion() or host.has_node('Grimoire') or host.health <= 0: return
	sheet.set_process_input(false)
	sheet.hide()
	sheet.queue_free()
	new()._open(host)

func _open(host) -> void:
	name = 'Grimoire'
	live = host
	layer = 85
	process_mode = PROCESS_MODE_ALWAYS
	live.add_child(self)
	live.world._cancel_world_input()
	# Physics won't resample the shield key while the book is paused.
	live.guarding = false
	live.world.player.inventory_open = true
	live.world.player.release_capture()
	live.hud.hide()
	live.label.hide()
	get_tree().paused = true
	var veil := ColorRect.new()
	veil.color = Style.VEIL
	add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(card)
	card.size = Vector2(1060,630)
	get_viewport().size_changed.connect(_fit)
	_fit()
	_paint('Conjuration')
	Audio.emit(live,'ui.open')

func _fit() -> void:
	Scale.fit(card,get_viewport().get_visible_rect().size)

func close(cast := false) -> void:
	if is_queued_for_deletion(): return
	if not cast: Audio.emit(live,'ui.close')
	live.world.player.inventory_open = false
	live.world.player.resume_capture()
	get_tree().paused = false
	queue_free()

func _input(e:InputEvent) -> void:
	if is_queued_for_deletion(): return
	if e is InputEventJoypadButton or e is InputEventJoypadMotion:
		pad_nav.route(self,e)
	elif e is InputEventKey and e.pressed:
		if e.keycode == KEY_ESCAPE or e.keycode == Bindings.key('grimoire'):
			get_viewport().set_input_as_handled()
			if not e.echo: close()

func _label(text:String, x:int, y:int, px:int, ink := Style.IVORY, width := 0) -> void:
	var caption := Label.new()
	caption.text = text
	caption.position = Vector2(x,y)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.add_theme_font_size_override('font_size',px)
	caption.add_theme_color_override('font_color',ink)
	if width:
		caption.size.x = width
		caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.add_child(caption)

func _button(id:String, text:String, rect:Rect2, action:Callable, highlight := false) -> Button:
	var b := Button.new()
	b.name = id
	b.text = text
	b.position = rect.position
	b.size = rect.size
	b.add_theme_font_size_override('font_size',23)
	Style.skin(b,highlight)
	b.add_theme_color_override('font_disabled_color',Style.SOFT)
	b.pressed.connect(action)
	card.add_child(b)
	return b

func _select(id:String, focus:String) -> void:
	if is_queued_for_deletion(): return
	selected = id
	feedback = ''
	Audio.emit(live,'ui.select')
	_paint(focus)

func _choose(form:String, index:int) -> void:
	if is_queued_for_deletion(): return
	if live.conjure.choose(live,form):
		_select('summon','Spirit_'+str(index))
	else:
		feedback = 'This spirit is not available.'
		Audio.emit(live,'ui.error')
		_paint('Spell_summon')

func _learn() -> void:
	if is_queued_for_deletion(): return
	# Success sounds belong to the service, not the button.
	if live.arcana.learn(live,selected):
		feedback = 'Rank learned'
	else:
		feedback = 'Cannot learn this rank.'
		Audio.emit(live,'ui.error')
	_paint('Learn')

func _cast() -> void:
	if is_queued_for_deletion(): return
	var previous:String = live.message
	if live.arcana.cast(live,selected):
		close(true)
		return
	# Only display a current refusal, not the last overworld message.
	if live.message != previous or (feedback == live.message and feedback != ''):
		feedback = live.message
	else:
		feedback = 'Cannot cast here. Check your target.'
	_paint('Cast')

func _paint(focus:String) -> void:
	for child in card.get_children():
		card.remove_child(child)
		child.queue_free()
	var rows:Array = live.arcana.catalog(live)
	var spell:Dictionary
	var first := {}
	for row in rows:
		if row.id == selected: spell = row
		if not first.has(row.school): first[row.school] = row.id
	var joined:bool = live.arcana.joined(live)
	var points:int = live.arcana.points(live)
	_header(joined,points)
	for i in SCHOOLS.size():
		var school:String = SCHOOLS[i]
		var tab := _button(school,school,Rect2(22+256*i,100,248,60),_select.bind(first[school],school),spell.school==school)
		Style.strip(card,24+256*i,155,244,4,Color(Art.INK[school]))
		tab.focus_neighbor_bottom = NodePath('../Spell_'+first[spell.school])
	var entries := rows.filter(func(row): return row.school == spell.school)
	_index(entries,joined)
	_detail(spell,joined,points)
	var target := card.get_node_or_null(focus) as Button
	if not target or target.disabled: target = card.get_node('Spell_'+selected)
	target.grab_focus()

func _header(joined:bool, points:int) -> void:
	Style.frame(card)
	Style.strip(card,8,8,1044,80,Style.BAND)
	var book := TextureRect.new()
	book.texture = preload('res://assets/icons/moon_grimoire.png')
	book.position = Vector2(26,16)
	book.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(book)
	_label('Grimoire',104,22,36,Style.GOLD)
	_label('%d guild point%s' % [points,'' if points==1 else 's'] if joined else 'Guild locked',350,30,25,Style.GOLD)
	_label('Mana   %d / %d' % [live.mana,live.max_mana],622,17,23,MANA)
	Style.strip(card,622,58,221,10,Style.BASE)
	Style.strip(card,622,58,roundi(221*clampf(float(live.mana)/live.max_mana,0,1)),10,Color('54b6e8'))
	if not (live.world is Node and live.world.has_node('TouchControls')):
		_button('Close','Esc   Close',Rect2(878,18,155,60),close)
	var note := 'Guild points:   3 on joining     •     +1 per character level     •     +2 per Conjuration level'
	_label(note,37,582,21,Style.SOFT)

func _index(entries:Array, joined:bool) -> void:
	var step := mini(157,floori(406.0/entries.size()))
	for i in entries.size():
		var row:Dictionary = entries[i]
		var y := 174+i*step
		var id:String = 'Spell_'+row.id
		var active:bool = row.id == selected
		var b := _button(id,'',Rect2(22,y,389,step-10),_select.bind(row.id,id),active)
		if i==0: b.focus_neighbor_top = NodePath('../'+row.school)
		var mid := y+roundi((step-9)*.5)
		var rune := Art.new(row)
		rune.position = Vector2(42,mid-26)
		card.add_child(rune)
		_label(row.name,115,mid-35,25,Style.GOLD if active else Style.IVORY)
		var rank := 'Rank %d / %d' % [row.rank,row.cap] if row.rank > 0 else 'Not learned'
		if row.passive: rank += '   ·   Passive'
		elif row.cooldown > 0: rank += '   ·   %ds left' % ceili(row.cooldown)
		_label(rank if joined else 'Guild locked',115,mid+3,20,Style.SOFT)
		if active: Style.strip(card,23,y+4,5,step-17,Style.GOLD)

func _detail(row:Dictionary, joined:bool, points:int) -> void:
	Style.strip(card,425,174,612,397,Style.BAND)
	var banner := Art.new(row,true)
	banner.position = Vector2(425,174)
	card.add_child(banner)
	_label(row.name,447,188,32,Style.IVORY)
	_label('Rank %d / %d' % [row.rank,row.cap],448,246,23,Style.GOLD)
	for n in row.cap: Style.strip(card,587+n*30,257,23,11,Style.GOLD if n < row.rank else Style.LINE)
	Style.strip(card,425,296,612,3,Style.TRIM)
	_label(row.description,445,307,21,Style.IVORY,574)
	var creative:bool = live.world._inventory.is_creative()
	if row.passive:
		_label('Passive   ·   Applies to every new summon',445,380,21,MANA)
	else:
		var price := 'Free' if creative else '%d mana' % row.mana
		var stats := '%s     •     %ss recovery' % [price,String.num(row.recovery,1).trim_suffix('.0')]
		if row.binding and not live.world.player.touch_mode:
			stats += '     •     Field key: '+OS.get_keycode_string(Bindings.key(row.binding))
		_label(stats,445,373,21,MANA)
	var full := false
	if selected == 'summon' and joined:
		var bond:Dictionary = live.conjure.profile(live)
		full = bond.active >= bond.capacity
		_spirits(bond)
	var status := feedback
	if not joined: status = 'Speak to the wizard at the Mages Guild to join.'
	elif row.cooldown > 0: status = 'Cooldown   %ds remaining   ·   paused' % ceili(row.cooldown)
	elif full: status = 'All spirit slots are full.'
	elif not creative and row.rank and live.mana < row.mana: status = 'Need %d more mana' % ceili(row.mana-live.mana)
	elif not status and selected != 'summon':
		status = 'Ready to cast' if row.rank else 'Learn rank 1 to unlock.'
		if row.passive and row.rank: status = 'Active'
	if status: _label(status,445,461 if selected=='summon' and joined else 431,20,Style.GOLD)
	_actions(row,joined,points,full or (not creative and live.mana < row.mana))

func _actions(row:Dictionary, joined:bool, points:int, blocked:bool) -> void:
	var learn:String = ('Learn' if row.rank==0 else 'Upgrade')+'   ·   %d pt%s' % [row.cost,'' if row.cost==1 else 's']
	if not joined: learn = 'Guild locked'
	elif row.rank >= row.cap: learn = 'Max rank'
	elif selected == 'summon': learn = 'Train in combat'
	elif points < row.cost: learn = 'Need %d pt%s' % [row.cost,'' if row.cost==1 else 's']
	var buy := _button('Learn',learn,Rect2(440,495,582 if row.passive else 286,63),_learn,row.rank==0)
	buy.disabled = not joined or row.cost == 0 or points < row.cost or row.rank >= row.cap
	var next := buy
	if not row.passive:
		var cast := _button('Cast','Cast',Rect2(736,495,286,63),_cast,row.rank>0)
		cast.disabled = not joined or not row.rank or row.cooldown > 0 or blocked
		if buy.disabled and not cast.disabled: next = cast
	if selected == 'summon' and joined: next = card.get_node('Spirit_0')
	for item in card.get_children():
		if item is Button and String(item.name).begins_with('Spell_'):
			item.focus_neighbor_right = item.get_path_to(next) if not next.disabled else NodePath('.')

func _spirits(bond:Dictionary) -> void:
	var step := floori(591.0/bond.unlocked.size())
	for i in bond.unlocked.size():
		var spirit:String = bond.unlocked[i]
		var b := _button('Spirit_'+str(i),spirit,Rect2(440+i*step,406,step-9,54),_choose.bind(spirit,i),spirit==bond.selected)
		b.add_theme_font_size_override('font_size',20)