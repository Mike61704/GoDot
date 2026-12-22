extends Control

const PanelTheme = preload("res://scripts/panel_style.gd")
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
var tiles := {}
var sites := {}
var vaults := {}
var _pending: Array[Vector2i] = []
var _row := 0
var _image := Image.create(256,256,false,Image.FORMAT_RGBA8)
var _world: WorldRoot
var _dragging := false

const Cycle = preload('res://scripts/vault_cycle.gd')
const CLEARED := Color('69ffd0')

static func draw_check(canvas: Control, at: Vector2) -> void:
	canvas.draw_circle(at,10,INK,true,-1,true)
	canvas.draw_polyline(PackedVector2Array([at+Vector2(-5,0),at+Vector2(-1,4),at+Vector2(6,-4)]),CLEARED,3,true)

func _ready() -> void:
	clip_contents = true
	texture_filter = TEXTURE_FILTER_NEAREST
	set_process(false)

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
	zoom = 3.0
	recenter()
	# Read only the paused world's nearest nine regions and existing site plans.
	var cell := Vector2i((player/256).floor())
	for offset in [Vector2i.ZERO,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN,
			Vector2i(-1,-1),Vector2i(1,-1),Vector2i(-1,1),Vector2i(1,1)]:
		var key: Vector2i = cell + offset
		if not world.regions.has(key): continue
		_pending.push_back(key)
		var plan:Dictionary=world._living.vaults.plans.get(key,{})
		if not plan.is_empty():
			var cleared := Cycle.death_day(world._living.state,Cycle.prefix(key)) > 0
			vaults[key] = {'entry':plan.entry,'tier':plan.tier,'completed':cleared}
		var site: Dictionary = world._living.sites.get(key,{})
		if site.get("town",false) or site.get("hamlet",false): sites[key] = site
	set_process(not _pending.is_empty())

func clear() -> void:
	set_process(false)
	_dragging = false
	_pending.clear()
	_row = 0
	tiles.clear()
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

func recenter() -> void:
	center = player
	queue_redraw()

func pan(pixels: Vector2) -> void:
	if dungeon.inside:
		center = (center+pixels/zoom).clamp(Vector2(dungeon.bounds.position),Vector2(dungeon.bounds.end))
		queue_redraw()
		return
	var cell := (player/256).floor()
	center = (center+pixels/zoom).clamp((cell-Vector2.ONE)*256,(cell+Vector2.ONE*2)*256)
	queue_redraw()

func zoom_by(factor: float, focus := Vector2.ZERO) -> void:
	var old := zoom
	zoom = clampf(zoom*factor,4,24) if dungeon.inside else clampf(zoom*factor,.65,12)
	pan(focus*(zoom/old-1))

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and _dragging and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		pan(-e.relative)
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT: _dragging = e.pressed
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
		_draw_surface(origin,here)
	_draw_key(here)

func _draw_surface(origin: Vector2, here: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("132831"))
	var step := 64*zoom
	var grid := origin.posmod(step)
	for i in ceili(size.x/step):
		var x := grid.x+i*step
		draw_line(Vector2(x,0),Vector2(x,size.y),PanelTheme.BAND)
	for i in ceili(size.y/step):
		var y := grid.y+i*step
		draw_line(Vector2(0,y),Vector2(size.x,y),PanelTheme.BAND)
	for key in tiles:
		var corner := origin+Vector2(key)*256*zoom
		draw_texture_rect(tiles[key],Rect2(corner,Vector2.ONE*256*zoom),false)
	for key in vaults:
		var entry:Vector3i=vaults[key].entry
		var at:=origin+(Vector2(key)*256+Vector2(entry.x+.5,entry.z+.5))*zoom
		var caption := "Vault %d/5" % vaults[key].tier
		var away := Vector2.UP if here.y > at.y else Vector2.DOWN
		if vaults[key].completed:
			draw_check(self,at)
			_tag(at+away*30,caption+"   Cleared",CLEARED)
		else:
			draw_circle(at,8,INK)
			draw_arc(at,5,0,TAU,16,Color('eb8564'),3)
			_tag(at+away*24,caption)
	for key in sites:
		var site: Dictionary = sites[key]
		var point := origin+(Vector2(key)*256+Vector2(site.center.x+.5,site.center.z+.5))*zoom
		var title := "Royal city" if site.get("city",false) else "Hamlet" if site.get("hamlet",false) else ("Castle town" if site.keep else "Town")
		var direction := Vector2.UP if here.y >= point.y else Vector2.DOWN
		draw_line(point,point+direction*30,GOLD,2)
		draw_circle(point,7,INK)
		draw_circle(point,5,GOLD)
		_tag(point+direction*36,title)

func _draw_key(here: Vector2) -> void:
	var side := heading.orthogonal()*10
	var tail := here-heading*10
	var arrow := PackedVector2Array([here+heading*17,tail+side,here-heading*5,tail-side,here+heading*17])
	draw_colored_polygon(arrow,Color.WHITE)
	draw_polyline(arrow,INK,3,true)
	var compass := Vector2(size.x-66,65)
	draw_circle(compass,53,PanelTheme.BASE)
	draw_arc(compass,52,0,TAU,64,GOLD,1,true)
	for i in 4:
		var d := Vector2.UP.rotated(i*PI*.5)
		draw_colored_polygon(PackedVector2Array([compass+d*24,compass+d.orthogonal()*5,compass-d.orthogonal()*5]),GOLD if i==0 else PanelTheme.SOFT)
		draw_string(ThemeDB.fallback_font,compass+d*37+Vector2(-12,6),"NESW"[i],HORIZONTAL_ALIGNMENT_CENTER,24,17,GOLD)
	_tag(Vector2(126,size.y-24),"Center   X %d    Z %d" % [floori(center.x),floori(center.y)],PanelTheme.IVORY)
	if not _pending.is_empty(): _tag(Vector2(110,26),"Charting terrain…")
	var blocks := 16 if zoom >= 4 else (32 if zoom >= 2 else 64)
	var length := blocks*zoom
	var end := size-Vector2(maxf(24,65-length*.5),18)
	_tag(end-Vector2(length*.5,19),"%d blocks" % blocks,PanelTheme.IVORY)
	draw_line(end-Vector2(length,0),end,GOLD,3)
	draw_rect(Rect2(Vector2.ZERO,size),PanelTheme.TRIM,false,2)
