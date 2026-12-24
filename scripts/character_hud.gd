extends Control

const GOLD := Color("e1ba70")
const INK := Color("16141b")
const Skills = preload('res://scripts/skill_paths.gd')
const Orders = preload('res://scripts/warden_orders.gd')
var last := []
var tell_text:=''
var tell_meter:=0
var tell_open:=false

const HUDScale = preload("res://scripts/hud_scale.gd")
var combat_rect := Rect2()

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(254,145)
	get_viewport().size_changed.connect(layout)
	layout()

func layout() -> void:
	var view := get_viewport_rect().size
	var top := HUDScale.status_top(view)
	scale = Vector2.ONE * HUDScale.stats(view)
	position = Vector2(view.x - 12 - size.x*scale.x, top if view.x < 760 else 12)
	combat_rect = Rect2(Vector2(view.x*.5 - 120*scale.x, top), Vector2(240,71)*scale)
	queue_redraw()

func refresh(live) -> void:
	visible = live.label.visible and not live.world._inventory.is_creative()
	var values := [live.level,live.health,live.max_health,int(live.mana),live.xp,live.threshold,live.max_mana,int(live.stamina),live.max_stamina]
	var foe:Dictionary=live.focused_enemy
	var show_foe:bool=not foe.is_empty() and foe.hp>0 and live.actors.has(foe.key) and live.clock<live.focus_until
	var trail:=''
	for pack in live.world._inventory.packs:
		if pack.recovery:
			trail='Pack   %d, %d, %d   •   %d m' % [pack.x,pack.y,pack.z,live.world.player.global_position.distance_to(live.Packs.at(pack))]
			break
	values.append_array([int(live.state.get('hunger',100)),live.guarding,foe.get('title',foe.kind.capitalize()) if show_foe else '',foe.hp if show_foe else 0,foe.get('max_hp',9) if show_foe else 9,live.impact_direction if live.clock<live.impact_until else Vector2.ZERO,live.blocked,trail])
	values.append(Skills.available(live))
	var advice:=''
	var meter:=0
	var opening:=false
	if show_foe and foe.has('tell') and (foe.has('order_phase') or foe.get('drilled',false)):
		var prefix:String=Orders.PHASE[foe.order_phase]+'   ' if foe.has('order_phase') else ''
		if not foe.tell.released:
			advice=prefix+Orders.ADVICE.get(foe.tell.style,'Move!')
			var feet:Vector3=live.world.player.global_position-Vector3.UP*.84
			var local:Vector3=foe.tell.to_local(feet)
			if absf(local.y)<=.65 and not foe.tell.contains(local):
				advice=prefix+('Inside  •  Hold' if foe.tell.style=='hollow' and local.length()<2 else 'Clear of strike')
			meter=clampi(roundi(224*(live.clock-foe.special_start)/foe.tell.delay),0,224)
		elif live.clock<foe.get('open_until',0):
			opening=true
			advice='Opening  •  Strike ×2' if not foe.punished else 'Staggered'
			meter=clampi(roundi(224*(foe.open_until-live.clock)/Orders.Tactics.OPEN_TIME),0,224)
	if values != last or advice!=tell_text or meter!=tell_meter or opening!=tell_open:
		tell_text=advice
		tell_meter=meter
		tell_open=opening
		last = values
		queue_redraw()

func text(x:int,y:int,value:String,font_size:int,tint:Color) -> void:
	draw_string(ThemeDB.fallback_font,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,tint)

func _draw() -> void:
	if last.is_empty(): return
	draw_rect(Rect2(0,0,254,109),Color("15141beb"))
	draw_rect(Rect2(2,2,250,105),Color("947344"),false,1)
	var crest := PackedVector2Array([Vector2(10,15),Vector2(54,15),Vector2(54,55),Vector2(32,67),Vector2(10,55)])
	draw_colored_polygon(crest,Color("45303a"))
	crest.append(crest[0])
	draw_polyline(crest,GOLD,2)
	text(22,31,"LV",12,GOLD)
	draw_string(ThemeDB.fallback_font,Vector2(11,54),str(last[0]),HORIZONTAL_ALIGNMENT_CENTER,42,19,Color.WHITE)
	if last[17] > 0:
		text(12,80,'SP %d' % last[17],11,GOLD)
	if last[7]<last[8]:
		draw_rect(Rect2(0,110,254,8),INK)
		draw_rect(Rect2(2,112,250.0*last[7]/last[8],4),Color('80cd98'))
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
	var food:Color=GOLD if last[9]>25 else Color('ff8658')
	text(12,96,'Food',13,food)
	draw_rect(Rect2(64,87,112,9),INK)
	draw_rect(Rect2(64,87,1.12*last[9],9),food)
	text(182,96,'%d%%'%last[9],12,Color.WHITE)
	if last[16]!='':
		draw_rect(Rect2(0,120,254,25),INK)
		text(10,137,last[16],13,GOLD)
	var center:=get_global_transform().affine_inverse()*(get_viewport_rect().size*.5)
	if last[11]!='':
		var start := get_global_transform().affine_inverse() * combat_rect.position
		draw_rect(Rect2(start,Vector2(240,40)),INK)
		var caption:='%s  %d / %d'%[last[11],last[12],last[13]]
		var font_size:=15
		while font_size>10 and ThemeDB.fallback_font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>232: font_size-=1
		draw_string(ThemeDB.fallback_font,start+Vector2(0,21),caption,HORIZONTAL_ALIGNMENT_CENTER,240,font_size,GOLD)
		draw_rect(Rect2(start+Vector2(8,28),Vector2(224,6)),Color('512d34'))
		draw_rect(Rect2(start+Vector2(8,28),Vector2(224.0*last[12]/last[13],6)),Color('d95749'))
		if tell_text!='':
			var accent:=Color('94ffce') if tell_open else Color('ffcc83')
			draw_rect(Rect2(start+Vector2(0,40),Vector2(240,31)),INK)
			draw_string(ThemeDB.fallback_font,start+Vector2(0,58),tell_text,HORIZONTAL_ALIGNMENT_CENTER,240,17,accent)
			draw_rect(Rect2(start+Vector2(8,64),Vector2(tell_meter,3)),accent)
	if last[10]:
		# Keep the guard state legible over a bright floor or charging foe.
		draw_rect(Rect2(center+Vector2(-32,36),Vector2(64,21)),INK)
		draw_string(ThemeDB.fallback_font,center+Vector2(-32,52),'GUARD',HORIZONTAL_ALIGNMENT_CENTER,64,14,GOLD)
	var d:Vector2=last[14]
	if d!=Vector2.ZERO:
		var side:=d.orthogonal()*13
		draw_colored_polygon(PackedVector2Array([center+d*85,center+d*68+side,center+d*68-side]),GOLD if last[15] else Color('ff4535'))