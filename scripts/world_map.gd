extends CanvasLayer

const PanelScale = preload("res://scripts/panel_scale.gd")
const PanelTheme = preload("res://scripts/panel_style.gd")
const Ink = preload("res://scripts/map_ink.gd")
const Audio = preload("res://scripts/play_audio.gd")
var title: Label
var subtitle: Label
var surface_key := Control.new()
var vault_key := Control.new()
var hollow_key := Control.new()
var close_button: Button
var journal_button: Button
var world_button: Button
var card := Control.new()
var chart := preload("res://scripts/world_map_chart.gd").new()
var world: WorldRoot
var pin_name := LineEdit.new()
var status: Label
var hint: Label
var place_button: Button
var delete_button: Button
var track_button: Button
var focus_button: Button
var next_button: Button
var cancel_button: Button
var confirming := false

func _ready() -> void:
	layer = 85
	process_mode = PROCESS_MODE_WHEN_PAUSED
	hide()
	var veil := ColorRect.new()
	veil.color = PanelTheme.VEIL
	add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.name = "Card"
	card.size = Vector2(1060,630)
	add_child(card)
	PanelTheme.frame(card)
	title = _label("WORLD MAP",24,18,24,PanelTheme.GOLD)
	subtitle = _label("",202,22,17,PanelTheme.SOFT)
	world_button = _button("World",chart.overview,385,95,"WorldButton")
	_button("−",chart.zoom_by.bind(.8),488,54,"ZoomOut")
	_button("+",chart.zoom_by.bind(1.25),550,54,"ZoomIn")
	_button("Recenter",chart.recenter,612,111,"CenterButton")
	journal_button = _button("Journal",close.bind(true),731,105,"JournalButton")
	journal_button.focus_mode = Control.FOCUS_ALL
	close_button = _button("Close",close,844,197,"CloseButton")
	chart.name = "Chart"
	chart.position = Vector2(19,70)
	chart.size = Vector2(1022,489)
	card.add_child(chart)
	card.add_child(surface_key)
	hint = _label("",24,585,18,PanelTheme.IVORY,surface_key)
	_legend(surface_key,["Water","Woods","Road","Bridge"],[Color("397ea9"),Color("335c3d"),Color("ffe2a1"),Color("b77f49")])
	card.add_child(vault_key)
	_label("Drag or arrows   Pan       Wheel or + / −   Zoom",26,586,17,PanelTheme.SOFT,vault_key)
	_legend(vault_key,["Player","Stairs","Seal","Gate"],[Color.WHITE,chart.dungeon.EXIT,chart.dungeon.SEAL,chart.dungeon.GATE])
	card.add_child(hollow_key)
	_label("Dotted trail   •   Drag to pan, + / − to zoom",26,586,17,PanelTheme.SOFT,hollow_key)
	_legend(hollow_key,["Player","Bell","Goal","Fracture"],[Color.WHITE,chart.dungeon.EXIT,chart.dungeon.SEAL,chart.dungeon.GATE])
	_pin_controls()
	get_viewport().size_changed.connect(_fit)

func _button(text: String, action: Callable, x: int, width: int, tag: String, footer := false) -> Button:
	var b := PanelTheme.nav(card,text,action,x,width,tag)
	b.position.y = 575 if footer else 11
	b.size.y = 46
	b.clip_text = true
	b.add_theme_font_size_override("font_size",25 if width < 80 else 19)
	if tag not in ["CloseButton","TrackButton","DeletePin","CancelPin"]: Ink.button(b)
	return b

func _legend(parent: Control, labels: Array, colors: Array) -> void:
	for i in labels.size():
		var x := 480+i*105
		PanelTheme.strip(parent,x,591,15,15,colors[i])
		_label(labels[i],x+21,585,17,PanelTheme.IVORY,parent)

func _label(text: String, x: int, y: int, font_size: int, tint: Color, parent := card) -> Label:
	var label := Label.new()
	label.text = text
	label.position = Vector2(x,y)
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",tint)
	parent.add_child(label)
	return label

func _fit() -> void:
	chart.cancel_drag()
	PanelScale.fit(card, get_viewport().get_visible_rect().size)

