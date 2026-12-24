extends Control

const PanelTheme = preload("res://scripts/panel_style.gd")
const Ink = preload("res://scripts/map_ink.gd")
const B = Blocks.Id
const INK := Color("171720")
const GOLD := Color("deb875")
const PALETTE := {
	B.GRASS: Color("799655"), B.DIRT: Color("936743"), B.WATER: Color("397ea9"),
	B.LOG: Color("304f39"), B.LEAF: Color("335c3d"), B.SAND: Color("debb76"),
	B.GRAVEL: Color("ffe2a1"), B.COBBLESTONE: Color("c7bba4"), B.PLANKS: Color("b77f49"),
	B.OAK_SHINGLES: Color("913e2e"), B.THATCH: Color("da8436"), B.BRICK: Color("cb5842"),
	B.ASHLAR: Color("dfddcc"), B.STONE_BRICKS: Color("74748b"), B.AIR: INK
}

static func sample(terrain: Image, u: int, v: int, region: Dictionary, x: int, z: int, last_height: int) -> int:
	var y := WorldGen.column_height(region,x & 255,z & 255)
	var id := WorldGen.block_at(region,x & 255,y,z & 255)
	if Blocks.is_plant(id) and y > 0:
		y -= 1
		id = WorldGen.block_at(region,x & 255,y,z & 255)
	var tint: Color = PALETTE.get(id,Color("94928b"))
	if last_height >= 0 and y != last_height:
		tint = tint.lightened(.17) if y > last_height else tint.darkened(.25)
	terrain.set_pixel(u,v,tint)
	return y

var dungeon := preload("res://scripts/dungeon_chart.gd").new()
var center: Vector2
var player: Vector2
var heading: Vector2
var zoom := 3.0
var extent: Rect2
var terrain_bounds: Rect2
var markers := {}
var selected := ""
var tracked := ""
var tiles := {}
var pages := {}
var roads: Array[PackedVector2Array] = []
var bridges: Array[PackedVector2Array] = []
var paper: ImageTexture
var sites := {}
var vaults := {}
var _pending: Array[Vector2i] = []
var _row := 0
var _image := Image.create(256,256,false,Image.FORMAT_RGBA8)
var _world: WorldRoot
var _dragging := false
var _press := Vector2.INF
var draft := Vector2.INF
signal tapped(point: Vector2)

const Cycle = preload('res://scripts/vault_cycle.gd')
const CLEARED := Color('69ffd0')

static func draw_check(canvas: Control, at: Vector2) -> void:
	canvas.draw_circle(at,10,INK,true,-1,true)
	canvas.draw_polyline(PackedVector2Array([at+Vector2(-5,0),at+Vector2(-1,4),at+Vector2(6,-4)]),CLEARED,3,true)

func _ready() -> void:
	clip_contents = true
	texture_filter = TEXTURE_FILTER_NEAREST
	set_process(false)
	get_window().focus_exited.connect(cancel_drag)

func begin(world: WorldRoot) -> void:
	_world = world
	var p := world.player.global_position
	player = Vector2(p.x,p.z)
	heading = Vector2.UP.rotated(-world.player.view_yaw)
	if dungeon.update(world,true):
		var view := Rect2(Vector2(dungeon.entry),Vector2.ONE).expand(player)
		for room in dungeon.rooms: view = view.expand(Vector2(room))
		view = view.grow(11)
		zoom = minf(14,minf(size.x/view.size.x,size.y/view.size.y))
		center = view.get_center()
		queue_redraw()
		return
	extent = Rect2(player, Vector2.ZERO)
	recenter()
	if not paper: paper = Ink.paper()
	var book: Dictionary = world._living.wayfinder.atlas(world._living)
	for key in book:
		extent = extent.merge(Rect2(Vector2(key)*256,Vector2(256,256)))
		pages[key] = ImageTexture.create_from_image(book[key])
	# Read only the paused world's nearest nine regions and existing site plans.
	var cell := Vector2i((player/256).floor())
	for offset in [Vector2i.ZERO,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN,
			Vector2i(-1,-1),Vector2i(1,-1),Vector2i(-1,1),Vector2i(1,1)]:
		var key: Vector2i = cell + offset
		var rd = world.regions.get(key)
		if not rd is Dictionary or not rd.has("heightmap") or not rd.has("blocks"): continue
		_trace(rd,key)
		extent = extent.merge(Rect2(Vector2(key)*256,Vector2(256,256)))
		_pending.push_back(key)
		var plan:Dictionary=world._living.vaults.plans.get(key,{})
		if not plan.is_empty():
			var cleared := Cycle.death_day(world._living.state,Cycle.prefix(key)) > 0
			vaults[key] = {'entry':plan.entry,'tier':plan.tier,'completed':cleared}
		var site: Dictionary = world._living.sites.get(key,{})
		if site.get("town",false) or site.get("hamlet",false): sites[key] = site
	terrain_bounds = extent
	reload_marks()
	set_process(not _pending.is_empty())

