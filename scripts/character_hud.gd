extends Control

const GOLD := Color("e1ba70")
const INK := Color("16141b")
var last := []

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_TOP_RIGHT)
	resized.connect(layout)
	get_viewport().size_changed.connect(layout)
	layout()

func layout() -> void:
	var width := get_viewport_rect().size.x
	scale = Vector2.ONE * clampf(width/1100.0,0.70,1.25)
	position = Vector2(width-12-254*scale.x,12)

func refresh(live) -> void:
	visible = live.label.visible and not live.world._inventory.is_creative()
	var values := [live.level,live.health,live.max_health,int(live.mana),live.xp,live.threshold,live.max_mana,int(live.stamina),live.max_stamina]
	if values != last:
		last = values
		queue_redraw()

func text(x:int,y:int,value:String,font_size:int,tint:Color) -> void:
	draw_string(ThemeDB.fallback_font,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,tint)

func _draw() -> void:
	if last.is_empty(): return
	draw_rect(Rect2(0,0,254,86),Color("15141beb"))
	draw_rect(Rect2(2,2,250,82),Color("947344"),false,1)
	var crest := PackedVector2Array([Vector2(10,15),Vector2(54,15),Vector2(54,55),Vector2(32,72),Vector2(10,55)])
	draw_colored_polygon(crest,Color("45303a"))
	crest.append(crest[0])
	draw_polyline(crest,GOLD,2)
	text(22,31,"LV",12,GOLD)
	draw_string(ThemeDB.fallback_font,Vector2(11,54),str(last[0]),HORIZONTAL_ALIGNMENT_CENTER,42,19,Color.WHITE)
	if last[7]<last[8]:
		draw_rect(Rect2(0,88,254,8),INK)
		draw_rect(Rect2(2,90,250.0*last[7]/last[8],4),Color('80cd98'))
	for i in 3:
		var y := 10+i*23
		var tint:Color = [Color("c94848"),Color("418fce"),GOLD][i]
		var n:int = [last[1],last[3],last[4]][i]
		var cap:int = [last[2],last[6],last[5]][i]
		text(64,y+14,["HP","MP","XP"][i],12,tint.lightened(.4))
		draw_rect(Rect2(89,y+5,87,9),INK)
		var fill := 87.0*n/cap
		draw_rect(Rect2(89,y+5,fill,9),tint)
		draw_rect(Rect2(89,y+5,fill,2),tint.lightened(.33))
		text(182,y+14,"%d/%d" % [n,cap],12,Color("fff0cf"))