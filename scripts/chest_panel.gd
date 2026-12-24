extends CanvasLayer

signal closed

const PanelTheme = preload("res://scripts/panel_style.gd")

const Store = preload("res://scripts/chest_store.gd")
const GOLD := PanelTheme.GOLD
const SOFT := PanelTheme.SOFT

var live
var key: String
var container_id: int
var hud
var inv: PlayerInventory
var cells: Array[Dictionary] = []
var source: Dictionary = {}
var preview: Dictionary
var status: Label
var hover: Label
var usage: Label
var card := Control.new()

func open(host, storage_key: String) -> void:
	live = host
	key = storage_key
	hud = get_parent()
	inv = live.world._inventory
	layer = 85
	var veil := ColorRect.new()
	veil.color = PanelTheme.VEIL
	veil.mouse_force_pass_scroll_events = false
	add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(card)
	card.size = Vector2(1044,444 if hud.touch_ui else 594)
	card.mouse_force_pass_scroll_events = false
	get_viewport().size_changed.connect(_fit)
	get_window().focus_exited.connect(_cancel)
	_fit()
	PanelTheme.frame(card)
	var close := PanelTheme.nav(card,"Esc   Close",closed.emit,894,124,"Close")
	if hud.touch_ui:
		close.text = "Close"
		# Reserve the top-right corner for the gameplay Back overlay.
		close.position = Vector2(780,10)
		close.size.y = 54
	var header := 66 if hud.touch_ui else 98
	var grid := 96 if hud.touch_ui else 141
	var step := 64 if hud.touch_ui else 70
	var belt := 320 if hud.touch_ui else 412

	var wolf := key == Store.WOLF
	container_id = 0 if wolf else int(live.decor.records[key][0])
	if container_id in Store.HOME_IDS:
		var home := PanelTheme.nav(card,"Set home",_set_home,630 if hud.touch_ui else 744,136,"SetHome")
		home.position.y = close.position.y
		home.size.y = close.size.y
	var cart := container_id == 639
	var what := "Pack" if wolf else ("Cargo" if cart else "Chest")
	var storage := PanelTheme.nav(card,"Sort " + what, _sort.bind(true),205,158,"SortStorage")
	var bag := PanelTheme.nav(card,"Sort Backpack", _sort.bind(false),446,168,"SortBag")
	for button in [storage,bag]:
		button.position.y = close.position.y
		button.size.y = close.size.y
		button.disabled = inv.is_creative()
		if not hud.touch_ui: button.tooltip_text = "Combine stacks and sort by type. Hotbar stays in place."
	_label("Wolf pack" if wolf else ("Minecart" if cart else "Storage"),28,12,31,PanelTheme.IVORY)
	_label("COMPANION" if wolf else ("CARGO" if cart else "CHEST"),30,header,18,GOLD)
	usage = _label("",328,header,17,SOFT)
	PanelTheme.strip(card,424,header,1,card.size.y-header-84,PanelTheme.LINE)
	_label("BACKPACK",446,header,18,GOLD)
	_label("HOTBAR",446,290 if hud.touch_ui else 372,18,GOLD)
	if not hud.touch_ui: _label("1 - 9",972,372,17,SOFT)
	for i in Store.CAPACITY:
		_slot(true,i,Vector2(30+64*(i%6),grid+step*floori(i/6.0)))
	for i in Store.CARRY:
		var y := belt if i < 9 else grid+step*floori((i-9)/9.0)
		_slot(false,i,Vector2(446+64*(i%9),y))
	hover = _label("",446,490,18,PanelTheme.IVORY)
	status = _label("",30,398 if hud.touch_ui else 550,18,SOFT)
	if hud.touch_ui:
		hover.position = Vector2(30,356)
		hover.size.x = 390
		hover.clip_text = true
	preview = hud._slot_widget(card,Vector2.ZERO,54)
	preview.bg.hide()
	preview.lbl.add_theme_font_size_override("font_size",17)
	_refresh()

func _sort(container: bool) -> void:
	if not visible or not source.is_empty() or inv.is_creative(): return
	var ok := Store.sort_by_type(live,key,container_id,container)
	_refresh()
	hover.text = ""
	var target := "Storage" if container else "Backpack"
	if key == Store.WOLF and container: target = "Wolf pack"
	status.text = target + " sorted by type. Hotbar unchanged." if ok else "Cannot sort. Check your reach and try again."
	preload("res://scripts/play_audio.gd").emit(self,"ui.confirm" if ok else "ui.error")

