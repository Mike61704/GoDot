extends Control
## Small tapestry vignettes. All layers share a two-dimensional pixel grid.
const HORSE := [
	'....a......a........','....aa....aa........','....aaa..aaa........',
	'....acccccca........','...aaabbcddca.......','..aaabbccddcca......',
	'..aabbcccaecbba.....','.aaabbcccaecbbb.....','.aabbcccccddbbba....',
	'aaabbccbccdddbbba...','aaabbccbbccdddbbba..','aabbccbbabccddaaaba.',
	'aabbccbaaabccaeeaaa.','abbcccba..abcaeaaa..','abbcccbba...aaaaa...',
	'bbbccccbba..........','bbbcccccbba.........','bbcccccccbba........']
const WOLF := [
	'a..................a','aa................aa','aba..............aba',
	'abba............abba','abcca..bbbbbb..accba','abccabbdccccdbbaccba',
	'abbabbddccccddbbabba','.aabbdddccccdddbbaa.','.abbddbbccccbbddbba.',
	'abbddaaabccbaaaddbba','abbddeeaaccaaeeddbba','abddddddccccddddddba',
	'aabbddddccccddddbbaa','..abbdddaaaadddbba..','...aabbdaaaadbbaa...',
	'.....abbdaadbba.....','......aabddbaa......','........aaaa........']
const MOON := [
	'.......cccc.........','.....cccc...........','....cccc............',
	'...cccc......e......','..cccc......eee.....','..cccc...eeeeeeeee..',
	'.ccccc......eee.....','.ccccc.......e......','.cccccc.............',
	'.dcccccc..........c.','..dcccccc........cc.','..ddcccccccccccccc..',
	'...dddccccccccccc...','....ddddcccccccc....','......dddddddd......',
	'........dddd........']
const ART := [HORSE,WOLF,MOON]
const COLORS := [
	['372334','8d4531','d77a42','f7cca2','ffdb67'],
	['132638','48647b','879dad','e1ebea','ffcc55'],
	['','','fff1b7','efac63','a7f3ff']]
var kind:int

func _init(index:int):
	kind = index
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(496,162)

func _draw():
	var sky:String = ['534246','254553','343259'][kind]
	draw_rect(Rect2(Vector2.ZERO,size),Color(sky))
	for i in 3:
		draw_rect(Rect2(0,52+i*22,496,22),Color(sky).lightened(.07*(i+1)))
	for star in [Vector2(80,38),Vector2(128,72),Vector2(360,34),Vector2(424,52)]:
		draw_rect(Rect2(star-Vector2(2,6),Vector2(4,12)),Color('efcf90'))
		draw_rect(Rect2(star-Vector2(6,2),Vector2(12,4)),Color('efcf90'))
	for x in range(0,496,8):
		var y := 70 + floori(mini(absi(x-56),absi(x-424))/3.0)
		draw_rect(Rect2(x,y,8,162-y),Color('213642'))
	for x in [14,54,106,392,450,484]:
		for i in 6:
			draw_rect(Rect2(x-4*i,54+12*i+x%23,i*8+4,24),Color('112733'))
	draw_rect(Rect2(0,148,496,14),Color('112733'))
	for row in ART[kind].size():
		var line:String = ART[kind][row]
		for col in line.length():
			var ink := 'abcde'.find(line[col])
			if ink >= 0: draw_rect(Rect2(168+8*col,12+8*row,8,8),Color(COLORS[kind][ink]))