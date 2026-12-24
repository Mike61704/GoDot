extends CanvasLayer
## A single listing per page keeps directions visible even on a small screen.
const Style = preload('res://scripts/panel_style.gd')
const Scale = preload('res://scripts/panel_scale.gd')
var pad_nav := preload('res://scripts/pad_input.gd').PanelNavigation.new()
var live
var steward:Dictionary
var lots:Array
var current:=0
var active:=false
var reviewing:=false
var hud_visible:bool
var prompt_visible:bool
var card:=Control.new()
var balance:Label
var heading:Label
var terms:Label
var door:Label
var note:Label
var review:Button
var confirm:Button
var bind:Button
var close_button:Button
var track_button:Button
var previous:Button
var next:Button
var page:Label
var seal:=preload('res://scripts/estate_seal.gd').new()

static func start(host,actor:Dictionary) -> void:
	var player=host.world.player
	if host.get_tree().paused or player.inventory_open or not player.captured() or host.health<=0: return
	if not host.world._inv_loaded or host.world.player_held_by_stream: return
	var rows:Array=host.estates.source.call(host,actor.village)
	if rows.is_empty():
		host.say('No vacant houses here. Try the next castle.')
		return
	var panel:=new()
	panel._open(host,actor,rows)

func _open(host,actor:Dictionary,rows:Array) -> void:
	name='Estates'
	process_mode=PROCESS_MODE_ALWAYS
	layer=85
	live=host
	steward=actor
	lots=rows.duplicate(true)
	host.add_child(self)
	active=true
	hud_visible=live.hud.visible
	prompt_visible=live.label.visible
	live.hud.hide()
	live.label.hide()
	live.world.player.inventory_open=true
	live.world.player.release_capture()
	live.world._cancel_world_input()
	get_tree().paused=true
	var veil:=ColorRect.new()
	veil.color=Style.VEIL
	add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(card)
	card.size=Vector2(800,460)
	get_viewport().size_changed.connect(_fit)
	_fit()
	Style.frame(card)
	_label('Houses   /   Crown Steward',24,10,390,48,25,Style.IVORY)
	balance=_label('',420,10,252,48,23,Style.GOLD)
	balance.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	card.add_child(seal)
	seal.position=Vector2(28,77)
	heading=_label('',246,75,530,52,32,Style.IVORY)
	terms=_label('',246,128,530,42,24,Style.GOLD)
	door=_label('',246,176,530,78,21,Style.SOFT)
	Style.strip(card,28,265,744,1,Style.LINE)
	note=_label('',28,267,744,52,20,Style.IVORY)
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	review=_button('Review','Review purchase',458,326,314,_review)
	confirm=_button('Confirm','',28,326,314,_confirm)
	bind=_button('Bind','Set as respawn',458,326,314,_bind_home)
	close_button=_button('Close','Close',28,326,136,_back)
	track_button=_button('Track','Pin & track door',180,326,262,_track)
	previous=_button('Previous','Previous',28,400,186,_change.bind(-1))
	next=_button('Next','Next',586,400,186,_change.bind(1))
	previous.size.y=48
	next.size.y=48
	page=_label('',225,400,350,48,19,Style.SOFT)
	page.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	next.focus_neighbor_left=next.get_path_to(previous)
	previous.focus_neighbor_right=previous.get_path_to(next)
	_draw_page()

func _label(text:String,x:int,y:int,w:int,h:int,px:int,tint:Color) -> Label:
	var label:=Label.new()
	label.text=text
	label.position=Vector2(x,y)
	label.size=Vector2(w,h)
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override('font_size',px)
	label.add_theme_color_override('font_color',tint)
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	card.add_child(label)
	return label

func _button(tag:String,text:String,x:int,y:int,w:int,action:Callable) -> Button:
	var button:=Button.new()
	button.name=tag
	button.text=text
	button.position=Vector2(x,y)
	button.size=Vector2(w,56)
	button.add_theme_font_size_override('font_size',21)
	Style.skin(button,tag in ['Review','Confirm','Bind'])
	var focus:=Style.tile(Color.TRANSPARENT,Style.IVORY)
	focus.set_border_width_all(3)
	button.add_theme_stylebox_override('focus',focus)
	button.pressed.connect(action)
	card.add_child(button)
	return button

