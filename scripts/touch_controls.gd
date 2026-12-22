extends CanvasLayer
## Each contact owns one control until lift, even when it crosses another.
var zones := {}
var fingers := {}
var canvas := Control.new()
@onready var world := get_parent() as WorldRoot
@onready var player := world.player
var settings := SettingsStore.current()

var old_emulation := Input.is_emulating_mouse_from_touch()
var sprinting := false
var guard_key := 0
var modal := false
var pause_open := false
var drink_slot := -1
var drink_id := 0
var show_drink := false
@onready var chart := world.hud.get_node_or_null("MiniMap") as Control
const MENUS := ["inventory", "craft", "character", "map", "pause"]
const LABELS := {"attack":"Mine / Hit", "use":"Use / Place", "jump":"Jump",
	"rotate":"Rotate", "interact":"Interact", "guard":"Guard", "pickup":"Pick up", "inventory":"Bag", "craft":"Craft",
	"character":"Hero", "map":"Map", "pause":"Pause", "back":"Back", "exit":"Save & Quit"}

func _ready() -> void:
	player.touch_auto_jump = settings.get("touch/auto_jump", false)
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 10
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(canvas)
	canvas.draw.connect(_paint)
	get_viewport().size_changed.connect(_layout)
	get_window().focus_exited.connect(_cancel)
	Input.emulate_mouse_from_touch = false
	_layout()

func _exit_tree() -> void:
	_cancel()
	Input.emulate_mouse_from_touch = old_emulation

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED] and is_node_ready():
		_cancel()

func _process(_delta: float) -> void:
	_sync_modal()
	var potion := world._inventory != null and world._inventory.selected_id() in preload("res://scripts/sustenance.gd").POTIONS
	if potion != show_drink:
		show_drink = potion
		canvas.queue_redraw()
	# Keep the live chart clear of both thumb clusters, including left-handed mode.
	if chart and chart.visible:
		chart.position = Vector2(12, zones.inventory.end.y + 8)

func _sync_modal() -> void:
	var blocked: bool = get_tree().paused or player.inventory_open or not player.captured()
	if modal == blocked: return
	modal = blocked
	_cancel()
	Input.emulate_mouse_from_touch = old_emulation if modal else false

func back() -> void:
	if pause_open:
		pause_open = false
		get_tree().paused = false
		player.resume_capture()
	elif player.inventory_open or get_tree().paused:
		_key(KEY_ESCAPE)
	elif not player.captured():
		player.resume_capture()
	else:
		pause_open = true
		player.release_capture()
		get_tree().paused = true
	_sync_modal()

func _layout() -> void:
	_cancel()
	var view := get_viewport().get_visible_rect().size
	var unit := minf(view.x / 18, view.y / 9) * float(settings.get("touch/size", 100)) / 100
	zones.move = Rect2(Vector2(24, view.y - unit * 2.8 - 18), Vector2.ONE * unit * 2.8)
	zones.pickup = Rect2(Vector2(30 + unit * 1.4, zones.move.position.y - unit - 8), Vector2(unit * 1.4, unit))
	# Leave the 464-wide hotbar plus its tap slop and a gutter between thumbs.
	var width := minf(unit * 1.64, (view.x - 548) * .25)
	var rows := [["jump", "guard"], ["attack", "use"], ["interact", "rotate"]]
	for row in rows.size():
		for col in 2:
			var pos := view - Vector2(18 + (width + 7) * (2 - col), 18 + (unit + 7) * (row + 1))
			zones[rows[row][col]] = Rect2(pos, Vector2(width, unit))
	if settings.get("touch/left_handed", false):
		for action in zones:
			zones[action].position.x = view.x - zones[action].end.x
	var step := minf(unit * 1.32, (view.x / 2 - 108) / MENUS.size())
	for i in MENUS.size():
		zones[MENUS[i]] = Rect2(12 + step * i, 12, step - 5, unit)
	zones.back = Rect2(view.x - 82, 8, 74, 46)
	zones.exit = Rect2(view * .5 + Vector2(-85, 12), Vector2(170, 54))
	canvas.queue_redraw()

func _paint() -> void:
	var center: Vector2 = zones.move.get_center()
	var radius: float = zones.move.size.x / 2
	var opacity := float(settings.get("touch/opacity", 65)) / 100
	var fill := Color(Color("1a1720"), opacity)
	var rim := Color(Color("e5bc73"), opacity)
	if modal:
		if pause_open:
			canvas.draw_rect(get_viewport().get_visible_rect(), fill)
			_draw_button("exit", fill, rim)
		_draw_button("back", fill, rim)
		return
	canvas.draw_circle(center, radius, fill)
	var edge := Color("ffcf68") if sprinting else rim
	canvas.draw_arc(center, radius, 0, TAU, 48, edge, 5 if sprinting else 2, true)
	var label := center + Vector2(-radius, -radius - 12)
	var hint := "SPRINT" if sprinting else "Sprint ↗"
	var ink := edge if sprinting else Color("fff0ce")
	canvas.draw_string_outline(ThemeDB.fallback_font, label, hint, HORIZONTAL_ALIGNMENT_LEFT, radius, 12, 3, Color.BLACK)
	canvas.draw_string(ThemeDB.fallback_font, label, hint, HORIZONTAL_ALIGNMENT_LEFT, radius, 12, ink)
	for direction in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
		var point: Vector2 = center + direction * radius * .85
		var side: Vector2 = direction.orthogonal() * 6
		canvas.draw_polyline(PackedVector2Array([point - side, point + direction * 6, point + side]), rim, 3)
	canvas.draw_circle(center + player.touch_move * radius * .65, radius * .32, rim)
	for action in LABELS:
		if action not in ["back", "exit"]: _draw_button(action, fill, rim)

