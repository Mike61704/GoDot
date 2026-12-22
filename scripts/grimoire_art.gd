extends Control
## Illuminated initials for the spell index and a wider chapter frontispiece.
## Each rune uses the same four inks at both scales: edge, body, light, gold.
const RUNES := {
	'summon': [
		'.....www.....','...wwb.......','..wwb....g...', '.wwb....gwg..',
		'.wwb...gwwwg.','wwbb....gwg..','wwbb.....g...','bwwbb.......w',
		'.bwwbbb...bww','.bbwwwwwwwww.','..bbbwwwwwbb.','....bbbbbb...'],
	'duration': [
		'.ggggggggggg.','..hwwwwwwwh..','..hbbbbbbbbh..','...hgggggh...',
		'....hgggh....','.....hgh.....','.....hwh.....','....h.g.h....',
		'...h..g..h...','..h..ggg..h..','..hbgggggbh..','.ggggggggggg.'],
	'cohort': [
		'.....www.....','....wbbbw....','....wbwbw....','.gg.wbbbw.gg.',
		'gwwg.www.gwwg','gbbg.....gbbg','.gg.bwwwb.gg.','...bwwwwwb...',
		'gg.bwbbbbb.gg','gb.bbbbbbh.bg','bb.bbhhhbh.bb','hh.h..h..h.hh'],
	'blade': [
		'..........www','.........wwwb','........wwwbh','.......wwwbh.',
		'..g...wwwbh..','..gg.wwwbh...','...ggwwbh....','....ggbh.....',
		'...hhgg......','..gg..gg.....','.gb....g.....','gg...........'],
	'bow': [
		'..ggggg...www','...h..ggg..bw','....h...ggwbw','.....h..wgg..',
		'......hww.g..','......wwh.g..','.....ww..hg..','....ww....g..',
		'.bbww....gg..','..wwb...gg...','.w..b..gg....','w....gg......'],
	'armor': [
		'..gg.....gg..','.gbbg...gbbg.','gwbbbgggbbbbg','wwwwbbgbbwwww',
		'bbbwbbgbbwbbb','..bwwwgwwwb..','..hbbbwbbbh..','..hbbbgbbbh..',
		'..hhbbgbbhh..','..ggggwgggg..','..hbbbhbbbh..','..hhhhhhhhh..'],
	'trap': [
		'......g......','..g..gwg..g..','....gw.wg....','...bb.w.bb...',
		'..bb.bwb.bb..','.bb.bwwwb.bb.','gb.bwwgwwb.bg','.bb.bwwwb.bb.',
		'..bb.bwb.bb..','...bb.w.bb...','..g..bbb..g..','......g......'],
	'heal': [
		'.....ggg.....','..g..gwg..g..','.....gwg.....','..ggggwgggg..',
		'..gwwwwwwwg..','..ggggwgggg..','w....gwg....w','bw...ggg...wb',
		'.bw..bbb..wb.','.bwwb...bwwb.','..bbwwwwwbb..','....bbbbb....'],
	'ward': [
		'......g......','...gggwggg...','.ggwwwwwwwgg.','.gwbbbgbbbwg.',
		'.gwbbgggbbwg.','.gwbggwggbwg.','.gwbbgggbbwg.','..gwbbgbbwg..',
		'..gwwbbbwwg..','...gwwbwwg...','....gwwwg....','......g......'],
	'fire': [
		'.......b.....','......bb.....','.....bbg..b..','..b.bggg..bb.',
		'..bbggggbbgb.','.bbgggwggggb.','.bgggwwggggbb','bbggwwwggwggb',
		'bggwwwwwwwggb','.bgwwwwwwggb.','..bgwwwwggb..','....bgggb....'],
	'frost': [
		'......w......','....b.w.b....','..w..bwb..w..','..ww..w..ww..',
		'..bbbwwwbbb..','....wwbww....','wwwwwbwbwwwww','....wwbww....',
		'..bbbwwwbbb..','..ww..w..ww..','..w..bwb..w..','....b.w.b....','......w......']
}
const INK := {'Conjuration':'c2a1ff','Binding':'74cbff','Restoration':'79efba','Elements':'ff8851'}
var spell: String
var tint: Color
var wide: bool

func _init(row:Dictionary, panorama := false):
	spell = row.id
	tint = Color('78dbff' if spell == 'frost' else INK[row.school])
	wide = panorama
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(612,124) if wide else Vector2(52,52)
	clip_contents = true

func _draw():
	var origin := Vector2.ZERO
	var unit := 4
	if wide:
		_landscape()
		unit = 7
		origin = Vector2(395,17)
	var colors := {'h':tint.darkened(.35),'b':tint,'w':tint.lerp(Color.WHITE,.81),'g':Color('ffd279')}
	var rows:Array = RUNES[spell]
	for y in rows.size():
		for x in rows[y].length():
			var ink:String = rows[y][x]
			if ink != '.': draw_rect(Rect2(origin+Vector2(x,y)*unit,Vector2.ONE*unit),colors[ink])

func _landscape():
	var night := Color('14212e')
	for i in 8:
		draw_rect(Rect2(0,i*16,612,16),night.lerp(tint,.13+i*.045))
	for x in range(0,612,6):
		var y := 93 + roundi(12*sin(x*.038)+14*sin(x*.016))
		draw_rect(Rect2(x,y,6,52),night.lerp(tint,.15))
	for p in [Vector2(323,40),Vector2(358,68),Vector2(375,23),Vector2(510,57),Vector2(567,15),Vector2(530,24)]:
		draw_rect(Rect2(p-Vector2(6,2),Vector2(12,4)),Color('f9d592'))
		draw_rect(Rect2(p-Vector2(2,6),Vector2(4,12)),Color('f9d592'))
	# A lantern-lit keep on the far bank.
	for tower in [Vector2(520,82),Vector2(544,52),Vector2(568,71)]:
		draw_rect(Rect2(tower,Vector2(24,78)),night)
		for i in 5: draw_rect(Rect2(tower+Vector2(10-i*3,-24+i*5),Vector2(4+i*6,5)),night)
		for i in 2: draw_rect(Rect2(tower+Vector2(5+i*10,8),Vector2(4,8)),Color('ffcd79'))
	for x in [310,330,347,367,501,595,607]:
		for i in 8: draw_rect(Rect2(x-3*i,65+x%37+i*7,6*i+4,10),night)
	# Dark binding behind the title, stepped out into the sky.
	for i in 16: draw_rect(Rect2(i*24,0,24,124),Color(night,clampf(1.4-i*.09,0,1)))
