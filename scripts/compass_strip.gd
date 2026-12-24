extends Control
## North is -Z. Rotate the graduated scale under the fixed brass sight, never
## the HUD or the north-up map. Coordinates here are logical viewport pixels.
const DIRECTIONS := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
const GOLD := Color("e6bc72")
const LIGHT := Color("fff1d1")
const BRONZE := Color("a88450")
const INK := Color("16141bec")
var heading := 0.0
var clock := ""
var sight := 0.0
var step := 1.0
var side_clock := false
const Icons = preload("res://scripts/compass_icons.gd")
var target := {}
var marks: Array[Dictionary] = []

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true


const HUDScale = preload("res://scripts/hud_scale.gd")

func layout(view: Vector2, menu_end: float) -> void:
	var s := HUDScale.compass(view)
	var mid := floorf(view.x * .5)
	var span := minf(clampf(view.x * .215, 196 * s, 324 * s), HUDScale.compass_span(view))
	var left := ceilf(maxf(mid - span, menu_end + 8))
	position = Vector2(left, 5)
	scale = Vector2.ONE * s
	size = Vector2((floorf(mid + span) - left) / s, 65)
	sight = (mid - left) / s
	# Fold moves the clock to the spare right wing rather than cropping
	# western bearings or cramming the time over the target's name.
	side_clock = size.x - 2*sight >= 82
	step = maxf(.25, (sight - 25) / 90.0)

func refresh(yaw: float, time: String, center: Vector2, markers: Array, tracked: String) -> void:
	heading = fposmod(rad_to_deg(-yaw), 360.0)
	clock = time
	target = {}
	marks.clear()
	for marker in markers:
		var selected: bool = marker.id == tracked
		var delta: Vector2 = marker.pos - center
		var distance := delta.length()
		if not selected and (distance < .5 or distance > 384): continue
		var bearing := rad_to_deg(atan2(delta.x, -delta.y)) if distance >= .5 else heading
		var turn := wrapf(bearing - heading, -180.0, 180.0)
		var x := sight + turn * step
		var edge := -1 if x < 24 else (1 if x > sight*2 - 24 else 0)
		if edge and not selected: continue
		var mark := {"id":marker.id, "kind":marker.kind, "label":marker.label,
			"distance":roundi(distance), "turn":turn, "edge":edge,
			"bearing":DIRECTIONS[posmod(roundi(bearing/45), 8)],
			"x":roundf(clampf(x, 24, sight*2 - 24))}
		if selected: target = mark
		marks.append(mark)
	# Keep bearings true, suppressing collisions rather than shifting icons.
	marks.sort_custom(func(a,b): return a.distance < b.distance)
	if target:
		marks.erase(target)
		marks.push_front(target)
	queue_redraw()

func _draw() -> void:
	var w := sight*2
	var frame := PackedVector2Array([Vector2(0, 22), Vector2(11, 0), Vector2(w-11, 0),
		Vector2(w, 22), Vector2(w-11, 45), Vector2(11, 45), Vector2(0, 22)])
	draw_colored_polygon(frame, INK)
	draw_polyline(frame, BRONZE, 1.5, true)
	draw_line(Vector2(7, 24), Vector2(w-7, 24), BRONZE)
	var first := floori((heading - sight / step) / 5)
	for i in range(first, first + ceili(w / (5 * step)) + 1):
		var x := roundf(sight + (5 * i - heading) * step)
		if x < 10 or x > w-10: continue
		var major := i % 9 == 0
		var height := 7 if major else (5 if i % 3 == 0 else 3)
		draw_rect(Rect2(x, 24-height, 2 if major else 1, height), GOLD if major else BRONZE)
		if major and x >= 22 and x <= w-22:
			var title: String = DIRECTIONS[posmod(i, 72) / 9]
			draw_string(ThemeDB.fallback_font, Vector2(x-14, 15), title,
				HORIZONTAL_ALIGNMENT_CENTER, 28, 15 if i % 18 == 0 else 12,
				Color("ff9771") if title == "N" else LIGHT)
	draw_colored_polygon(PackedVector2Array([Vector2(sight-5, 18), Vector2(sight+5, 18), Vector2(sight, 26)]), LIGHT)
	var occupied: Array[float] = []
	for mark in marks:
		if occupied.any(func(x): return absf(x - mark.x) < 20): continue
		occupied.append(mark.x)
		Icons.draw(self, Vector2(mark.x, 35), mark.kind, mark == target)
		if mark.edge:
			var end := Vector2(mark.x + 11*mark.edge, 35)
			draw_polyline(PackedVector2Array([end+Vector2(0,-4), end+Vector2(4*mark.edge,0), end+Vector2(0,4)]), LIGHT, 2)
	_footer()

func _footer() -> void:
	var font := ThemeDB.fallback_font
	var px := 12 if size.x < 400 else 14
	var info := "%s %03d°" % [DIRECTIONS[roundi(heading/45) % 8], roundi(heading) % 360]
	if side_clock:
		var box := Rect2(sight*2+3, 1, size.x-sight*2-4, 43)
		draw_rect(box, INK)
		draw_rect(box, BRONZE, false, 1)
		var parts := clock.split("   ")
		draw_string(font, box.position+Vector2(0,16), parts[0], HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 13, GOLD)
		draw_string(font, box.position+Vector2(0,35), parts[-1], HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 16, LIGHT)
	else:
		info = clock + "   /   " + info
	# Preserve the time and tracked distance even when the touch menu
	# leaves no room for a title or the redundant numeric bearing.
	var suffix := ""
	if target:
		suffix = "  %s  %d m" % [target.bearing, target.distance] if target.distance else "  Here"
		if font.get_string_size(info+suffix, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 41 > size.x:
			if not side_clock: info = clock
			while px > 9 and font.get_string_size(info+suffix, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 41 > size.x:
				px -= 1
	var text_width := font.get_string_size(info, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var width := text_width + 18
	var route := ""
	if target:
		var title: String = target.label
		var room := size.x - width - 23
		if font.get_string_size(title+suffix, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
			var spare := room - font.get_string_size("…"+suffix, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			while not title.is_empty() and font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > spare:
				title = title.left(-1)
			if title: title += "…"
		route = title+suffix
		width += 23 + font.get_string_size(route, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var x := floorf((size.x-width)*.5)
	draw_rect(Rect2(x, 45, width, 20), INK)
	draw_rect(Rect2(x, 64, width, 1), BRONZE)
	draw_string(font, Vector2(x+9, 60), info, HORIZONTAL_ALIGNMENT_LEFT, -1, px, LIGHT)
	if target:
		var point := Vector2(x+text_width+23, 55)
		var dir := Vector2.UP.rotated(deg_to_rad(target.turn))
		var wing := dir.orthogonal() * 6
		if target.distance:
			draw_colored_polygon(PackedVector2Array([point+dir*8, point-dir*6+wing,
				point-dir*2, point-dir*6-wing]), Icons.TRACK)
		draw_string(font, Vector2(point.x+9, 60), route, HORIZONTAL_ALIGNMENT_LEFT, -1, px, GOLD)
