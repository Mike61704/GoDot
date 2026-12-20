extends RefCounted

const GOLD := Color('ebc582')
const IVORY := Color('fff3d6')
const SOFT := Color('a9c5c4')
const BASE := Color('0e1e27')
const BAND := Color('182f39')
const LINE := Color('375158')
const TRIM := Color('bf9659')
const VEIL := Color('061319d9')

static func tile(fill:Color,edge:Color,radius:=3) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	return style

static func skin(b:Button,on:=false) -> void:
	for mode in ['normal','hover','pressed','disabled']:
		var fill := Color('28474d' if on else '1b3039') if mode=='normal' else Color('37565a' if mode!='disabled' else '172932')
		b.add_theme_stylebox_override(mode,tile(fill,GOLD if on else LINE))
	b.add_theme_color_override('font_color',GOLD if on else IVORY)

static func strip(parent:Control,x:int,y:int,w:int,h:int,c:Color) -> void:
	var block := ColorRect.new()
	block.position = Vector2(x,y)
	block.size = Vector2(w,h)
	block.color = c
	block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(block)

static func frame(panel:Control) -> void:
	var w := int(panel.size.x)
	var h := int(panel.size.y)
	strip(panel,0,0,w,h,TRIM)
	strip(panel,2,2,w-4,h-4,BASE)
	strip(panel,8,8,w-16,53,BAND)
	strip(panel,26,h-59,w-52,1,LINE)

static func nav(panel:Control,key:String,action:Callable,x:int,width:int,tag:String) -> Button:
	var b := Button.new()
	b.name = tag
	b.position = Vector2(x,16)
	b.size = Vector2(width,37)
	b.text = key
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override('font_size',16)
	skin(b)
	b.pressed.connect(action)
	panel.add_child(b)
	return b

static func shortcut(action:String,title:String) -> String:
	return OS.get_keycode_string(Bindings.key(action))+'   '+title