func open(host: WorldRoot) -> void:
	world = host
	world.player.inventory_open = true
	world.player.release_capture()
	world._lmb_held = false
	world._rmb_held = false
	get_tree().paused = true
	_fit()
	close_button.text = "Esc / %s   Close" % OS.get_keycode_string(Bindings.key("map"))
	# The touch layer supplies its own Back button in this corner.
	close_button.visible = not world.player.touch_mode
	chart.begin(world)
	var underground := chart.dungeon.inside
	title.text = "VAULT MAP" if underground else "WORLD MAP"
	if underground and chart.Cycle.completed_at(host._living.state,chart.player):
		title.text = "CLEARED"
	subtitle.text = "Rooms found: %d" % chart.dungeon.rooms.size() if underground else "Wayfarer’s atlas"
	world_button.visible = not underground
	hollow_key.visible = chart.dungeon.hollow
	vault_key.visible = underground and not chart.dungeon.hollow
	if chart.dungeon.hollow:
		title.text = 'HOLLOW MAP'
		subtitle.text = 'Bell passage • Y %d'%floori(world.player.position.y)
	var pad := get_node_or_null("/root/GraphicsBoot/PadInput")
	hint.text = "Drag to pan   •   Tap a spot or marker" if world.player.touch_mode else "Drag to pan   •   Click to pin or select"
	if pad and pad.show_buttons: hint.text = "LS pointer    A select / drag    RS zoom"
	_reset()
	show()

func close(to_journal := false) -> void:
	hide()
	_reset()
	chart.clear()
	# open_character checks the pause flag. Swap synchronously, without
	# resuming player capture or running a tick between the two modals.
	get_tree().paused = false
	if to_journal:
		world.hud._to_character(true)
		return
	world.player.inventory_open = false
	world.player.resume_capture()

func _pin_controls() -> void:
	status = _label("",24,584,19,PanelTheme.IVORY)
	status.clip_text = true
	status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	pin_name.name = "PinName"
	pin_name.placeholder_text = "Pin name (optional)"
	pin_name.position = Vector2(338,575)
	pin_name.size = Vector2(365,46)
	pin_name.max_length = 22
	pin_name.clear_button_enabled = true
	pin_name.add_theme_font_size_override("font_size",20)
	pin_name.add_theme_color_override("font_color",PanelTheme.IVORY)
	pin_name.add_theme_stylebox_override("normal",PanelTheme.tile(PanelTheme.BAND,PanelTheme.TRIM))
	pin_name.text_submitted.connect(func(_text): _place())
	card.add_child(pin_name)
	place_button = _button("Place pin",_place,715,161,"PlacePin",true)
	track_button = _button("Track",_track,509,119,"TrackButton",true)
	delete_button = _button("Delete",_delete,635,123,"DeletePin",true)
	focus_button = _button("Locate",_focus,765,111,"LocateButton",true)
	next_button = _button("Markers",_next,885,156,"NextMarker",true)
	cancel_button = _button("Cancel",_reset,885,156,"CancelPin",true)
	chart.tapped.connect(_select)

func _reset() -> void:
	pin_name.release_focus()
	pin_name.clear()
	chart.draft = Vector2.INF
	chart.selected = ""
	_refresh()

func _refresh() -> void:
	confirming = false
	var draft := chart.draft.is_finite()
	var active := not chart.selected.is_empty()
	surface_key.visible = not chart.dungeon.inside and not active and not draft
	status.visible = draft or active
	status.size.x = 310 if draft else 475
	pin_name.visible = draft
	place_button.visible = draft
	cancel_button.visible = draft
	track_button.visible = active
	focus_button.visible = active
	delete_button.visible = false
	next_button.visible = not draft and not chart.markers.is_empty()
	next_button.text = "Next mark" if active else "Markers  %d" % chart.markers.size()
	if not active and chart.tracked.begins_with("writ/") and chart.markers.has(chart.tracked): next_button.text = "Find writ"
	if draft:
		status.text = "New pin    X %d   Z %d" % [floori(chart.draft.x),floori(chart.draft.y)]
	elif active:
		var mark: Dictionary = chart.markers[chart.selected]
		var tracked := chart.tracked == chart.selected
		track_button.text = "Untrack" if tracked else "Track"
		PanelTheme.skin(track_button,tracked)
		delete_button.visible = mark.kind == "pin"
		delete_button.text = "Delete"
		status.text = "%s   •   %d blocks" % [mark.label,roundi(chart.player.distance_to(mark.pos))]
		if mark.kind == "writ" and mark.has("height"):
			status.text = "%s   •   X %d  Y %d  Z %d   •   %d m" % [mark.label.get_slice(" · ",0),floori(mark.pos.x),mark.height,floori(mark.pos.y),roundi(chart.player.distance_to(mark.pos))]
	chart.queue_redraw()

