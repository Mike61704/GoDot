extends RefCounted
## One survey per HUD, shared by both maps. Only explored pixels survive a
## stream-out; never hold a vault root, region or actor alive.
const Vault = preload("res://scripts/deep_vault.gd")
const Run = preload("res://scripts/vault_run.gd")
const WALL := Color("978472")
const FLOOR := Color("384e60")
const DECK := Color("b68b49")
const LOWER := Color("223043")
const ROOM := Color("597988")
const EXIT := Color("ffcf70")
const SEAL := Color("e6a8ff")
const LIT := Color("69ffd0")
const GATE := Color("ff7057")
const DARK := Color("101823")
const HALF := 2 * Vault.STRIDE + 6
const STEPS := [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]

var inside := false
var hollow := false
var _trail := PackedVector2Array()
var _faults := PackedVector2Array()
var bounds: Rect2i
var entry: Vector2i
var gate: Vector2i
var rooms := {}
var seals := {}
var explored := {}
var _surveys := {}
var _image: Image
var _texture: ImageTexture
var _last := Vector2i.MAX
var _locked := false

var _mechanisms := -1
var _deck_cells := []

static func xz(p: Vector3i) -> Vector2i:
	return Vector2i(p.x,p.z)

func update(world: WorldRoot, force := false) -> bool:
	var pos := world.player.global_position
	var cell := Vector2i(floori(pos.x),floori(pos.z))
	var region := Vector2i(cell.x >> 8,cell.y >> 8)
	var live = world._living
	var v: Dictionary = live.vaults.active.get(region,{})
	inside = false
	hollow = false
	if 'writs' in live and world.regions.get(region) is Dictionary:
		var service=live.writs.field.hollows
		for id in service.caves:
			var job:Dictionary=live.writs.active(live).get(id,{})
			if job.is_empty() or not service.below(live,job): continue
			if _passage(world,cell,job,force): return true
	if v.is_empty() or not world.regions.has(region): return false
	var plan: Dictionary = v.plan
	var base := region * 256
	var start := base + xz(plan.entry)
	var delta := cell - start
	var depth := int(plan.entry.y) - int(plan.boss.y)
	var bottom := int(plan.boss.z) - int(plan.entry.z) + 10
	if delta.y < 1 or delta.y >= bottom or absi(delta.x) >= HALF: return false
	if delta.y < depth and absi(delta.x) > 1: return false
	var level := int(plan.entry.y) - mini(delta.y,depth)
	if pos.y >= plan.entry.y or pos.y < level-1 or pos.y >= level+4: return false
	inside = true
	entry = start
	gate = base + xz(plan.gate)
	bounds = Rect2i(start-Vector2i(HALF,1),Vector2i(2*HALF+1,bottom+2))
	if not _surveys.has(entry):
		_surveys[entry] = {"rooms":{},"explored":{}}
	rooms = _surveys[entry].rooms
	explored = _surveys[entry].explored
	var down:bool = v.has('bridge') and not v.bridge.collider.disabled and is_zero_approx(v.bridge.deck.rotation.x)
	var mechanisms:int = live.vaults.rune(live,v.key+'0') + 4*live.vaults.rune(live,v.key+'1') + 16*int(down)
	if not force and cell == _last and _locked == v.has("door") and mechanisms == _mechanisms: return true
	_mechanisms = mechanisms
	_deck_cells.clear()
	if down:
		for offset in [.5,1.5]:
			_deck_cells.append(xz(Vector3i((v.bridge.origin+v.bridge.dir*offset).floor())))
	_last = cell
	_locked = v.has("door")
	if not _locked:
		for dx in range(-1,2):
			var bar := gate+Vector2i(dx,0)
			if explored.get(bar) == GATE: explored[bar] = FLOOR
	_survey(world.regions[region],cell,plan.entry.y,depth)
	for room in plan.rooms + [plan.boss]:
		var at := base + xz(room)
		if at.distance_squared_to(cell) <= 16 and explored.get(at) == FLOOR:
			rooms[at] = true
	seals.clear()
	for i in plan.switches.size():
		var at := base + xz(plan.switches[i])
		var answer: int = live.vaults.answer(plan,i)
		var lit: bool = live.vaults.rune(live,v.key+str(i)) == answer
		if lit or rooms.has(at): seals[at] = "Lit" if lit else "What " + Run.CLUES[answer] + "?"
	_paint()
	return true

# Draw only the surveyors' marked route beyond sight. The rock and side
# passages come from the same nearby flood as the vault, at actual floor Y.
func _passage(world:WorldRoot,cell:Vector2i,q:Dictionary,force:bool) -> bool:
	var live=world._living
	var service=live.writs.field.hollows
	var mouth:=Vector3i(live.writs.point(q.route[1]).floor())
	var key:=xz(mouth)
	var region:=Rect2i(Vector2i(cell.x>>8,cell.y>>8)*256,Vector2i(256,256))
	var area:=Rect2i(key,Vector2i.ONE)
	for point in q.trail: area=area.expand(Vector2i(floori(point[0]),floori(point[2])))
	if not area.grow(12).has_point(cell): return false
	inside=true
	hollow=true
	var stamp:=hash([q.id,q.stage,q.cursor,q.get('latch',0)])
	if not force and cell==_last and stamp==_mechanisms: return true
	_last=cell
	_mechanisms=stamp
	entry=key
	bounds=area.grow(24).intersection(region)
	_locked=false
	_deck_cells.clear()
	var survey:=str(mouth)+str(bounds)
	if not _surveys.has(survey): _surveys[survey]={}
	explored=_surveys[survey]
	rooms={}
	seals={}
	_trail.clear()
	_faults.clear()
	for point in q.trail:
		var xy:=Vector2(point[0],point[2])
		_trail.append(xy)
		if point==q.trail.back(): rooms[Vector2i(xy.floor())]=true
	for f in service.caves[q.id].echo.faults: _faults.append(Vector2(f.at.x,f.at.z))
	if q.stage==1 and q.kind=='toll':
		seals[xz(Vector3i(service.stop(q).floor()))]='Amber • safe in'
		seals[xz(Vector3i(service.stop(q,1).floor()))]='Blue • safe out'
	elif q.stage!=3 or (q.kind!='toll' and q.cursor<q.trail.size()-1):
		seals[xz(Vector3i(service.destination(live,q).floor()))]=service.label(live,q)
	_survey(world.regions[Vector2i(cell.x>>8,cell.y>>8)],cell,mouth.y,0)
	_paint()
	return true