func _draw_button(action: String, fill: Color, rim: Color) -> void:
	var rect: Rect2 = zones[action]
	var pressed := fingers.find_key(action) != null
	canvas.draw_rect(rect, Color("8d5528") if pressed else fill)
	canvas.draw_rect(rect.grow(-1), Color.WHITE if pressed else rim, false, 2)
	var font := ThemeDB.fallback_font
	var text: String = LABELS[action]
	if action == "use" and show_drink: text = "Drink"
	var px := 15
	while px > 10 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > rect.size.x - 5: px -= 1
	var base := rect.position + Vector2(0, (rect.size.y + font.get_ascent(px) - font.get_descent(px)) / 2).round()
	canvas.draw_string_outline(font, base, text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, px, 3, Color.BLACK)
	canvas.draw_string(font, base, text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, px, Color("fff0ce"))

func _cancel() -> void:
	if is_instance_valid(world): world._drink.cancel()
	for action in fingers.values():
		_release(action, true)
	fingers.clear()
	canvas.queue_redraw()

func _release(action: String, canceled: bool) -> void:
	match action:
		"use" when drink_slot >= 0:
			var inv := world._inventory
			if not canceled and inv.selected_index() == drink_slot and inv.selected_id() == drink_id:
				world._drink.begin(world._living)
			drink_slot = -1
		"move":
			player.touch_move = Vector2.ZERO
			_sprint(false)
		"jump": Input.action_release(action)
		"guard": _guard(false)
		"attack", "use":
			if canceled: world._cancel_world_input()
			else: _button(action, false)

func _sprint(active: bool) -> void:
	if sprinting == active: return
	sprinting = active
	if active: Input.action_press("sprint")
	else: Input.action_release("sprint")

func _guard(down: bool) -> void:
	# LivingWorld polls the bound key, not an InputMap action.
	if down: guard_key = Bindings.key("guard")
	var event := InputEventKey.new()
	event.keycode = guard_key
	event.pressed = down
	Input.parse_input_event(event)

func _pickup() -> void:
	# LivingWorld distinguishes taking a station from opening it by polling Shift.
	var shifted := Input.is_key_pressed(KEY_SHIFT)
	var interact := Bindings.key("interact")
	for code in [KEY_SHIFT, interact, -interact, -KEY_SHIFT]:
		if shifted and absi(code) == KEY_SHIFT: continue
		var event := InputEventKey.new()
		event.keycode = absi(code)
		event.pressed = code > 0
		event.shift_pressed = code != -KEY_SHIFT
		Input.parse_input_event(event)

func _button(action: String, down: bool) -> void:
	# Reuse world attack/archery/place logic without injecting a GUI click.
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT if action == "attack" else MOUSE_BUTTON_RIGHT
	event.shift_pressed = action == "attack" # Rotate has its own button.
	event.pressed = down
	world._unhandled_input(event)

func _key(code: int) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	get_viewport().push_input(event, true)

func _press(id: int, point: Vector2) -> void:
	if fingers.has(id):
		_release(fingers[id], true)
		fingers.erase(id)
	for i in world.hud._hot_slots.size():
		if world.hud._hot_slots[i].bg.get_global_rect().grow(2).has_point(point):
			_key(KEY_1 + i)
			return
	var action := "look"
	for name_key in zones:
		if name_key in ["back", "exit"]: continue
		if zones[name_key].has_point(point):
			action = name_key
			break
	if fingers.find_key(action) != null: return
	fingers[id] = action
	match action:
		"jump": Input.action_press(action)
		"guard": _guard(true)
		"use" when world._inventory.selected_id() in preload("res://scripts/sustenance.gd").POTIONS:
			drink_slot = world._inventory.selected_index()
			drink_id = world._inventory.selected_id()
		"attack", "use": _button(action, true)
		"pickup": _pickup()
		"pause": back()
		"inventory", "craft", "map", "character", "rotate", "interact":
			_key(Bindings.key(action))
			_sync_modal()

func _input(event: InputEvent) -> void:
	if not (event is InputEventScreenTouch or event is InputEventScreenDrag): return
	_sync_modal()
	if modal:
		if event is InputEventScreenTouch and event.pressed and not event.canceled:
			if zones.back.has_point(event.position):
				get_viewport().set_input_as_handled()
				back()
			elif pause_open and zones.exit.has_point(event.position):
				get_viewport().set_input_as_handled()
				get_tree().paused = false
				world.return_to_menu()
		return
	var id: int = event.index
	if event is InputEventScreenTouch:
		if event.pressed and not event.canceled:
			_press(id, event.position)
		else:
			var off_drink: bool = drink_slot >= 0 and fingers.get(id) == "use" and not zones.use.has_point(event.position)
			_release(fingers.get(id, ""), event.canceled or off_drink)
			fingers.erase(id)
	elif fingers.get(id) == "look":
		var motion: Vector2 = event.relative
		if settings.get("touch/invert_y", false): motion.y *= -1
		player.touch_look(motion * (PI / get_viewport().get_visible_rect().size.y) * float(settings.get("touch/sensitivity", 100)) / 100)
	if fingers.get(id) == "move":
		var delta: Vector2 = event.position - zones.move.get_center()
		var radius: float = zones.move.size.x * .5
		# Separate thresholds keep small thumb movements from toggling sprint.
		_sprint(delta.length() >= radius * (.68 if sprinting else .86))
		var offset := delta / (radius * .66)
		player.touch_move = offset.limit_length() if offset.length() > .14 else Vector2.ZERO
	canvas.queue_redraw()
	get_viewport().set_input_as_handled()