func _select(point: Vector2) -> void:
	var hit := chart.pick(point)
	if hit != "":
		pin_name.release_focus()
		pin_name.clear()
		chart.draft = Vector2.INF
		chart.selected = hit
	else:
		chart.selected = ""
		chart.draft = point
	_refresh()
	Audio.emit(self,"ui.select")

func _focus() -> void:
	chart.center = chart.markers[chart.selected].pos
	chart.zoom = 3.0
	_refresh()

func _next() -> void:
	var ids := chart.markers.keys()
	var index := ids.find(chart.selected) + 1
	chart.selected = chart.tracked if chart.selected == "" and chart.markers.has(chart.tracked) else ids[index % ids.size()]
	_focus()
	if chart.selected.begins_with("writ/") and not chart.dungeon.inside:
		# First show the journey. Locate still zooms in on the destination.
		var span := (chart.center-chart.player).abs().max(Vector2.ONE)
		var fit := (chart.size-Vector2(274,128))/span
		chart.zoom = minf(chart.zoom,minf(fit.x,fit.y))
		chart.center = chart.center.lerp(chart.player,.5)
	Audio.emit(self,"ui.select")

func _place() -> void:
	if not chart.draft.is_finite(): return
	var live = world._living
	var id: String = live.wayfinder.add_pin(live,chart.draft,pin_name.text)
	if id.is_empty():
		status.text = "Can't save pin. Try again." if live.wayfinder.save_failed else "Pin limit: 32. Delete a pin first."
		Audio.emit(self,"ui.error")
		return
	chart.reload_marks()
	pin_name.clear()
	pin_name.release_focus()
	chart.draft = Vector2.INF
	chart.selected = id
	_refresh()
	Audio.emit(self,"ui.confirm")

func _track() -> void:
	var live = world._living
	var id := "" if chart.tracked == chart.selected else chart.selected
	if live.wayfinder.track(live,id):
		chart.tracked = live.wayfinder.tracked(live)
		_refresh()
		Audio.emit(self,"ui.confirm")
	else:
		status.text = "Can't save tracking. Try again." if live.wayfinder.save_failed else "Marker unavailable"
		Audio.emit(self,"ui.error")

func _delete() -> void:
	if not confirming:
		confirming = true
		delete_button.text = "Confirm"
		status.text = "Delete %s?" % chart.markers[chart.selected].label
		return
	var live = world._living
	if live.wayfinder.remove_pin(live,chart.selected):
		chart.reload_marks()
		_reset()
		Audio.emit(self,"ui.drop")
	else:
		_refresh()
		status.text = "Could not delete pin"
		Audio.emit(self,"ui.error")

func _input(e: InputEvent) -> void:
	if not visible or not e is InputEventKey: return
	if e.keycode == KEY_ESCAPE and (pin_name.visible or confirming):
		if e.pressed and not e.echo: _reset()
		get_viewport().set_input_as_handled()
		return
	if pin_name.has_focus(): return
	if e.keycode != Bindings.key("map") and e.is_action("ui_accept") and journal_button.has_focus(): return
	get_viewport().set_input_as_handled()
	if not e.pressed: return
	if e.keycode in [KEY_ESCAPE,Bindings.key("map")]:
		if not e.echo: close()
		return
	if e.is_action_pressed("ui_focus_next"): journal_button.grab_focus()
	match e.keycode:
		KEY_HOME: chart.recenter()
		KEY_EQUAL, KEY_PLUS, KEY_KP_ADD: chart.zoom_by(1.25)
		KEY_MINUS, KEY_KP_SUBTRACT: chart.zoom_by(.8)
		KEY_LEFT: chart.pan(Vector2.LEFT*45)
		KEY_RIGHT: chart.pan(Vector2.RIGHT*45)
		KEY_UP: chart.pan(Vector2.UP*45)
		KEY_DOWN: chart.pan(Vector2.DOWN*45)