# Flood only the nearby connected floor. Don't see through walls, closed
# portcullises or across to natural caves on the other side of the shell.
func _survey(region: Dictionary, cell: Vector2i, top: int, depth: int) -> void:
	var frontier := [cell]
	var seen := {cell:true}
	for distance in 10:
		var next := []
		for point: Vector2i in frontier:
			var n := point.y-entry.y
			if not hollow and n < depth and absi(point.x-entry.x)>2: continue
			var y := top-clampi(n,0,depth)
			var x := point.x & 255
			var z := point.y & 255
			if _locked and point.y == gate.y and absi(point.x-gate.x)<=1:
				explored[point] = GATE
				continue
			var tint := FLOOR
			if Blocks.is_solid(WorldGen.block_at(region,x,y+1,z)):
				explored[point] = WALL
				continue
			if point in _deck_cells or Blocks.is_solid(WorldGen.block_at(region,x,y,z)):
				if Blocks.is_solid(WorldGen.block_at(region,x,y+2,z)):
					explored[point] = WALL
					continue
				tint = DECK
			elif not Blocks.is_solid(WorldGen.block_at(region,x,y-1,z)):
				if not Blocks.is_solid(WorldGen.block_at(region,x,y-2,z)):
					explored.erase(point)
					continue
				tint = LOWER
			explored[point] = tint
			for dir: Vector2i in STEPS:
				var neighbour := point+dir
				if (hollow or neighbour.y > entry.y) and bounds.has_point(neighbour) and not seen.has(neighbour):
					seen[neighbour] = true
					next.append(neighbour)
		frontier = next

func _paint() -> void:
	if not _image or _image.get_size() != bounds.size:
		_image = Image.create(bounds.size.x,bounds.size.y,false,Image.FORMAT_RGBA8)
		_texture = null
	_image.fill(Color.TRANSPARENT)
	for point: Vector2i in explored:
		_image.set_pixelv(point-bounds.position,explored[point])
	for room: Vector2i in rooms:
		for x in range(-3,4):
			for z in range(-3,4):
				var point := room+Vector2i(x,z)
				if explored.get(point) == FLOOR: _image.set_pixelv(point-bounds.position,ROOM)
	if _texture: _texture.update(_image)
	else: _texture = ImageTexture.create_from_image(_image)

func draw(canvas: Control, origin: Vector2, zoom: float, player: Vector2, mini: bool) -> void:
	canvas.draw_rect(Rect2(Vector2.ZERO,canvas.size),DARK)
	canvas.draw_texture_rect(_texture,Rect2(origin+Vector2(bounds.position)*zoom,Vector2(bounds.size)*zoom),false)
	var radius := 5 if mini else 10
	if hollow:
		for i in range(0,_trail.size(),2):
			canvas.draw_circle(origin+_trail[i]*zoom,1.4 if mini else 2.7,LIT)
		for fault in _faults:
			canvas.draw_arc(origin+fault*zoom,zoom*2.4,0,TAU,24,GATE,1.5,true)
	var exit_at := origin+(Vector2(entry)+Vector2.ONE*.5)*zoom
	if mini: exit_at = exit_at.clamp(Vector2(10,26),canvas.size-Vector2(10,26))
	canvas.draw_circle(exit_at,radius+2,DARK)
	for i in 3:
		var step := exit_at+Vector2(i-1,1-i)*radius*.6
		canvas.draw_rect(Rect2(step-Vector2.ONE*radius*.35,Vector2.ONE*radius*.7),EXIT)
	var index := 0
	for point: Vector2i in seals:
		index += 1
		var at := origin+(Vector2(point)+Vector2.ONE*.5)*zoom
		var color := LIT if seals[point] == "Lit" else SEAL
		# Keep the numbered seal legible even while standing on its pedestal.
		var here := origin+player*zoom
		if not mini and at.distance_to(here)<30:
			var away := (at-here).normalized() if at != here else Vector2.LEFT
			var badge := here+away*32
			canvas.draw_line(at,badge,color,2)
			at = badge
		canvas.draw_circle(at,radius+2,DARK)
		canvas.draw_arc(at,radius-1,0,TAU,6,color,3,true)
		if mini:
			canvas.draw_circle(at,2,color)
		else:
			canvas.draw_string(ThemeDB.fallback_font,at+Vector2(-7,5),str(index),HORIZONTAL_ALIGNMENT_CENTER,14,13,color)