func reload_marks() -> void:
	var live = _world._living
	markers.clear()
	extent = terrain_bounds
	for m in live.wayfinder.markers(live):
		markers[m.id] = m
		extent = extent.expand(m.pos)
	tracked = live.wayfinder.tracked(live)


# Keep the local map's advance notice of vault difficulty and nearby towns.
# Once visited, the Wayfinder entry replaces that preview, including its hit area.
func _landmarks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id in markers:
		var m: Dictionary = markers[id]
		if id == selected or id == tracked: out.push_front(m)
		else: out.append(m)
	for key in vaults:
		if markers.has("vault/"+str(key)): continue
		var entry: Vector3i = vaults[key].entry
		var point := Vector2(key)*256+Vector2(entry.x+.5,entry.z+.5)
		out.append({id="",kind="vault",pos=point,label="Vault %d/5" % vaults[key].tier})
	for key in sites:
		var site: Dictionary = sites[key]
		var kind := "town" if site.get("town",false) else "hamlet"
		if markers.has(kind+"/"+str(key)): continue
		var point := Vector2(key)*256+Vector2(site.center.x+.5,site.center.z+.5)
		var title := "Royal city" if site.get("city",false) else "Hamlet" if kind == "hamlet" else ("Castle town" if site.keep else "Town")
		out.append({id="",kind=kind,pos=point,label=title})
	return out

