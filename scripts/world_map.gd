extends CanvasLayer

const PanelTheme = preload("res://scripts/panel_style.gd")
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
	_label("WORLD MAP",26,18,23,PanelTheme.GOLD)
	_label("Loaded terrain",215,22,17,PanelTheme.SOFT)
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
	_label("Water",642,586,17,PanelTheme.IVORY)
	_label("Woods",764,586,17,PanelTheme.IVORY)
	_label("Road",893,586,17,PanelTheme.IVORY)
	for pair in [[488,Color.WHITE],[617,Color("397ea9")],[739,Color("335c3d")],[868,Color("ffe2a1")]]:
		PanelTheme.strip(card,pair[0],591,15,15,pair[1])
	get_viewport().size_changed.connect(_fit)

func _label(text: String, x: int, y: int, font_size: int, tint: Color) -> void:
	var label := Label.new()
	label.text = text
	label.position = Vector2(x,y)
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",tint)
	card.add_child(label)

func _fit() -> void:
	var v := get_viewport().get_visible_rect().size
	var k := minf(1.4,minf(v.x/1080,v.y/650))
	card.scale = Vector2.ONE*k
	card.position = (v-card.size*k)/2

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
