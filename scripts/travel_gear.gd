extends RefCounted
## Shared miniature meshes for hand, pickup and the transparent catalog renders.
const Builder = preload("res://scripts/bastion.gd")
static var cache := {}
var builder := Builder.new()

static func mesh(id: int) -> Mesh:
	if not cache.has(id):
		var kit := new()
		kit.builder.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		match id:
			640: kit.saddle()
			641: kit.lasso()
			642: kit.feed()
			643: kit.rowboat()
			644: kit.wolf_armor()
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.roughness = .82
		kit.builder.surface.set_material(mat)
		kit.builder.surface.index()
		cache[id] = kit.builder.surface.commit()
	return cache[id]

func piece(x, y, z, width, height, depth, color) -> void:
	builder.box(Vector3(x,y,z)/32.0, Vector3(width,height,depth)/32.0, color)

func saddle() -> void:
	# Wool blanket under a dipped hide seat, raised cantle and horn.
	piece(0,7,0,19,3,12,"72342b")
	piece(0,9,0,17,2,10.75,"ad5429")
	piece(0,10,0,15,1,10,"db8543")
	piece(-7,11,0,4,3,11.25,"99401f")
	piece(-8,13,0,2,2,10,"d77b38")
	piece(6,11,0,4,3,9,"b55729")
	piece(6,13,0,2,3,2,"6e3423")
	piece(6,15,0,3,1,3,"edb95f")
	for side in [-1,1]:
		piece(0,6,side*6,18,6,2,"216770")
		piece(0,3,side*6,18,1,2,"efb554")
		piece(0,7,side*7,15,5,2,"8b4020")
		piece(1,6,side*8,8,5,1,"c16834")
		piece(1,4,side*9,2,8,1,"622f24")
		piece(1,7,side*9.5,1,1,1,"ffd676")
		piece(1,1,side*9,4,1,1,"eeb956")
		for x in [-1,3]: piece(x,-1,side*9,1,4,1,"d78c32")
		piece(1,-3,side*9,5,1,2.1,"ffdc83")

func lasso() -> void:
	# A standing loop, bound knot and a loose fall of twisted rope.
	var hemp := ["ce8337", "ffcd70", "f2a847"]
	for i in 36:
		var a := i*TAU/36
		piece(round(7*cos(a)), 8+round(8*sin(a)), 0, 2, 2, 2+(i%3)*.16, hemp[i%3])
	for i in 10:
		piece(-i*.86, -1-min(i,4)+max(0,i-6), .1, 1.6, 1.8, 1.6+(i%2)*.25, hemp[i%3])
	for i in 7:
		piece(i*.67,-i,0,1.8,1.6,1.6+(i%2)*.25,hemp[i%3])
	piece(0,0,0,5,4,3,"93402a")
	piece(0,0,0,5.25,1,3.25,"ffd879")

func feed() -> void:
	# Bound meadow grasses and yellow flowers.
	var blades := ["53933a", "8bb739", "c9cf45", "70a043"]
	for i in 7:
		for j in 3:
			var h := 12+(i*7+j*3)%6
			piece((i-3)*1.6,h*.5,(j-1)*2,1.65,h,2.1,blades[(i+j)%4])
			piece((i-3)*2,h-1,(j-1)*2.5,1.7,4,1.8,blades[(i+j+1)%4])
	for i in [-1,0,1]:
		var y := 14 if i != 0 else 16
		piece(i*5,y,3,4,2,2,"ffc428")
		piece(i*5,y,3,2,4,2.1,"ffe752")
		piece(i*5,y,4,1.5,1.5,1,"c46219")
	piece(0,6,0,13,4,7,"8b4225")
	piece(0,6,0,13.3,2,7.3,"e09242")
	piece(1,6,4,3,3,2,"ffcc7a")

func wolf_armor() -> void:
	# A raised, hollow collar over articulated iron back and flank plates.
	piece(-2, 9, 0, 15.8, 2, 11.9, "733524")
	for side in [-1, 1]:
		piece(-1, 6, side*5, 17.9, 6.95, 1.95, "a85029")
		piece(-1, 2, side*5, 16, 1, 2, "592923")
		piece(7, 11, side*5, 5, 5.9, 1.95, "742e1c")
		piece(7, 14, side*5, 6.2, 1, 2.12, "de8c38")
		piece(7, 11, side*6, 5, 2, 1, "ce4526")
		piece(7, 11, side*6.5, 1.93, 3, 1.12, "ffca62")
		piece(7+side*2.5, 12, 0, 1, 4, 8.1, "9a4126")
		piece(7+side*2.5, 14, 0, 1.04, .98, 8.06, "eba148")
	for i in 4:
		var x := 4 - 4*i
		var h := 11 - i*.5
		var steel: String = ["7b94a9", "627d93", "738ca2", "52647a"][i]
		piece(x, h, 0, 4, 2, 12, steel)
		piece(x-1.5, h+.5, 0, 1, 1.4, 12.1, "45546a")
		for side in [-1, 1]:
			piece(x, h-3, side*6, 3.97, 6, 2, "425165")
			piece(x+.35, h-3, side*7, 3.3, 5, 1, steel)
			piece(x+.35, h-.45, side*7, 3.35, 1, 1.1, "a6bbca")
			if i == 0:
				piece(x+.3, h-3, side*7.5, 3.4, 5.1, .4, "ac342c")
				piece(x+.3, h-3, side*7.8, 1, 3.7, .4, "e9b458")
				piece(x+.3, h-3, side*7.9, 2.6, 1.3, .4, "e9b458")
			else:
				piece(x+.5, h-4, side*7.5, 1, 1, 1, "e9b458")
	for x in [-5, 3]:
		piece(x, 1.5, 0, 2, 1, 10, "602d22")
		for side in [-1,1]:
			piece(x, 3, side*5, 2, 4, 2.2, "753629")
			piece(x, 3, side*6, 2.5, 1, 1, "dc9335")

func rowboat() -> void:
	piece(0,1,0,20,2,9,"653621")
	for side in [-1,1]:
		for course in 3:
			var color: String = ["91441f", "ba652f", "f2b45e"][course]
			var y := 2+course*1.8
			piece(0,y,side*(4.5+course*.5),18,1.8,1.5,color)
			for end in [-1,1]:
				piece(end*10,y+.5,side*(3.5+course*.5),3,1.8,2,color)
				piece(end*12,y+1,side*(2+course*.5),2,1.8,2,color)
		piece(side*13,5,0,2,6,5,"9e522a")
		piece(side*13,8,0,2,1,6,"f8bf73")
		piece(side*4,4,0,3,1,10,"df8e46")
		piece(side*4,6,side*6,2,2,1,"425565")