# Fan out companions and clustered discoveries around their actual coordinates.
# The leader points to the destination, never a displaced navigation target.
func layout_marks() -> Array[Dictionary]:
	var view := Rect2(Vector2.ZERO,size)
	var here := size*.5+(player-center)*zoom
	var taken: Array[Rect2] = [Rect2(here-Vector2(16,16),Vector2(32,32)),
		Rect2(size.x-122,0,122,122),Rect2(0,size.y-45,274,45),Rect2(size-Vector2(179,58),Vector2(179,58))]
	if not _pending.is_empty(): taken.append(Rect2(0,0,202,44))
	var laid: Array[Dictionary] = []
	for source in _landmarks():
		var tip: Vector2 = size*.5+(source.pos-center)*zoom
		if not view.has_point(tip): continue
		var m := source.duplicate()
		m.tip = tip
		m.cleared = m.kind == "vault" and Cycle.completed_at(_world._living.state,m.pos)
		if m.cleared: m.label += "  Cleared"
		for i in 25:
			var offset := Vector2.ZERO if i == 0 else Vector2.UP.rotated((i-1)*TAU/8)*ceilf(i/8.0)*46
			var at := (tip+offset).round()
			var box := Rect2(at-Vector2(18,18),Vector2(36,36))
			if not view.encloses(box) or _blocked(box,taken): continue
			m.at = at
			taken.append(box)
			laid.append(m)
			break
	# Reserve all icons before laying out text; never cover the player or another name.
	for m in laid:
		var width := ThemeDB.fallback_font.get_string_size(m.label,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x + 20
		var side := 1 if m.at.y > here.y else -1
		for offset in [Vector2(0,side*40),Vector2(0,-side*40),Vector2(27+width*.5,0),Vector2(-27-width*.5,0)]:
			var box := Rect2(m.at+offset-Vector2(width*.5,14),Vector2(width,28))
			if not view.grow(-5).encloses(box) or _blocked(box,taken): continue
			m.box = box
			taken.append(box.grow(3))
			break
	return laid

func _blocked(box: Rect2, taken: Array[Rect2]) -> bool:
	for other in taken:
		if other.intersects(box): return true
	return false

func pick(point: Vector2) -> String:
	var screen := size*.5+(point-center)*zoom
	var closest := ""
	var best := 23.0
	for m in layout_marks():
		if not m.id: continue
		if m.has("box") and m.box.has_point(screen): return m.id
		var distance := screen.distance_to(m.at)
		if distance < best:
			closest = m.id
			best = distance
	if closest != "": return closest
	for id in markers:
		var distance := point.distance_to(markers[id].pos)*zoom
		if distance < best:
			closest = id
			best = distance
	return closest

func clear() -> void:
	set_process(false)
	cancel_drag()
	_pending.clear()
	_row = 0
	tiles.clear()
	pages.clear()
	roads.clear()
	bridges.clear()
	markers.clear()
	tracked = ""
	sites.clear()
	vaults.clear()
	_world = null

# Eight scanlines per frame. Upload strips in batches, never resample on pan.
func _process(_dt: float) -> void:
	var key := _pending[0]
	var region: Dictionary = _world.regions[key]
	if _row == 0: _image.fill(Color.TRANSPARENT)
	for z in range(_row,_row+8):
		var height := -1
		for x in 256: height = sample(_image,x,z,region,x,z,height)
	_row += 8
	if _row % 32 != 0: return
	if _row == 32: tiles[key] = ImageTexture.create_from_image(_image)
	else: tiles[key].update(_image)
	if _row == 256:
		_pending.pop_front()
		_row = 0
		set_process(not _pending.is_empty())
	queue_redraw()

func overview() -> void:
	center = extent.get_center()
	zoom = _fit_zoom()
	queue_redraw()

func _fit_zoom() -> float:
	var scale_xy := (size-Vector2(274,128))/extent.size.max(Vector2(256,256))
	return minf(scale_xy.x,scale_xy.y)

func recenter() -> void:
	if not dungeon.inside: zoom = 3.0
	center = player
	queue_redraw()

func pan(pixels: Vector2) -> void:
	if dungeon.inside:
		center = (center+pixels/zoom).clamp(Vector2(dungeon.bounds.position),Vector2(dungeon.bounds.end))
		queue_redraw()
		return
	var bounds := extent.grow(256)
	center = (center+pixels/zoom).clamp(bounds.position,bounds.end)
	queue_redraw()

func zoom_by(factor: float, focus := Vector2.ZERO) -> void:
	var old := zoom
	if not dungeon.inside and zoom*factor <= _fit_zoom():
		overview()
		return
	zoom = clampf(zoom*factor,4,24) if dungeon.inside else minf(zoom*factor,12)
	pan(focus*(zoom/old-1))

func cancel_drag() -> void:
	_dragging = false
	_press = Vector2.INF

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and _press.is_finite() and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		if not _dragging and e.position.distance_to(_press) >= 7:
			_dragging = true
			pan(_press - e.position)
		elif _dragging:
			pan(-e.relative)
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_press = e.position
				_dragging = false
			else:
				if not dungeon.inside and not _dragging and not e.canceled \
						and e.position.distance_to(_press) < 7 and get_rect().has_point(position + e.position):
					tapped.emit(center + (e.position - size*.5)/zoom)
				cancel_drag()
		elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			zoom_by(1.25 if e.button_index == MOUSE_BUTTON_WHEEL_UP else .8,e.position-size*.5)
	accept_event()

func _tag(at: Vector2, text: String, tint := GOLD) -> void:
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x + 20
	var box := Rect2((at-Vector2(width*.5,14)).round(),Vector2(width,28))
	draw_rect(box,PanelTheme.BASE)
	draw_string(font,box.position+Vector2(0,20),text,HORIZONTAL_ALIGNMENT_CENTER,width,17,tint)

func _draw() -> void:
	var mid := size*.5
	var origin := mid-center*zoom
	var here := origin+player*zoom
	if dungeon.inside:
		dungeon.draw(self,origin,zoom,player,false)
		var index := 1
		for clue in dungeon.seals.values():
			var text := "%d   %s" % [index,"Seal lit" if clue == "Lit" else clue]
			_tag(Vector2(145,index*34-8),text,dungeon.LIT if clue == "Lit" else dungeon.SEAL)
			index += 1
	else:
		_draw_surface(origin)
		if draft.is_finite(): Ink.medallion(self,origin+draft*zoom,"pin",true,false)
	_draw_key(here)

# Preserve the road even where leaves obscure the heightmap. Trace timber as
# a separate run so a river crossing never looks like gravel or open water.
func _trace(region: Dictionary, cell: Vector2i) -> void:
	for route in region.get("king_roads",[]):
		if not route is PackedVector3Array or route.size() < 2: continue
		var path := PackedVector2Array()
		var deck := PackedVector2Array()
		for p: Vector3 in route:
			var pos := Vector2(p.x,p.z)
			path.append(pos)
			var local := Vector2i(pos.floor()) - cell*256
			if WorldGen.block_at(region,local.x,floori(p.y)-1,local.y) == B.PLANKS:
				deck.append(pos)
			elif not deck.is_empty():
				bridges.append(deck)
				deck = PackedVector2Array()
		if not deck.is_empty(): bridges.append(deck)
		roads.append(path)

func _routes(origin: Vector2) -> void:
	draw_set_transform(origin,0,Vector2.ONE*zoom)
	for path in roads:
		draw_polyline(path,Color("673d24"),maxf(3/zoom,1.5),true)
		draw_polyline(path,Color("fff0bc"),maxf(1.6/zoom,1.1),true)
	for deck in bridges:
		var width := maxf(4.5/zoom,3)
		if deck.size() == 1:
			draw_circle(deck[0],width*.5,PALETTE[B.PLANKS])
			continue
		draw_polyline(deck,Color("44241e"),width,true)
		draw_polyline(deck,PALETTE[B.PLANKS],width*.62,true)
		if zoom < 2: continue
		for i in range(1,deck.size(),2):
			var side: Vector2 = deck[i].direction_to(deck[i-1]).orthogonal()*width*.45
			draw_line(deck[i]-side,deck[i]+side,Color("ffdb96"),.42,true)
	draw_set_transform(Vector2.ZERO)

func _terrain(layer: Dictionary, origin: Vector2) -> void:
	var view := Rect2(Vector2.ZERO,size)
	for cell in layer:
		var corner := origin + Vector2(cell)*256*zoom
		var tile := Rect2(corner,Vector2.ONE*256*zoom)
		if view.intersects(tile): draw_texture_rect(layer[cell],tile,false)

func _draw_surface(origin: Vector2) -> void:
	draw_texture_rect(paper,Rect2(Vector2.ZERO,size),false)
	var step := 64*zoom
	while step < 64: step *= 2
	var grid := origin.posmod(step)
	for i in ceili(size.x/step):
		var x := grid.x+i*step
		draw_line(Vector2(x,0),Vector2(x,size.y),Color("77513939"))
	for i in ceili(size.y/step):
		var y := grid.y+i*step
		draw_line(Vector2(0,y),Vector2(size.x,y),Color("77513939"))
	_terrain(pages,origin)
	_terrain(tiles,origin)
	_routes(origin)
	# A dashed bearing across blank parchment, never a surveyed road. Bound
	# the stroke length before dashing when a player zooms in far from home.
	if selected.begins_with('writ/') and markers.has(selected):
		var start:Vector2=origin+player*zoom
		var goal:Vector2=origin+markers[selected].pos*zoom
		var view:=Rect2(Vector2.ZERO,size)
		if view.has_point(start) and view.has_point(goal) and start.distance_to(goal)>85:
			var dir:=start.direction_to(goal)
			draw_dashed_line(start+dir*24,goal-dir*28,Color('342126'),5,10)
			draw_dashed_line(start+dir*24,goal-dir*28,Color('7ef7d9'),2,10)
	var marks := layout_marks()
	for m in marks:
		if m.tip.distance_to(m.at) > 18:
			draw_line(m.tip,m.at,INK,3,true)
			draw_line(m.tip,m.at,GOLD,1,true)
			draw_circle(m.tip,3,INK)
	for m in marks:
		var chosen: bool = m.id != "" and m.id == selected
		var target: bool = m.id != "" and m.id == tracked
		Ink.medallion(self,m.at,m.kind,chosen,target)
		if m.cleared: draw_check(self,m.at+Vector2(13,-11))
		if m.has("box"): _tag(m.box.get_center(),m.label,CLEARED if target or m.cleared else PanelTheme.IVORY)

func _draw_key(here: Vector2) -> void:
	var side := heading.orthogonal()*10
	var tail := here-heading*10
	var arrow := PackedVector2Array([here+heading*17,tail+side,here-heading*5,tail-side,here+heading*17])
	draw_colored_polygon(arrow,Color.WHITE)
	draw_polyline(arrow,INK,3,true)
	Ink.compass(self,Vector2(size.x-66,65))
	_tag(Vector2(126,size.y-24),"Center   X %d    Z %d" % [floori(center.x),floori(center.y)],PanelTheme.IVORY)
	if not _pending.is_empty(): _tag(Vector2(110,26),"Charting terrain…")
	var blocks := 8
	while blocks*zoom < 64: blocks *= 2
	var length := blocks*zoom
	var end := size-Vector2(maxf(24,65-length*.5),18)
	_tag(end-Vector2(length*.5,19),"%d blocks" % blocks,PanelTheme.IVORY)
	# The parchment itself is gold, so the scale needs its own ink backing.
	draw_line(end-Vector2(length+2,0),end+Vector2(2,0),INK,6)
	draw_line(end-Vector2(length,0),end,GOLD,3)
	draw_rect(Rect2(Vector2.ZERO,size),PanelTheme.TRIM,false,2)