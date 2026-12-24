extends Control
## Woodcut on the register. These are size emblems, not surveyed elevations.
var grade:=0
const BEAM:=Color('653a32')
const PLASTER:=Color('ffd895')
const SUN:=Color('eac279')
const SHADOW:=Color('152735')

func _ready() -> void:
	mouse_filter=MOUSE_FILTER_IGNORE
	size=Vector2(192,176)

func _bar(x:int,y:int,w:int,h:int,tint:Color) -> void:
	draw_rect(Rect2(x,y,w,h),tint)

func _gable(x:int,y:int,roof:Color,entry:bool) -> void:
	_bar(x-30,y,60,149-y,BEAM)
	for i in 9:
		var run:=(i+1)*4
		_bar(x-run,y-36+i*4,2*run,6,roof)
		if i>2: _bar(x-run+12,y-36+i*4,2*run-24,4,PLASTER)
	_bar(x-2,y-22,4,22,BEAM)
	for level in range(y+5,130,29):
		_bar(x-24,level,48,24,PLASTER)
		for side in [-16,16]:
			_bar(x+side-5,level+5,10,15,SHADOW)
			_bar(x+side-2,level+6,4,10,SUN)
		_bar(x-3,level,6,24,BEAM)
	if entry:
		_bar(x-9,129,18,20,BEAM)
		_bar(x-6,131,12,18,SHADOW)
		_bar(x+1,138,3,3,SUN)

func _draw() -> void:
	_bar(0,0,192,176,Color('26434a'))
	draw_rect(Rect2(5,5,182,166),Color('996d47'),false,2)
	draw_circle(Vector2(50,45),19,SUN)
	for at in [Vector2(92,28),Vector2(149,39),Vector2(125,52)]:
		_bar(at.x-5,at.y,12,2,PLASTER)
		_bar(at.x,at.y-5,2,12,PLASTER)
	_bar(14,134,164,20,SHADOW)
	for x in [27,165]:
		for i in 5: _bar(x-3*i,93+i*8,6*i+2,10,SHADOW)
	if grade==2:
		_gable(52,91,Color('924036'),false)
		_gable(140,91,Color('924036'),false)
	elif grade==1: _gable(121,120,Color('8d4236'),false)
	var x:=72 if grade==1 else 96
	var y:=120 if grade==0 else (91 if grade==1 else 63)
	_bar(x+17,y-36,10,36,BEAM)
	_bar(x+15,y-38,14,5,PLASTER)
	_gable(x,y,Color('c46541'),true)
	_bar(14,149,164,4,SUN)
	_bar(57,158,78,2,Color('996d47'))