func _draw_page(message:='') -> void:
	var lot:Dictionary=lots[current]
	var inv:PlayerInventory=live.world._inventory
	var owned:=inv.rewards.has('estate/'+lot.id)
	var claim=live.state.get(live.estates.Beds.CLAIM)
	var home:bool=owned and claim is String and claim=='estate/'+lot.id
	var price:int=live.estates.PRICES[lot.size]
	seal.grade=lot.size
	seal.queue_redraw()
	balance.text='Purse   %d gold'%inv.gold
	heading.text=lot.title
	var width:=heading.get_theme_font('font').get_string_size(lot.title,HORIZONTAL_ALIGNMENT_LEFT,-1,32).x
	heading.add_theme_font_size_override('font_size',mini(32,floori(32*530/maxf(width,1))))
	terms.text='%s   ·   %d gold   ·   %s'%[live.estates.SIZES[lot.size],price,'Owned' if owned else 'For sale']
	door.text=_directions(lot.door)
	note.text='View the house first, or buy now and choose where to respawn.'
	if home: note.text='Home set. You will respawn here after death.'
	elif owned: note.text='You own this house. Set it as your respawn point after death.'
	elif inv.is_creative(): note.text='Browse in Creative. Switch to Survival to sign a deed.'
	elif price>inv.gold: note.text='You need %d more gold. You can still visit the house.'%(price-inv.gold)
	if message!='': note.text=message
	page.text='House %d of %d'%[current+1,lots.size()]
	previous.visible=not reviewing and lots.size()>1
	next.visible=previous.visible
	track_button.visible=not reviewing
	bind.visible=owned and not home
	review.visible=not owned and not reviewing
	confirm.visible=reviewing
	confirm.text='Confirm   ·   Pay %d gold'%price
	close_button.text='Cancel' if reviewing else 'Close'
	close_button.position.x=636 if reviewing else 28
	if reviewing:
		page.text='Confirm purchase'
		note.text='Buy %s? You will have %d gold left.'%[lot.title,inv.gold-price]
	if review.visible: review.grab_focus()
	else: close_button.grab_focus()

func _directions(at:Vector3) -> String:
	var diff:Vector3=at-steward.home
	var compass:=['N','NE','E','SE','S','SW','W','NW']
	var bearing:String=compass[posmod(roundi(atan2(diff.x,-diff.z)*4/PI),8)]
	return 'Front door   ·   %d blocks %s of this desk\nX %d     Z %d'%[roundi(Vector2(diff.x,diff.z).length()),bearing,floori(at.x),floori(at.z)]

func _change(step:int) -> void:
	if not active or reviewing: return
	current=posmod(current+step,lots.size())
	_draw_page()

func _track() -> void:
	if not active or reviewing: return
	var lot:Dictionary=lots[current]
	var at:=Vector2(lot.door.x,lot.door.z)
	var pin:=''
	for marker in live.wayfinder.markers(live):
		if marker.kind=='pin' and marker.pos==at:
			pin=marker.id
			break
	if pin=='': pin=live.wayfinder.add_pin(live,at,lot.title)
	if pin=='': note.text='Could not save pin. Check map space and try again.'
	elif live.wayfinder.track(live,pin): note.text='Door pinned. Follow the compass to visit the house.'
	else: note.text='Door pinned, but tracking could not be saved.'

func _review() -> void:
	if not active or not review.visible: return
	var price:int=live.estates.PRICES[lots[current].size]
	var deficit:int=price-live.world._inventory.gold
	if live.world._inventory.is_creative():
		note.text='Switch to Survival to sign a deed.'
		return
	if deficit>0:
		note.text='You need %d more gold.'%deficit
		return
	reviewing=true
	_draw_page()

func _confirm() -> void:
	if not active or not reviewing: return
	reviewing=false
	var error:String=live.estates.buy(live,steward,lots[current])
	_draw_page(error if error!='' else 'Deed sealed. Set home here or at the bed in your house.')

func _bind_home() -> void:
	if not active or not bind.visible: return
	_draw_page(live.estates.bind_home(live,steward,lots[current]))

func _fit() -> void:
	Scale.fit(card,get_viewport().get_visible_rect().size)

func _back() -> void:
	if reviewing:
		reviewing=false
		_draw_page()
		return
	_restore()
	hide()
	queue_free()

func _restore() -> void:
	if not active: return
	active=false
	get_tree().paused=false
	live.hud.visible=hud_visible
	live.label.visible=prompt_visible
	live.world.player.inventory_open=false
	live.world.player.resume_capture()

func _exit_tree() -> void:
	_restore()

func _input(event:InputEvent) -> void:
	if not active: return
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		pad_nav.route(self,event)
		return
	if event.is_action_pressed('ui_cancel') or (event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE):
		get_viewport().set_input_as_handled()
		if not event.is_echo(): _back()
