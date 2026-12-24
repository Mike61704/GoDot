extends Control
## North-up, like GameHUD's compass. No camera or world generation.
var atlas := preload("res://scripts/world_map.gd").new()
var world: WorldRoot
const HUDScale = preload("res://scripts/hud_scale.gd")
var _prompt_text := ""
var _prompt_px := 0
var _prompt_width := 0.0

static func attach(w: WorldRoot) -> Control:
	var chart = new()
	chart.name = "MiniMap"
	chart.world = w
	chart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chart.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	chart.clip_contents = true
	chart.hide()
	w.hud.add_child(chart)
	chart.layout()
	chart.atlas.name = "WorldMap"
	w.hud.add_child(chart.atlas)
	return chart

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	if event.keycode != Bindings.key("map") or world.player_held_by_stream: return
	if world.player.inventory_open or not world.player.captured() or get_tree().paused: return
	get_viewport().set_input_as_handled()
	hide()
	atlas.open(world)

func layout() -> void:
	var view := get_viewport_rect().size
	var side := minf(172 * HUDScale.factor("hud/minimap", view), minf(view.y * .34, view.x * .27))
	size = Vector2.ONE * 172
	var bar_width := HUDScale.hotbar_width(view)
	var bar_scale := bar_width / HUDScale.BAR_WIDTH
	if not world._living: return
	var prompt: Label = world._living.label
	var px := roundi(18 * clampf(minf(view.x/1280, view.y/720), .8, 2))
	if px != _prompt_px or prompt.text != _prompt_text:
		_prompt_px = px
		_prompt_text = prompt.text
		prompt.add_theme_font_size_override("font_size",px)
		_prompt_width = prompt.get_theme_font("font").get_string_size(_prompt_text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	# Wrapped lines grow upward, never into the selection frame.
	var gap := 60 * bar_scale + 12
	prompt.grow_vertical = Control.GROW_DIRECTION_BEGIN
	prompt.offset_bottom = -gap
	var margin := 8.0
	var controls = world.get_node_or_null("TouchControls")
	if controls:
		var zones: Dictionary = controls.zones
		var top: float = zones.inventory.end.y + 8
		var bottom := minf(zones.pickup.position.y, zones.interact.position.y) - 8
		side = minf(side, minf(bottom - top, view.x*.5 - 120*HUDScale.stats(view) - 20))
		position = Vector2(12,top)
		margin = maxf(zones.move.size.x + 38, 2 * zones.jump.size.x + 40)
	else:
		var inset := 14.0
		if (view.x - _prompt_width) * .5 < side + 24:
			inset = maxf(124, gap + prompt.size.y + 10)
		else:
			margin = side + 24
			if (view.x - bar_width) * .5 < side + 24: inset = gap
		side = minf(side, view.y - inset - HUDScale.status_top(view))
		position = Vector2(12, view.y - side - inset)
	prompt.offset_left = margin
	prompt.offset_right = -margin
	prompt.offset_top = -gap - prompt.get_combined_minimum_size().y
	scale = Vector2.ONE * (maxf(1,side) / 172)

func _process(_delta: float) -> void:
	var player := world.player
	visible = player.captured() and not player.inventory_open and not world.player_held_by_stream and not world.hud._debug_on
	var underground := atlas.chart.dungeon.update(world)
	if not visible: return
	layout()
	var p := player.global_position
	center = Vector2(p.x,p.z)
	heading = Vector2.UP.rotated(-player.view_yaw)
	waypoints.clear()
	if underground:
		markers.clear()
		queue_redraw()
		return
	_update_markers()
	_sample_rows()
	visible = texture != null and center.distance_to(origin + Vector2(32,32)) < 6
	queue_redraw()

const Surface = preload("res://scripts/world_map_chart.gd")
const INK := Surface.INK
const GOLD := Surface.GOLD
var terrain := Image.create(64,64,false,Image.FORMAT_RGB8)
var texture: ImageTexture
var center: Vector2
var origin: Vector2
var _start: Vector2i
var _row := 0

# Four rows per frame, one heightmap lookup per column. Only publish complete
# tiles; the six-block margin lets the player move while the next tile builds.
func _sample_rows() -> void:
	if _row == 0:
		_start = Vector2i(center.floor()) - Vector2i(32,32)
	for v in range(_row,_row+4):
		var z := _start.y + v
		var last_height := -1
		for u in 64:
			var x := _start.x + u
			var region = world.regions.get(Vector2i(x >> 8,z >> 8))
			if region == null:
				terrain.set_pixel(u,v,INK)
				last_height = -1
				continue
			last_height = Surface.sample(terrain,u,v,region,x,z,last_height)
	_row = (_row + 4) % 64
	if _row == 0:
		origin = Vector2(_start)
		if texture: texture.update(terrain)
		else: texture = ImageTexture.create_from_image(terrain)

var heading: Vector2
var markers := {}
var waypoints := {}
const Icons = preload("res://scripts/compass_icons.gd")

func _project_waypoints() -> void:
	# Keep nav IDs separate from actors and the vault-completion registry.
	var mid := size * .5
	for marker in world.hud.waypoints:
		var offset: Vector2 = marker.pos - center
		var selected: bool = marker.id == world.hud.tracked
		var edge := maxf(absf(offset.x), absf(offset.y)) > 23
		if edge and not selected: continue
		var delta := offset * ((size.x-10)/52)
		var extent := maxf(absf(delta.x),absf(delta.y))
		if extent > mid.x - 11: delta *= (mid.x - 11) / extent
		var at := mid + delta
		# Reserve the player, north and map key. Keep close allies visible.
		if delta.length() < 17:
			if delta.length() < .5: continue
			at = mid + delta.normalized()*17
		if absf(at.x-mid.x) < 17: at.y = maxf(28,at.y)
		if at.x < 86: at.y = minf(at.y,size.y-29)
		waypoints[marker.id] = {"at":at.round(), "kind":marker.kind, "edge":edge}

func _draw_waypoints() -> void:
	var selected: String = world.hud.tracked
	for id in waypoints:
		if id == selected: continue
		var mark: Dictionary = waypoints[id]
		Icons.draw(self,mark.at,mark.kind,false,size.x < 140)
	if waypoints.has(selected):
		var mark: Dictionary = waypoints[selected]
		Icons.draw(self,mark.at,mark.kind,true,size.x < 140)

func _update_markers() -> void:
	markers.clear()
	# LivingWorld caps the roster at 55; don't copy it or retain actor nodes.
	var actors: Dictionary = world._living.actors
	for key in actors:
		var actor: Dictionary = actors[key]
		if actor.hp <= 0 or actor.group == "loot" or not is_instance_valid(actor.node): continue
		var p: Vector3 = actor.node.global_position
		var offset := Vector2(p.x,p.z) - center
		if absf(offset.x) > 23 or absf(offset.y) > 23: continue
		var point := (size * .5 + offset * ((size.x-10)/52)).round()
		markers[key] = [point,"town" if actor.group == "citizen" else actor.group]

	for v in world._living.vaults.active.values():
		var entry: Vector3 = v.base+Vector3(v.plan.entry)
		var offset := Vector2(entry.x,entry.z)-center
		if absf(offset.x)>23 or absf(offset.y)>23: continue
		if Surface.Cycle.death_day(world._living.state,v.key) == 0: continue
		var at := (size*.5+offset*((size.x-10)/52)).round()
		# Keep the check clear of the arrow, north label and map shortcut.
		at = at.clamp(Vector2(14,30),size-Vector2(14,33))
		if at.distance_to(size*.5) < 22: at.x = size.x*.5+22
		markers[v.key] = [at,"cleared"]
	_project_waypoints()

func _draw() -> void:
	var underground := atlas.chart.dungeon.inside
	if not underground and not texture: return
	var frame := Rect2(Vector2.ZERO,size)
	if underground:
		var scale_px := size.x/32
		atlas.chart.dungeon.draw(self,size*.5-center*scale_px,scale_px,center,true)
	else:
		draw_rect(frame,INK)
		draw_texture_rect_region(texture,frame.grow(-5),Rect2(center-origin-Vector2(26,26),Vector2(52,52)))
	draw_rect(frame.grow(-2),GOLD,false,1)
	var r := clampf(size.x/54,2.3,4)
	for key in markers:
		var p: Vector2 = markers[key][0]
		match markers[key][1]:
			"town":
				draw_circle(p,r+1.5,INK,true,-1,true)
				draw_circle(p,r,Color("54f3ee"),true,-1,true)
			"animal":
				draw_rect(Rect2(p-Vector2.ONE*r,Vector2.ONE*r*2),INK)
				draw_rect(Rect2(p-Vector2.ONE*r,Vector2.ONE*r*2).grow(-1),Color("fff2ba"))
			"enemy", "boss":
				var diamond := PackedVector2Array([p+Vector2.UP*6,p+Vector2.RIGHT*5,p+Vector2.DOWN*6,p+Vector2.LEFT*5,p+Vector2.UP*6])
				draw_colored_polygon(diamond,Color("ff5247"))
				draw_polyline(diamond,INK,1.6,true)
	_draw_waypoints()
	for key in markers:
		if markers[key][1] == "cleared": Surface.draw_check(self,markers[key][0])
	var mid := size * .5
	var side := heading.orthogonal() * (r+3)
	var tail := mid - heading * 6
	var nose := mid + heading * 11
	var arrow := PackedVector2Array([nose,tail+side,mid-heading*3,tail-side,nose])
	draw_colored_polygon(arrow,Color.WHITE)
	draw_polyline(arrow,INK,2,true)
	draw_rect(Rect2(mid.x-9,2,18,18),INK)
	draw_string(ThemeDB.fallback_font,Vector2(mid.x-9,16),"N",HORIZONTAL_ALIGNMENT_CENTER,18,14,GOLD)
	var caption := "  Vault" if underground else "  Map"
	if underground and Surface.Cycle.completed_at(world._living.state,center): caption = "  Cleared"
	if atlas.chart.dungeon.hollow: caption = "  Hollow"
	var hint := OS.get_keycode_string(Bindings.key("map")) + caption
	var font := ThemeDB.fallback_font
	var width := minf(size.x-6,font.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x+12)
	draw_rect(Rect2(3,size.y-22,width,19),INK)
	draw_string(font,Vector2(3,size.y-8),hint,HORIZONTAL_ALIGNMENT_CENTER,width,13,GOLD)
