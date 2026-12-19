class_name TexturesPlants
extends RefCounted

const TILE := 64
const W := 7 * TILE
const H := TILE
static var _tex: ImageTexture

static func col_of(id: int) -> int:
	return id - Blocks.Id.SAPLING

static func texture() -> ImageTexture:
	if not _tex:
		var image := build_image()
		image.generate_mipmaps()
		_tex = ImageTexture.create_from_image(image)
	return _tex

# Tapered blades, stems and two-tone leaflets. Coordinates in tile pixels.
static func blade(img: Image, start: Vector2, tip: Vector2, width: float, color: Color, bend := 0.0) -> void:
	var normal := (tip-start).normalized().orthogonal()
	var steps := ceili(start.distance_to(tip)*2)
	for i in steps:
		var t := float(i)/steps
		var center := start.lerp(tip,t) + normal*bend*t*(1-t)
		var radius := width*sin(PI*t)
		for j in range(-int(radius),int(radius)+1):
			var pt := Vector2i(center+normal*j)
			if pt.x >= 0 and pt.y >= 0 and pt.x < img.get_width() and pt.y < img.get_height():
				img.set_pixelv(pt,color.lightened(.13*t) if j >= 0 else color.darkened(.16))

static func crown() -> ImageTexture:
	var img := Image.create(128,128,false,Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 913
	for i in 27:
		var base := Vector2(rng.randf_range(-8,136),rng.randf_range(-8,136))
		var axis := Vector2.from_angle(rng.randf()*TAU)
		blade(img,base,base+axis*30,1,Color("514328"))
		for j in 8:
			var root := base+axis*(j*3.5)
			var dir := axis.rotated(.9 if j%2 else -.9)
			var col := Color("225530").lerp(Color("96c842"),rng.randf())
			blade(img,root,root+dir*rng.randf_range(10,19),rng.randf_range(3,5),col,3)
	img.fix_alpha_edges()
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func build_image() -> Image:
	var strip := Image.create(W,H,false,Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 874
	var colors := [Color("ed4038"),Color("6897ff"),Color("ffcd35"),Color("ff92bc"),Color("ff8529")]
	for id in Blocks.plant_ids():
		var img := Image.create(TILE,TILE,false,Image.FORMAT_RGBA8)
		if id == Blocks.Id.SAPLING:
			blade(img,Vector2(32,66),Vector2(30,9),2.5,Color("985c34"))
			for i in 8:
				var base := Vector2(31,51-i*5)
				blade(img,base,base+Vector2((22-i*1.4)*(1 if i%2 else -1),-12),5,Color("418139").lightened(i*.043),9)
		elif id == Blocks.Id.GRASS_TUFT:
			for i in 38:
				var base := Vector2(rng.randf_range(10,54),65)
				var tip := Vector2(clampf(base.x+rng.randf_range(-22,22),2,61),rng.randf_range(3,48))
				blade(img,base,tip,rng.randf_range(1,2.5),Color("396626").lerp(Color("aeca4b"),rng.randf()),rng.randf_range(-22,22))
		else:
			for i in 3:
				var head := Vector2(13+19*i,12+(i*17+id*7)%21)
				var base := Vector2(32+(i-1)*10,66)
				blade(img,base,head,1.3,Color("458232"))
				for side in [-1,1]:
					var stem := base.lerp(head,.36)
					blade(img,stem,stem+Vector2(13*side,-11),3.4,Color("639832"),5)
				var petals: int = 5+id%4
				for k in petals:
					var dir := Vector2.from_angle(k*TAU/petals+i)
					blade(img,head,head+dir*(8+i),3,colors[id-Blocks.Id.FLOWER_RED])
				img.fill_rect(Rect2i(Vector2i(head)-Vector2i(2,2),Vector2i(5,5)),Color("ffdf68") if id != Blocks.Id.FLOWER_YELLOW else Color("964724"))
		img.fix_alpha_edges()
		strip.blit_rect(img,Rect2i(0,0,TILE,TILE),Vector2i(col_of(id)*TILE,0))
	# White sample for the vertex-colored sapling in the shared plant material.
	strip.fill_rect(Rect2i(0,0,6,6),Color.WHITE)
	return strip