func _set_home() -> void:
	var record: Array = live.decor.records.get(key,[])
	if record.is_empty() or int(record[0]) != container_id or live.decor.target(live.world.player.get_node_or_null("Camera3D")) != key:
		status.text = "Cannot set home. Move closer and face the chest."
	elif preload("res://scripts/home_spawn.gd").bind_home(live,key):
		status.text = "Home set. You will respawn beside this chest."
	else:
		status.text = "Cannot set home. Clear a safe space beside the chest."

func _fit() -> void:
	var viewport := get_viewport().get_visible_rect().size
	var factor := minf(viewport.x/1070, viewport.y/640)
	if hud.touch_ui: factor = minf(viewport.x/1060,viewport.y/450)
	card.scale = Vector2.ONE * factor
	card.position = (viewport - card.size * factor) * .5

func _label(text: String, x: int, y: int, font_size: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.position = Vector2(x,y)
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",tint)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(label)
	return label

func _slot(chest: bool, index: int, pos: Vector2) -> void:
	var cell: Dictionary = hud._slot_widget(card,pos,58)
	cell.chest = chest
	cell.index = index
	cell.bg.name = ("Chest" if chest else "Bag") + str(index)
	cell.bg.color = Color("28474d") if not chest and index < 9 else Color("1b3039")
	cell.lbl.add_theme_font_size_override("font_size",18)
	cell.sel.get_theme_stylebox("panel").border_color = GOLD
	cells.append(cell)

func _refresh() -> void:
	var chest := Store.slots(live,key)
	var bag := inv.snapshot_slots()
	usage.text = "%d / %d" % [chest.size()-chest.count({}), chest.size()]
	for cell in cells:
		cell.stack = chest[cell.index] if cell.chest else bag[cell.index]
		hud._inv_paint_slot(cell,cell.stack,false)
	if inv.is_creative():
		status.text = "Creative: read-only. Switch to Survival to move items."
	elif hud.touch_ui:
		status.text = "Tap a stack to move it across. Drag to a specific slot to move or swap."
	else:
		status.text = "Drag a stack to move or swap it.     Shift + click to move it across."

func _at(point: Vector2) -> Dictionary:
	for cell in cells:
		if cell.bg.get_rect().has_point(point): return cell
	return {}

# A drag is only a preview. Never remove an item from its owner on press.
func _cancel() -> void:
	source = {}
	hud._inv_paint_slot(preview,{},false)

func _move(to_chest: bool, dest: int) -> void:
	var origin := source
	var expected: Dictionary = origin.stack
	var moved := Store.transfer(live,key,source.chest,source.index,to_chest,dest,expected)
	_cancel()
	_refresh()
	if moved: return
	if origin.stack != expected:
		status.text = "That stack changed. Select it again."
	elif key == Store.WOLF and not live.wolf_pack.can_access(live):
		status.text = "Move closer and face your wolf to transfer items."
	else:
		status.text = "No room in that slot." if dest >= 0 else "Not enough room for this stack."

func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventMouse: return
	var point: Vector2 = card.get_global_transform_with_canvas().affine_inverse() * event.position
	var cell := _at(point)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if not inv.is_creative(): _click(event,cell)
	preview.sw.position = point + Vector2(8,8)
	preview.lbl.position = point + Vector2(0,26)
	for w in cells:
		w.sel.visible = is_same(w,cell) or is_same(w,source)
	var id := int(cell.get("stack",{}).get("id",0))
	hover.text = PlayerInventory.item_name(id).capitalize() if id else ""

func _click(event: InputEventMouseButton, cell: Dictionary) -> void:
	if event.canceled:
		_cancel()
	elif event.pressed:
		if cell.is_empty() or cell.stack.is_empty(): return
		source = cell
		if event.shift_pressed:
			_move(not cell.chest,-1)
		else:
			hud._inv_paint_slot(preview,cell.stack,false)
	elif not source.is_empty():
		if hud.touch_ui and is_same(cell,source):
			_move(not source.chest,-1)
		elif cell.is_empty() or is_same(cell,source):
			_cancel()
		else:
			_move(cell.chest,cell.index)
