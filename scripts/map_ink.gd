extends RefCounted
## Ink and vellum for the surface chart. All marks use design pixels, not blocks.
const INK := Color("192632")
const PAPER := Color("e6c78f")
const FLAG := Color("ff926f")

static func paper() -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 515
	var sheet := Image.create(256,128,false,Image.FORMAT_RGB8)
	for y in 128:
		for x in 256:
			var edge := minf(mini(x,255-x),mini(y,127-y))
			var wear := .20 * exp(-edge*.12) + rng.randf_range(0,.042)
			sheet.set_pixel(x,y,PAPER.lerp(Color("603211"),wear))
	return ImageTexture.create_from_image(sheet)

static func button(b: Button) -> void:
	const Theme = preload("res://scripts/panel_style.gd")
	for mode in ["normal","hover","pressed"]:
		var shade := PAPER if mode == "normal" else Color("ffe4b2") if mode == "hover" else Color("c4995d")
		var frame := Theme.tile(shade,Color("845121"),4)
		frame.border_width_bottom = 3
		b.add_theme_stylebox_override(mode,frame)
		b.add_theme_color_override("font_"+("" if mode=="normal" else mode+"_")+"color",INK)

# Distinct silhouettes survive at 577px and don't depend on colour alone.
const SHAPES := {
	"horse": [-7,9,-5,2,0,-2,-6,0,-10,-3,-5,-8,0,-8,1,-12,5,-8,9,0,9,9],
	"wolf": [-10,-10,-4,-6,4,-6,10,-10,8,1,0,10,-8,1],
	"spirit": [0,-12,3,-3,10,0,3,3,0,12,-3,3,-10,0,-3,-3],
	"home": [-11,-1,0,-10,11,-1,8,-1,8,8,2,8,2,1,-2,1,-2,8,-8,8,-8,-1],
	"town": [-10,-8,-6,-8,-6,-4,-2,-4,-2,-9,2,-9,2,-4,6,-4,6,-8,10,-8,9,8,3,8,3,1,-3,1,-3,8,-9,8],
	"hamlet": [-11,0,0,-8,11,0,8,0,8,7,-8,7,-8,0],
	"ruin": [-10,8,-10,-7,-6,-7,-6,-3,-2,-3,-2,3,3,3,3,-9,8,-9,8,8],
	"vault": [-10,8,-10,-2,-5,-8,5,-8,10,-2,10,8,5,8,5,-1,2,-4,-2,-4,-5,-1,-5,8],
	"port": [-11,3,-1,3,-1,-10,9,1,1,1,1,3,11,3,7,9,-7,9],
	"mine": [-10,8,-4,-8,1,-2,5,-7,11,8],
	"wayhouse": [-11,0,0,-9,5,-5,5,-9,8,-9,8,-3,11,0,8,0,8,8,2,8,2,2,-2,2,-2,8,-8,8,-8,0],
	"witch": [-11,6,-6,2,-2,-8,7,-10,3,-6,7,2,11,6],
	"pin": [-6,-9,10,-9,5,-4,10,1,-4,1,-4,10,-6,10],
	"writ": [-10,-7,-5,-2,0,-10,5,-2,10,-7,8,7,-8,7],
}
const TINTS := {"pin": FLAG, "port": Color("79ded4"), "wayhouse": Color("ffc562"), "wolf": Color("9fefff"), "horse": Color("ffd29b"),
	"spirit": Color("ba9cff"), "witch": Color("e59cff"), "home": Color("a9ee94"),
	"writ": Color("ffcf69"), "vault": Color("ff9e73"), "mine": Color("cfdae6")}

static func medallion(c: Control, at: Vector2, kind: String, selected: bool, tracked: bool) -> void:
	var tint: Color = TINTS.get(kind,PAPER)
	c.draw_circle(at,17,INK,true,-1,true)
	c.draw_circle(at,15,tint,false,1.5,true)
	if selected: c.draw_circle(at,20,Color.WHITE,false,2,true)
	if tracked:
		for i in 4:
			var d := Vector2.UP.rotated(i*PI*.5)
			c.draw_line(at+d*20,at+d*27,INK,7,true)
			c.draw_line(at+d*20,at+d*27,Color("74ffda"),4,true)
	var shape: Array = SHAPES.get(kind,SHAPES.pin)
	var outline := PackedVector2Array()
	for i in range(0,shape.size(),2):
		outline.append(at+Vector2(shape[i],shape[i+1]))
	c.draw_colored_polygon(outline,tint)
	match kind:
		"horse": c.draw_circle(at+Vector2(-1,-5),1.6,INK)
		"wolf":
			for side in [-1,1]: c.draw_circle(at+Vector2(side*4,-1),1.5,INK)
			c.draw_circle(at+Vector2(0,5),2,INK)
		"mine": c.draw_circle(at+Vector2(0,7),4,INK)
		"hamlet": c.draw_rect(Rect2(at+Vector2(-2,1),Vector2(4,6)),INK)
		"witch": c.draw_line(at+Vector2(-6,2),at+Vector2(7,2),INK,2)

static func compass(c: Control, at: Vector2) -> void:
	c.draw_circle(at,53,INK,true,-1,true)
	c.draw_circle(at,50,PAPER,false,1.5,true)
	c.draw_circle(at,28,Color("826c45"),false,1,true)
	for i in 8:
		var d := Vector2.UP.rotated(i*PI*.25)
		var tip := at+d*(28 if i%2 == 0 else 17)
		var side := d.orthogonal()*5
		c.draw_colored_polygon(PackedVector2Array([tip,at,at+side]),FLAG if i==0 else PAPER)
		c.draw_colored_polygon(PackedVector2Array([tip,at,at-side]),Color("9c4631") if i==0 else Color("ab8755"))
		if i%2 == 0:
			c.draw_string(ThemeDB.fallback_font,at+d*38+Vector2(-12,6),"NESW"[i>>1],HORIZONTAL_ALIGNMENT_CENTER,24,17,PAPER)
	c.draw_circle(at,4,INK)
	c.draw_circle(at,2,PAPER)
