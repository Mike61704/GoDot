extends Control
## North-up, like GameHUD's compass. No input, camera or world generation.
var world: WorldRoot
var _prompt_text := ""
var _prompt_width := 0.0

static func attach(w: WorldRoot) -> Control:
	var chart = new()
	chart.name = "MiniMap"
	chart.world = w
	chart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chart.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	chart.hide()
	w.hud.add_child(chart)
	return chart

func _process(_delta: float) -> void:
	var player := world.player
	visible = player.captured() and not player.inventory_open and not world.player_held_by_stream and not world.hud._debug_on
	if not visible: return
	var viewport := get_viewport_rect().size
	var side := clampf(roundf(viewport.y * .24),104,224)
	# The centered hotbar is 464 px across. Long prompts can extend farther.
	var prompt: Label = world._living.label
	if prompt.text != _prompt_text:
		_prompt_text = prompt.text
		_prompt_width = prompt.get_theme_font("font").get_string_size(
			_prompt_text,HORIZONTAL_ALIGNMENT_LEFT,-1,prompt.get_theme_font_size("font_size")).x
	var clear_width := (viewport.x - maxf(464,_prompt_width)) * .5
	var inset := 124 if clear_width < side + 24 else 14
	size = Vector2.ONE * side
	position = Vector2(12,viewport.y - side - inset)
	var p := player.global_position
	center = Vector2(p.x,p.z)
	heading = Vector2.UP.rotated(-player.view_yaw)
	_update_markers()
	_sample_rows()
	visible = texture != null and center.distance_to(origin + Vector2(32,32)) < 6
	queue_redraw()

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
			var y := WorldGen.column_height(region,x & 255,z & 255)
			var id := WorldGen.block_at(region,x & 255,y,z & 255)
			if Blocks.is_plant(id) and y > 0:
				y -= 1
				id = WorldGen.block_at(region,x & 255,y,z & 255)
			var tint: Color = PALETTE.get(id,Color("94928b"))
			if last_height >= 0 and y != last_height:
				tint = tint.lightened(.17) if y > last_height else tint.darkened(.25)
			terrain.set_pixel(u,v,tint)
			last_height = y
	_row = (_row + 4) % 64
	if _row == 0:
		origin = Vector2(_start)
		if texture: texture.update(terrain)
		else: texture = ImageTexture.create_from_image(terrain)

var heading: Vector2
var markers := {}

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

func _draw() -> void:
	if not texture: return
	var frame := Rect2(Vector2.ZERO,size)
	draw_rect(frame,INK)
	draw_rect(frame.grow(-2),GOLD,false,1)
	draw_texture_rect_region(texture,frame.grow(-5),Rect2(center-origin-Vector2(26,26),Vector2(52,52)))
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
	var mid := size * .5
	var side := heading.orthogonal() * (r+3)
	var tail := mid - heading * 6
	var nose := mid + heading * 11
	var arrow := PackedVector2Array([nose,tail+side,mid-heading*3,tail-side,nose])
	draw_colored_polygon(arrow,Color.WHITE)
	draw_polyline(arrow,INK,2,true)
	draw_rect(Rect2(mid.x-9,2,18,18),INK)
	draw_string(ThemeDB.fallback_font,Vector2(mid.x-9,16),"N",HORIZONTAL_ALIGNMENT_CENTER,18,14,GOLD)
