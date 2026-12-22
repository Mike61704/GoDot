extends CanvasLayer

const PanelScale = preload("res://scripts/panel_scale.gd")
const PanelTheme = preload("res://scripts/panel_style.gd")
var title: Label
var subtitle: Label
var surface_key := Control.new()
var vault_key := Control.new()
var close_button: Button
var card := Control.new()
var chart := preload("res://scripts/world_map_chart.gd").new()
var world: WorldRoot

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
	title = _label("WORLD MAP",26,18,23,PanelTheme.GOLD)
	subtitle = _label("Loaded terrain",215,22,17,PanelTheme.SOFT)
	PanelTheme.nav(card,"−",chart.zoom_by.bind(.8),535,50,"ZoomOut")
	PanelTheme.nav(card,"+",chart.zoom_by.bind(1.25),592,50,"ZoomIn")
	PanelTheme.nav(card,"Home   Center player",chart.recenter,650,195,"CenterButton")
	close_button = PanelTheme.nav(card,"Esc   Close",close,855,178,"CloseButton")
	close_button.clip_text = true
	chart.name = "Chart"
	chart.position = Vector2(19,73)
	chart.size = Vector2(1022,486)
	card.add_child(chart)
	_label("Drag or arrows   Pan       Wheel or + / −   Zoom",26,586,17,PanelTheme.SOFT)
	_label("Player",513,586,17,PanelTheme.IVORY)
	PanelTheme.strip(card,488,591,15,15,Color.WHITE)
	_legend(surface_key,["Water","Woods","Road"],[Color("397ea9"),Color("335c3d"),Color("ffe2a1")])
	_legend(vault_key,["Stairs","Seal","Gate"],[chart.dungeon.EXIT,chart.dungeon.SEAL,chart.dungeon.GATE])
	get_viewport().size_changed.connect(_fit)

func _legend(parent: Control, names: Array, colors: Array) -> void:
	card.add_child(parent)
	for i in names.size():
		var x := 617+i*125
		PanelTheme.strip(parent,x,591,15,15,colors[i])
		_label(names[i],x+25,586,17,PanelTheme.IVORY,parent)

func _label(text: String, x: int, y: int, font_size: int, tint: Color, parent := card) -> Label:
	var label := Label.new()
	label.text = text
	label.position = Vector2(x,y)
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",tint)
	parent.add_child(label)
	return label

func _fit() -> void:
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
	chart.begin(world)
	var underground := chart.dungeon.inside
	title.text = "VAULT MAP" if underground else "WORLD MAP"
	if underground and chart.Cycle.completed_at(host._living.state,chart.player):
		title.text = "CLEARED"
	subtitle.text = "Rooms discovered: %d" % chart.dungeon.rooms.size() if underground else "Loaded terrain"
	surface_key.visible = not underground
	vault_key.visible = underground
	show()

func close() -> void:
	hide()
	chart.clear()
	get_tree().paused = false
	world.player.inventory_open = false
	world.player.resume_capture()

func _input(e: InputEvent) -> void:
	if not visible or not e is InputEventKey: return
	get_viewport().set_input_as_handled()
	if not e.pressed: return
	if e.keycode in [KEY_ESCAPE,Bindings.key("map")]:
		if not e.echo: close()
		return
	match e.keycode:
		KEY_HOME: chart.recenter()
		KEY_EQUAL, KEY_PLUS, KEY_KP_ADD: chart.zoom_by(1.25)
		KEY_MINUS, KEY_KP_SUBTRACT: chart.zoom_by(.8)
		KEY_LEFT: chart.pan(Vector2.LEFT*45)
		KEY_RIGHT: chart.pan(Vector2.RIGHT*45)
		KEY_UP: chart.pan(Vector2.UP*45)
		KEY_DOWN: chart.pan(Vector2.DOWN*45)
