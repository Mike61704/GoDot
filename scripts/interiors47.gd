extends RefCounted
## Late medieval domestic furnishings. One unit = 5 cm. +Z is the show face.
## Boxes and turned sections take base Y; wheel faces point forward.
const DARK = "482b26"
const OAK = "895034"
const HONEY = "b67543"
const EDGE = "da995b"
const IRON = "403d42"
const TIN = "92969a"
const GOLD = "e9b450"
const CREAM = "f4dfb4"
const FLAX = "ceb387"
const RED = "a9343c"
const ROSE = "d65c47"
const SEA = "287576"
const BLUE = "37507a"
const LEAF = "699247"
const MOSS = "385639"
const CLAY = "bc6041"
const INK = "292331"
const SIDES = [-1, 1]
static var _cache := {}
var surface := SurfaceTool.new()
var cube := BoxMesh.new()
var lathe := CylinderMesh.new()
var bounds := AABB()
var first := true

static func catalog() -> Dictionary:
	return {
		900: ["Cobalt Plate Dresser", [5, 1, 1]],
		901: ["Butcher Block", [4, 0, 1]],
		902: ["Kneading Trough", [3, 1]],
		903: ["Butter Dasher", [3, 0, 1]],
		904: ["Hand Quern", [1, 3, 1]],
		905: ["Brick Bread Oven", [1, 5, 1, 0, 1]],
		906: ["Soup Kettle Tripod", [1, 0, 2, 0, 1]],
		907: ["Copper Fish Pan", [1, 0, 2]],
		908: ["Kitchen Knife Stand", [2, 0, 2]],
		909: ["Salt Cellar and Spoon", [1, 1, 1]],
		910: ["Harvest Loaf Basket", [2, 1]],
		911: ["Cheese Tasting Board", [2, 0, 1]],
		912: ["Apple Picking Pail", [2, 0, 1]],
		913: ["Honey Crock", [1, 1, 1]],
		914: ["Garlic Drying Tree", [2]],
		915: ["Cabbage Bin", [3]],
		916: ["Root Cellar Sacks", [2, 1]],
		917: ["Berry Tart Stand", [1, 1, 1]],
		918: ["Herb Chopping Slab", [1, 1, 1]],
		919: ["Spice Drawer Tower", [3, 1, 1]],
		920: ["Taproom Counter", [6, 0, 1]],
		921: ["Cellar Tasting Cask", [4, 0, 2]],
		922: ["Wine Bottle Rack", [4, 0, 0, 2]],
		923: ["Tankard Round", [2, 0, 1]],
		924: ["Mead Horn Cradle", [1, 0, 1]],
		925: ["Dice Cup and Stakes", [1, 0, 1]],
		926: ["Morris Game Board", [2, 1]],
		927: ["Inn Key Board", [3, 0, 1]],
		928: ["Minstrel Lute", [3, 0, 1]],
		929: ["Hearth Harp", [4, 0, 1]],
		930: ["Festival Drum", [2, 0, 1]],
		931: ["Tavern Settle", [5]],
		932: ["Rush Seat Stool", [2]],
		933: ["Roast Goose Platter", [1, 2]],
		934: ["Banquet High Table", [6, 1, 1]],
		935: ["Three Arm Candlestick", [0, 0, 2]],
		936: ["Library Step Stool", [3, 0, 1]],
		937: ["Alewife Chalk Menu", [3, 0, 1]],
		938: ["Pickled Egg Jar", [1, 0, 0, 2]],
		939: ["Inn Bell", [1, 0, 2]],
		940: ["Curtained Tester Bed", [8, 1, 1]],
		941: ["Rocking Cradle", [4]],
		942: ["Linen Press", [5, 0, 1]],
		943: ["Blanket Ladder", [3]],
		944: ["Dressing Glass", [4, 2, 1, 2]],
		945: ["Slipper Chest", [3, 0, 1]],
		946: ["Peg Rail Coat Tree", [3, 0, 1]],
		947: ["Bathing Tub", [5, 0, 2]],
		948: ["Ewer Washstand", [3, 2]],
		949: ["Washboard Pail", [2, 0, 1]],
		950: ["Laundry Horse", [3]],
		951: ["Birch Broom and Pan", [2, 0, 1]],
		952: ["Log Scuttle", [2, 0, 2]],
		953: ["Fireplace Irons", [1, 0, 3]],
		954: ["Ember Guard", [1, 0, 3]],
		955: ["Carved Rocking Horse", [4, 0, 1]],
		956: ["Nursery Dollhouse", [3]],
		957: ["Sewing Hamper", [2, 0, 1]],
		958: ["Patchwork Pouffe", [2]],
		959: ["Folding Privacy Screen", [6, 0, 1]],
		960: ["Mercer Bolt Stand", [5, 0, 1]],
		961: ["Tailor Dress Form", [3, 0, 1]],
		962: ["Hatter Perch", [3]],
		963: ["Cobbler Last", [2, 0, 1]],
		964: ["Counting Balance", [1, 0, 3]],
		965: ["Money Changer Tray", [1, 0, 2]],
		966: ["Counting Frame", [2, 0, 1]],
		967: ["Jeweler Velvet Case", [1, 0, 2, 1]],
		968: ["Perfume Carousel", [1, 0, 1, 3]],
		969: ["Apothecary Pigeonholes", [5, 1, 1, 2]],
		970: ["Distillation Alembic", [1, 1, 2, 2]],
		971: ["Dye Vat", [3, 0, 2]],
		972: ["Wool Carding Paddles", [2, 0, 1]],
		973: ["Embroidery Hoop", [2, 0, 1]],
		974: ["Rushlight Maker", [2, 0, 1]],
		975: ["Poultry Market Rail", [4, 0, 1]],
		976: ["Fishmonger Ice Box", [3, 1, 1]],
		977: ["Tallow Dip Rack", [3, 0, 1]],
		978: ["Candied Nut Cones", [2, 1]],
		979: ["Florist Tiered Display", [4, 2]],
		980: ["Scribe Writing Desk", [5, 0, 1]],
		981: ["Scroll Cylinder", [2, 0, 1]],
		982: ["Mapmaking Table", [4, 1, 1]],
		983: ["Illuminated Psalter", [2, 0, 1]],
		984: ["Hourglass Cage", [1, 0, 1, 2]],
		985: ["Brass Star Dial", [1, 0, 2]],
		986: ["Sealed Letter Bundle", [1, 0, 1]],
		987: ["Bookbinding Screw Press", [4, 0, 2]],
		988: ["Manuscript Lectern", [4, 0, 1]],
		989: ["Painting Easel", [4, 0, 1]],
		990: ["Pigment Palette", [1, 1]],
		991: ["Chapel Kneeler", [3, 0, 1]],
		992: ["Votive Candle Steps", [1, 2, 1]],
		993: ["Reliquary Shrine", [2, 2, 2, 1]],
		994: ["Herald Pennant", [3, 0, 1]],
		995: ["Falcon Perch", [3, 0, 1]],
		996: ["Songbird Cage", [2, 0, 2]],
		997: ["Travel Pack Frame", [3, 0, 1]],
		998: ["Pilgrim Staff Stand", [3, 0, 1]],
		999: ["Doorstep Boot Scraper", [2, 0, 1]],
	}

static func model(id: int) -> Mesh:
	if _cache.has(id): return _cache[id]
	var m := new()
	m.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	m.lathe.radial_segments = 12
	m.lathe.rings = 0
	m.build(id)
	if m.first: return null
	var offset: Vector3 = -m.bounds.get_center()
	offset.y = -m.bounds.position.y
	m.surface.index()
	var arrays := m.surface.commit_to_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in vertices.size(): vertices[i] = (vertices[i] + offset) / 20.0
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = .84
	mesh.surface_set_material(0, mat)
	_cache[id] = mesh
	return mesh

func emit(faces: PackedVector3Array, pos: Vector3, rot: Basis, tint: String):
	var color := Color(tint).srgb_to_linear()
	var normal_basis := rot.inverse().transposed()
	for i in range(0, faces.size(), 3):
		var normal := Plane(faces[i], faces[i+1], faces[i+2]).normal
		if normal.is_zero_approx(): continue
		surface.set_normal((normal_basis * normal).normalized())
		surface.set_color(color)
		for j in 3:
			var point := pos + rot * faces[i+j]
			bounds = AABB(point, Vector3.ZERO) if first else bounds.expand(point)
			first = false
			surface.add_vertex(point)

func box(x, y, z, w, h, d, c, tilt=0.0, yaw=0.0):
	var rot := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, tilt)
	emit(cube.get_faces(), Vector3(x, y+h*.5, z), rot * Basis.from_scale(Vector3(w, h, d)), c)

func turn(x, y, z, r, h, c, top=-1.0):
	lathe.bottom_radius = r
	lathe.top_radius = top if top >= 0 else r
	lathe.height = h
	emit(lathe.get_faces(), Vector3(x, y+h*.5, z), Basis.IDENTITY, c)

func wheel(x, y, z, r, d, c):
	lathe.bottom_radius = r
	lathe.top_radius = r
	lathe.height = d
	emit(lathe.get_faces(), Vector3(x, y, z), Basis(Vector3.RIGHT, PI*.5), c)

func feet(w, d, h):
	for x in SIDES:
		for z in SIDES:
			box(x*(w*.5-1.5), 0, z*(d*.5-1.5), 2, h, 2, OAK)
			box(x*(w*.5-1.5), .6, z*(d*.5-1.5), 2.25, .8, 2.25, HONEY)

func cupboard(w, d, h):
	feet(w, d, 4)
	box(0, 3, 0, w, h-4, d, DARK)
	box(0, 2, 0, w+.6, 1.4, d+.6, HONEY)
	for a in SIDES:
		var x = a*w*.25
		box(x, 3.6, d*.5, w*.48, h-5, 1, OAK)
		box(x, 4.7, d*.5+.6, w*.48-2, h-7.2, .5, HONEY)
		for y in [5, h-3]: box(a*(w*.5-2), y, d*.5+1, 3, .8, .5, IRON)
		wheel(a*1.6, h*.55, d*.5+1.3, .6, 1, GOLD)
	box(0, h-1, 0, w+2, 1, d+2, HONEY)


func jug(x, y, z, c):
	turn(x, y, z, 1.5, 1, c, 2.3)
	turn(x, y+1, z, 2.3, 2.5, c, 1.85)
	turn(x, y+3.5, z, 1.85, 1, c, 1)
	turn(x, y+4.5, z, 1, 1.5, c)
	turn(x, y+5.8, z, 1.3, .5, CREAM)
	turn(x, y+6.3, z, 1, .1, DARK)
	box(x+2.6, y+2, z, .6, 3, .7, c)
	box(x+1.8, y+4.8, z, 2, .55, .7, c)
	box(x+2, y+2, z, 1.4, .55, .7, c)

func flask(x, y, z, c, h=6):
	turn(x, y, z, 1.35, h*.55, c)
	turn(x, y+h*.55, z, 1.35, h*.18, c, .55)
	turn(x, y+h*.73, z, .55, h*.27, c)
	turn(x, y+h-.6, z, .75, .5, GOLD)
	turn(x, y+h, z, .46, .5, HONEY)
	box(x, y+h*.19, z+1.3, 1.5, h*.24, .2, CREAM)

func dish(x, y, z, r, c, food):
	turn(x, y, z, r*.63, r*.55, c, r)
	turn(x, y+r*.55, z, r, .35, CREAM)
	turn(x, y+r*.55+.35, z, r*.86, .1, food)

func tray(w, d):
	box(0, 0, 0, w, 1, d, HONEY)
	for a in SIDES:
		box(a*(w*.5-.4), 1, 0, .8, 1.6, d, OAK)
		box(0, 1, a*(d*.5-.4), w-1.6, .7, .8, EDGE)

func loaf(x, y, z):
	box(x, y, z, 7, 1.5, 3.5, HONEY)
	box(x, y+1.5, z, 6, 1, 3, EDGE)
	for i in [-2, 0, 2]: box(x+i, y+2.5, z, .5, .15, 2.3, CREAM, 0, .4)

func rack(w, h, d):
	for a in SIDES:
		box(a*(w*.5-.7), 0, 0, 1.4, h, d, OAK)
		box(a*(w*.5-.7), 0, 0, 1.65, 2, d+.6, DARK)
	box(0, h-1, 0, w+1, 1.4, d+1, HONEY)
	box(0, 2, 0, w-.8, 1, d+.1, HONEY)

func candle(x, y, z, h):
	turn(x, y, z, 1.6, .6, GOLD)
	turn(x, y+.6, z, 1, h, CREAM)
	turn(x, y+h+.6, z, .15, .55, INK)
	turn(x, y+h+1, z, .54, 1.5, "ffac36", .1)

func bale(x, y, z, w, d, c):
	box(x, y, z, w, 2, d, c)
	box(x, y+.6, z+d*.5, w-.4, .55, .2, CREAM)
	for a in SIDES: box(x+a*w*.32, y-.05, z, .6, 2.12, d+.25, FLAX)

func blossom(x, y, z, c):
	box(x, y, z, 2, .9, 1, c)
	box(x, y-.45, z, .9, 1.8, 1.1, c)
	box(x, y+.15, z+.55, .65, .6, .3, GOLD)

func board(w, d, h):
	feet(w, d, h-1)
	box(0, h-3, 0, w-1, 2, d-1, DARK)
	for i in [-1, 0, 1]: box(0, h-1, i*d/3.0, w, 1, d/3.0-.06, HONEY if i else OAK)

func hoop(x, y, z, r, h):
	turn(x, y, z, r, h, HONEY)
	for i in [.12, .78]: turn(x, y+h*i, z, r+.1, h*.1, IRON)
	turn(x, y+h, z, r*.88, .08, DARK)

func mug(x, y, z):
	hoop(x, y, z, 1.7, 3.8)
	turn(x, y+3.9, z, 1.55, .55, CREAM)
	box(x+2.4, y+.65, z, .55, 2.6, .6, TIN)
	for i in [.65, 2.8]: box(x+2, y+i, z, 1, .45, .6, TIN)

func fruit(x, y, z, c):
	turn(x, y, z, 1, 1.4, c, 1.55)
	turn(x, y+1.4, z, 1.55, 1, c, 1.1)
	box(x, y+2.4, z, .3, .8, .3, DARK, .2)
	box(x+.5, y+2.55, z, 1, .45, .6, MOSS, .4)

func build(id: int):
	if id < 920: kitchen(id)
	elif id < 940: tavern(id)
	elif id < 960: household(id)
	elif id < 980: trades(id)
	else: hall(id)

func kitchen(id):
	match id:
		900:
			cupboard(24, 10, 16)
			box(0, 16, -4, 22, 18, 1, DARK)
			for a in SIDES: box(a*11, 16, -2, 1.3, 19, 6, OAK)
			for y in [16, 25]:
				box(0, y, -2, 20.8, 1, 6.3, HONEY)
				for x in [-7, 0, 7]:
					wheel(x, y+4.3, -2, 3.3, 1, CREAM)
					wheel(x, y+4.3, -1.4, 2.9, .3, BLUE)
					wheel(x, y+4.3, -1.2, 2.5, .2, CREAM)
					box(x, y+3.3, -1, 1.5, 1.5, .4, BLUE, PI/4)
				box(0, y+2, 0, 23, .7, .8, EDGE)
			box(0, 34, -2, 25, 1.5, 7, HONEY)
		901: # Butcher Block
			board(16, 12, 16)
			for i in 6: box(i*2.5-6.25, 16, 0, 2.45, 2, 11, EDGE if i%2 else HONEY)
			box(-2, 17.7, -1, 5, 3, .5, TIN, -.15)
			box(2, 20, -1, 5, 1, .85, DARK, -.15)
			wheel(3, 20.35, -.55, .25, .2, GOLD)
			for i in 3: wheel(-3+i*2, 19, 3, 1, 1.7, RED)
		902: # Kneading Trough
			feet(22, 11, 10)
			box(0, 8, 0, 20, 2, 10, DARK)
			for a in SIDES:
				box(a*10, 10, 0, 1.5, 5, 11, OAK, -a*.22)
				box(0, 10, a*5, 22, 4, 1, HONEY)
			for x in [-5, 1, 6]: turn(x, 10, 0, 3, 4, FLAX, 2)
			turn(6, 14, 0, 2, .45, CREAM, 1)
			box(-5, 14, 0, 2, 1.5, 12, EDGE)
			box(-5, 14.3, 0, .9, .9, 16, OAK)
		903: # Butter Dasher
			hoop(0, 0, 0, 4.8, 13)
			turn(0, 13.1, 0, 5.2, 1, OAK, 4.4)
			turn(0, 14.1, 0, 2, .8, EDGE)
			turn(0, 14.9, 0, .7, 10, HONEY)
			box(0, 24, 0, 6, 1.5, 1.5, DARK)
		904: # Hand Quern
			turn(0, 0, 0, 7, 2, OAK)
			turn(0, 2, 0, 6.6, 3, "857874")
			turn(0, 5, 0, 6.4, 3, "b8aca0", 6)
			turn(0, 8, 0, 2, .15, DARK)
			turn(4, 8, 0, 1, .8, IRON)
			turn(4, 8.8, 0, .7, 4, HONEY)
			turn(4, 12.8, 0, .9, .7, EDGE)
			for i in 6: box(0, 8.1, 0, .5, .15, 3, FLAX, 0, i*.5)
		905: # Brick Bread Oven
			box(0, 0, 0, 26, 12, 19, "78645a")
			box(0, 2, 9.5, 17, 9, .4, INK)
			for i in 5: wheel(i*3-6, 4, 10, 1.45, 1, HONEY)
			box(0, 12, 1, 28, 2, 23, FLAX)
			for i in 5: box(0, 14+i*2.5, -1, 26-i*3, 2.5, 19-i, CLAY if i%2 else "a74d36")
			box(0, 14, 8.6, 14, 6, .5, INK)
			box(0, 20, 8.6, 10, 2, .5, INK)
			for a in SIDES:
				box(a*8, 14, 8.7, 2.5, 6, 2, FLAX)
				box(a*6.6, 20, 8.5, 3, 3, 3, FLAX, -a*.4)
			box(0, 22, 8.3, 11, 2, 4, CREAM)
			box(0, 26, -3, 7, 6, 7, OAK)
			box(0, 31, -3, 8, 1.7, 8, DARK)
			loaf(-2, 14, 10)
		906: # Soup Kettle Tripod
			for a in SIDES: box(a*6, 0, 0, 1, 20, 1, IRON, a*.52)
			box(0, 0, -3, .9, 18, 1, IRON)
			box(0, 17, -1, 4, 1.5, 5, TIN)
			box(0, 10, 0, .5, 7, .5, IRON)
			for a in SIDES: box(a*3, 7, 0, .5, 6, .5, IRON, a*.97)
			turn(0, 2, 0, 4, 3, IRON, 6)
			turn(0, 5, 0, 6, 3, IRON, 5)
			turn(0, 8, 0, 5.4, .7, TIN)
			turn(0, 8.7, 0, 4.9, .2, CLAY)
			for i in 5: box(sin(i*4)*3, 8.9, cos(i*4)*3, 1, .4, 1, LEAF if i%2 else FLAX)
		907: # Copper Fish Pan
			turn(-3, 0, 0, 5, 1.8, CLAY, 6)
			turn(-3, 1.8, 0, 5.6, .1, IRON)
			box(6, 1, 0, 8, .8, 1.3, OAK)
			for z in [-1.6, 1.6]:
				box(-3, 1.9, z, 6, 1.4, 2, TIN)
				box(.4, 2, z, 1.6, .7, 2.8, SEA)
				box(-5, 3.3, z, .65, .2, .65, INK)
				for i in 3: box(-3+i, 3.3, z, .3, .12, 1.6, CREAM, 0, .4)
		908: # Kitchen Knife Stand
			box(0, 0, 0, 12, 1, 6, DARK)
			box(0, 1, 0, 10, 6, 4, HONEY)
			for i in 4:
				var x = i*2.4-3.6
				box(x, 7, 0, 1.6, i+1, .5, TIN)
				box(x, 8+i, 0, 1.8, .45, 1, GOLD)
				box(x, 8.45+i, 0, 1.1, 3.5, .9, OAK)
				wheel(x, 10+i, .5, .23, .2, GOLD)
		909: # Salt Cellar and Spoon
			tray(14, 8)
			dish(-2, 1, 0, 3.4, BLUE, CREAM)
			turn(-2, 3.3, 0, 2.5, 1.4, CREAM, .7)
			turn(4, 1, 1, 1.4, .6, GOLD)
			box(4, 1, -1, .7, .6, 5, GOLD)
		910: # Harvest Loaf Basket
			tray(17, 10)
			for i in 3: box(0, 1.8+i*.7, 4.7, 16, .71, .8, FLAX if i%2 else HONEY)
			for x in [-4, 4]:
				for z in [-2, 2]: loaf(x, 1, z)
			loaf(0, 3.5, 0)
		911: # Cheese Tasting Board
			box(0, 0, 0, 17, .85, 10, HONEY)
			turn(-3, .85, 0, 4, 3, GOLD)
			turn(-3, 3.85, 0, 3.9, .15, "ffe39b")
			for i in 5: turn(-3+sin(i*4)*2, 4, cos(i*4)*2, .48, .1, HONEY)
			for i in 3: box(3+i*1.6, .85, 1, 1.35, 2, 5, "ffe39b")
			box(4, .85, -3, 5, .4, 1.4, TIN)
			box(7, .85, -3, 2.6, .7, 1, DARK)
		912: # Apple Picking Pail
			hoop(0, 0, 0, 5, 6)
			for i in 6: fruit(sin(i*PI/3)*3, 6.08, cos(i*PI/3)*3, RED if i%3 else LEAF)
			fruit(0, 6.08, 0, ROSE)
			for a in SIDES: box(5*a, 4, 0, .6, 8, .7, IRON)
			box(0, 12, 0, 10.6, .6, .7, IRON)
			box(0, 11.8, 0, 5, 1, 1, HONEY)
		913: # Honey Crock
			turn(0, 0, 0, 2.6, 3, CLAY, 4)
			turn(0, 3, 0, 4, 2, CLAY, 3)
			turn(0, 5, 0, 3.4, .6, CREAM)
			turn(0, 5.6, 0, 3, .1, GOLD)
			box(1, 5, 0, .55, 6.5, .55, HONEY, -.4)
			for i in 3: turn(2, 9.6+i*.55, 0, 1, .42, EDGE)
			box(-1, 4, 3.2, .8, 1.8, .6, GOLD)
		914: # Garlic Drying Tree
			turn(0, 0, 0, 4, 1.4, OAK, 3)
			turn(0, 1.4, 0, .6, 16, HONEY)
			box(0, 16, 0, 14, 1, 1, OAK)
			for x in [-5, -2, 2, 5]:
				box(x, 6, 0, .35, 10, .35, FLAX)
				for i in 3:
					var y = 5+i*3+sin(x)*1.3
					turn(x, y, 0, .8, 1.4, CREAM, 1.55)
					turn(x, y+1.4, 0, 1.55, 1.2, CREAM, .45)
		915: # Cabbage Bin
			tray(18, 12)
			for a in SIDES:
				for x in [-8, 8]: box(x, 1, a*5, 1, 6, 1, OAK)
				for y in [2, 4.5]: box(0, y, a*5.6, 18, 1.6, .7, HONEY)
				box(a*8.6, 2, 0, .7, 4, 10, HONEY)
			for x in [-5, 0, 5]:
				for z in [-2.4, 2.4]:
					turn(x, 1, z, 2, 5, MOSS, 2.55)
					turn(x, 6, z, 2.5, 1.6, LEAF, 1.8)
					box(x, 7.6, z, 2, .35, .5, "abc76b", 0, x+z)
		916: # Root Cellar Sacks
			for x in [-4, 4]:
				var h = 10+x*.55
				turn(x, 0, 0, 3.5, h*.7, FLAX, 4.6)
				turn(x, h*.7, 0, 4.6, h*.3, FLAX, 1.4)
				turn(x, h, 0, 1.6, .9, OAK)
				turn(x, h+.9, 0, 1.4, 2, FLAX, 2.6)
				box(x, 2, 4, 3, 3, .35, CREAM)
				box(x, 2.6, 4.2, 1.6, 1.6, .3, RED, PI/4)
		917: # Berry Tart Stand
			turn(0, 0, 0, 4, 1, SEA, 2)
			turn(0, 1, 0, 1, 4, GOLD)
			turn(0, 5, 0, 5, 1.2, SEA, 7)
			turn(0, 6.2, 0, 6, 1.5, EDGE)
			turn(0, 7.7, 0, 5.5, .2, RED)
			for i in 12: turn(sin(i*PI/6)*4.4, 7.9, cos(i*PI/6)*4.4, .9, .7, ROSE if i%2 else BLUE)
			for i in [-2, 0, 2]: box(i, 7.9, 0, .65, .4, 6, CREAM, 0, .3)
		918: # Herb Chopping Slab
			box(0, 0, 0, 15, 1.5, 9, "887d76")
			for i in 6:
				box(-3+i*.6, 1.5, 0, .45, .4, 6, MOSS, 0, i*.11)
				box(-3+i*.8, 1.9, 2, 1.2, .45, 2, LEAF, 0, i*.26)
			box(4, 1.5, -1, 1.4, .5, 5, TIN)
			box(4, 1.5, 2.4, 1, .8, 3, OAK)
		919: # Spice Drawer Tower
			rack(16, 25, 8)
			box(0, 3, 0, 13.5, 21, 7, DARK)
			for i in 4:
				for x in [-4.3, 0, 4.3]:
					box(x, 3.1+i*5, 4, 4, 4.7, 1, OAK if i%2 else HONEY)
					box(x, 5.6+i*5, 4.55, 2.6, 1, .2, CREAM)
					wheel(x, 4.35+i*5, 4.8, .55, .8, GOLD)

func tavern(id):
	match id:
		920: # Taproom Counter
			board(36, 13, 19)
			for i in 8: box(i*4.2-14.7, 2, 5, 4.1, 14, 1, HONEY if i%2 else OAK)
			for y in [2, 14]: box(0, y, 5.8, 35, 1.6, 1.2, DARK)
			for x in [-15, 0, 15]: box(x, 2, 7, 1, 1, 4, IRON)
			box(0, 3, 8, 36, 1, 1, GOLD)
			mug(-11, 19, 2)
			jug(8, 19, -1, SEA)
		921: # Cellar Tasting Cask
			for a in SIDES:
				box(a*5, 0, 0, 3, 6, 14, OAK)
				box(0, 2, a*5, 15, 2, 2, HONEY)
			wheel(0, 10, 0, 7, 13, HONEY)
			for a in SIDES: wheel(0, 10, a*5, 7.2, 1.5, IRON)
			wheel(0, 10, 6.6, 6.5, .4, DARK)
			wheel(0, 10, 6.9, 5.8, .4, OAK)
			wheel(0, 7, 8, 1, 3, GOLD)
			box(0, 5, 9, .9, 4, 1, GOLD)
			box(0, 9, 9, 3, .8, 1, DARK)
		922: # Wine Bottle Rack
			rack(22, 24, 10)
			for i in 3:
				var y = 3+i*6.6
				if i: box(0, y-1, 0, 20, 1, 10.2, HONEY)
				for x in [-7, -2.4, 2.4, 7]:
					if i == 2 and x == -7: continue
					wheel(x, y+2, 0, 2, 8, MOSS if i%2 else RED)
					wheel(x, y+2, 5, .9, 2.4, SEA)
					wheel(x, y+2, 6.3, .7, .55, FLAX)
		923: # Tankard Round
			turn(0, 0, 0, 7, .85, OAK)
			turn(0, .85, 0, 6.6, .35, HONEY)
			for x in [-3, 2]:
				for z in [-2.5, 2.5]: mug(x, 1.2, z)
		924: # Mead Horn Cradle
			tray(16, 7)
			for a in SIDES: box(4*a, 1, 0, 1.3, 3.1+a*1.4, 4, OAK)
			for i in 9:
				var ang = 1.52-i*.16
				var radius = .48+i*.29
				lathe.bottom_radius = radius
				lathe.top_radius = radius+.27
				lathe.height = 1.65
				emit(lathe.get_faces(), Vector3(-6+sin(i*.16)*9, 3+9*(1-cos(i*.16)), 0), Basis(Vector3.BACK, -ang), GOLD if i in [1, 8] else CREAM)
			turn(2.9, 10.12, 0, 2.65, .22, DARK)
		925: # Dice Cup and Stakes
			turn(-4, 0, 0, 2.5, 5, OAK, 2)
			for y in [.5, 4]: turn(-4, y, 0, 2.55-y*.09, .5, GOLD)
			turn(-4, 5, 0, 1.7, .1, DARK)
			for x in [1, 4]:
				box(x, 0, 1, 2.5, 2.5, 2.5, CREAM)
				for a in SIDES: wheel(x+a*.55, 1.25+a*.55, 2.3, .24, .16, INK)
				turn(x, 2.5, 1, .26, .1, INK)
			for i in 4: turn(i*1.6, 0, -2, .85, .35+i*.24, GOLD)
		926: # Morris Game Board
			box(0, 0, 0, 15, 1, 15, OAK)
			box(0, 1, 0, 14, .3, 14, FLAX)
			for r in [2, 4, 6]:
				for a in SIDES:
					box(a*r, 1.3, 0, .22, .1, 2*r, DARK)
					box(0, 1.3, a*r, 2*r, .1, .22, DARK)
					turn(a*r, 1.4, r, .8, .6, INK if a<0 else RED)
			for a in SIDES:
				box(a*4, 1.3, 0, 4, .1, .24, DARK)
				box(0, 1.3, a*4, .24, .1, 4, DARK)
				turn(0, 1.4, a*4, .8, .6, RED if a<0 else INK)
		927: # Inn Key Board
			rack(17, 19, 3)
			box(0, 3, 0, 14.4, 15, 2, HONEY)
			for i in 4:
				var x = i*3.5-5.25
				wheel(x, 15, 2, .52, 2.4, IRON)
				if i == 2: continue
				wheel(x, 14, 2.6, 1.4, .6, GOLD)
				wheel(x, 14, 3, .8, .3, DARK)
				box(x, 7+i, 2.6, .6, 7-i, .6, GOLD)
				box(x+.6, 7+i, 2.6, 1.4, 1, .6, GOLD)
		928: # Minstrel Lute
			box(0, 0, 0, 11, 1.5, 6, DARK)
			wheel(0, 6, 0, 5, 3, OAK)
			wheel(0, 9, 0, 4, 2.9, HONEY)
			wheel(0, 6, 1.6, 4.6, .45, EDGE)
			wheel(0, 8, 2, 1.5, .5, DARK)
			box(0, 11, 0, 2.2, 14, 2, OAK)
			box(0, 3, 2, 4, 1, .6, DARK)
			for x in [-.6, 0, .6]: box(x, 4, 1.15, .14, 20, .35, CREAM)
			for i in 4: box(0, 21+i, 0, 3.7, .5, .7, GOLD)
		929: # Hearth Harp
			box(0, 0, 0, 16, 2, 6, OAK)
			box(-6, 2, 0, 2, 21, 2, HONEY)
			box(1, 1, 0, 3, 23, 4, OAK, -.51)
			box(0, 20, 0, 17, 2, 3, HONEY, -.18)
			for i in 8:
				var x = i*1.35-4.5
				box(x, 3+i*1.9, 0, .22, 19-i*2.15, .2, CREAM)
				wheel(x, 21-x*.18, 1.6, .4, .55, GOLD)
		930: # Festival Drum
			turn(0, 0, 0, 6, 8, RED)
			for i in 12:
				var ang = i*PI/6
				box(sin(ang)*6, .3, cos(ang)*6, .45, 7.5, .4, FLAX, .32 if i%2 else -.32, ang)
			for y in [0, 7.5]: turn(0, y, 0, 6.35, .85, OAK)
			turn(0, 8.35, 0, 6, .2, CREAM)
			for a in SIDES: box(0, 8.55, 2*a, 10, .5, .6, HONEY, 0, .25)
		931: # Tavern Settle
			board(32, 11, 9)
			for a in SIDES:
				box(a*15, 9, -4, 2, 13, 2, OAK)
				box(a*15, 9, 4, 2, 5, 2, OAK)
				box(a*15, 14, 0, 2.4, 1.3, 11, HONEY)
			for i in 3: box(0, 10+i*3.6, -4, 28, 3.4, 1, HONEY if i%2 else OAK)
			for x in [-7, 7]: box(x, 9, 1, 13.5, 1.6, 8, RED)
		932: # Rush Seat Stool
			for a in SIDES:
				for z in SIDES: box(3.4*a, 0, 3*z, 1.4, 10, 1.4, OAK, .15*a)
				box(0, 3, 3*a, 8, .8, .8, HONEY)
			box(0, 10, 0, 10, 1.3, 10, OAK)
			for i in 8: box(i-3.5, 11.3, 0, .94, .55, 9, FLAX if i%2 else EDGE)
			for a in SIDES: box(0, 11.85, a*3, 9, .2, .55, CREAM)
		933: # Roast Goose Platter
			turn(0, 0, 0, 7, 1, SEA, 8)
			turn(0, 1, 0, 7.5, .4, CREAM)
			box(0, 1.4, -1, 8, 3.5, 6, CLAY)
			box(0, 4.9, -1, 6, 1.4, 5, HONEY)
			for a in SIDES:
				box(a*3, 2, 3, 2.6, 2.6, 4, OAK)
				box(a*3, 3, 5.5, 1, 1, 2.5, CREAM)
				fruit(a*5.6, 1.4, -1, LEAF)
		934: # Banquet High Table
			board(38, 16, 16)
			box(0, 16, 0, 10, .2, 16.6, RED)
			for a in SIDES:
				box(0, 6, a*8.2, 10, 10, .3, RED)
				box(0, 7, a*8.4, 10, .8, .24, GOLD)
				box(0, 10, a*8.4, 3, 3, .3, GOLD, PI/4)
				dish(a*11, 16, 2, 4, SEA, CREAM)
				mug(a*12, 16, -4)
			candle(0, 16.2, 0, 6)
		935: # Three Arm Candlestick
			turn(0, 0, 0, 4, 2, GOLD, 1.2)
			turn(0, 2, 0, .8, 12, GOLD)
			turn(0, 5, 0, 1.3, 2, OAK)
			for a in SIDES:
				box(a*3, 7, 0, 7, 1, 1, GOLD, a*.5)
				turn(a*6, 9, 0, .65, 2.5, GOLD)
				candle(a*6, 11.5, 0, 5)
			candle(0, 14, 0, 6)
		936: # Library Step Stool
			for i in 3:
				var z = 5-i*5
				box(0, 4*i+3, z, 15, 1, 5, HONEY)
				box(0, 4*i+1.5, z+1.7, 13.6, 1.5, 1, OAK)
				for a in SIDES:
					box(6*a, 0, z, 1.6, 4*i+3, 4.9, DARK)
					wheel(6*a, 4*i+2.3, z+2.55, .45, .4, GOLD)
			box(0, 11, -7, 15, 1.5, 1, OAK)
			for a in SIDES:
				box(a*6, 12, -7, 1.3, 8, 1.3, OAK)
			box(0, 20, -7, 14, 1.3, 1.4, HONEY)
		937: # Alewife Chalk Menu
			rack(16, 26, 3)
			box(0, 6, 0, 14, 19, 1, INK)
			for i in 5:
				box(-2, 8+i*2, .6, 6+i%3, .45, .2, CREAM)
				box(4, 8+i*2, .6, 1.4, .5, .2, GOLD)
			box(-1, 19, .6, 4, 4, .25, EDGE)
			box(1, 20, .6, 2.4, 2, .2, CREAM)
			box(-1, 22.6, .8, 5, 1, .3, CREAM)
		938: # Pickled Egg Jar
			turn(0, 0, 0, 3, 1, SEA, 4)
			turn(0, 1, 0, 4, 6, "71a89d")
			for i in 8:
				var ang = i*PI/4
				var x = sin(ang)*3.8
				var z = cos(ang)*3.8
				var y = 1.5+i%2*2.3
				turn(x, y, z, .54, .8, CREAM, 1.06)
				turn(x, y+.8, z, 1.06, 1.5, CREAM, .45)
			turn(0, 7, 0, 4, 1.5, SEA, 3)
			turn(0, 8.5, 0, 3.5, 1, OAK)
			turn(0, 9.5, 0, 1.3, .8, HONEY)
		939: # Inn Bell
			box(0, 0, 0, 9, 1, 9, OAK)
			turn(0, 1, 0, 4.3, .7, IRON)
			turn(0, 1.7, 0, 4, 1, GOLD, 3)
			turn(0, 2.7, 0, 3, 2, GOLD, 1.5)
			turn(0, 4.7, 0, .5, 1, IRON)
			turn(0, 5.7, 0, 1.3, .6, GOLD)

func household(id):
	match id:
		940: # Curtained Tester Bed
			board(27, 38, 7)
			box(0, 7, 0, 25, 4, 36, CREAM)
			box(0, 11, 4, 25, 1.4, 28, SEA)
			box(0, 12.4, -8, 25, .6, 4, FLAX)
			for a in SIDES:
				box(a*6, 11, -14, 11, 2, 6, CREAM)
				for z in SIDES:
					box(a*12, 7, z*17, 1.8, 29, 1.8, OAK)
					turn(a*12, 36, z*17, 1.5, 1.6, GOLD, .5)
					for i in 3: box(a*(12+i%2), 6, z*(16-i*2), 1.3, 27, 2, RED if i%2 else ROSE)
					box(a*12.5, 17, z*14, 2.8, 1.3, 6, GOLD)
			box(0, 33, 0, 27, 2, 38, RED)
			box(0, 32, 0, 27.2, 1, 38.2, GOLD)
		941: # Rocking Cradle
			for a in SIDES:
				box(0, 1, a*7, 12, 1, 1.5, OAK)
				for x in SIDES: box(x*7, 1.7, a*7, 4, 1, 1.5, HONEY, x*.45)
				box(0, 2, a*7, 11, 8, 1.2, HONEY)
				box(0, 10, a*7, 7, 1.5, 1.2, OAK)
				box(0, 5, a*7.7, 3, 3, .4, SEA, PI/4)
				box(a*5, 3, 0, 1, 5, 14, OAK)
			box(0, 3, 0, 10, 4, 13, CREAM)
			box(0, 7, 2, 9, 1.4, 9, SEA)
		942: # Linen Press
			cupboard(24, 12, 25)
			box(0, 25, 0, 23, 2, 10, OAK)
			for i in 3: bale(0, 27+i*2.08, 0, 18-i, 9, CREAM if i%2 else BLUE)
		943: # Blanket Ladder
			for a in SIDES:
				box(a*7, 0, 0, 1.4, 34, 1.4, OAK)
				box(a*7, 0, 0, 2, 1, 6, DARK)
			for i in 4: box(0, 2+i*9, 0, 14, .9, 1, HONEY)
			for i in 3:
				var y = 5+i*9
				var c = [SEA, RED, FLAX][i]
				box(0, y, 1, 11, 7, .8, c)
				box(0, y+1, 1.5, 11, .7, .3, CREAM)
				box(0, y+6, 0, 11, 1, 3, c)
		944: # Dressing Glass
			board(22, 10, 15)
			box(0, 15, -3, 2, 5, 1, OAK)
			wheel(0, 26, -3, 9, 2, OAK)
			wheel(0, 26, -1.9, 8, .5, GOLD)
			wheel(0, 26, -1.5, 7, .45, "93b9c0")
			for x in [-3, -1]: box(x, 23, -1.2, .7, 7, .2, "d5eeed", -.55)
			flask(6, 15, 2, RED, 4)
			turn(-7, 15, 1, 2, 2, CREAM)
			turn(-7, 17, 1, 2.2, .6, GOLD)
		945: # Slipper Chest
			cupboard(18, 9, 11)
			for a in SIDES:
				box(a*3, 0, 8, 4, 1, 7, DARK)
				box(a*3, 1, 9, 4, 2, 5, RED)
				box(a*3, 3, 8, 4, .5, 1, GOLD)
		946: # Peg Rail Coat Tree
			for a in SIDES: box(0, .05*a, 0, 14, 1.2, 2, OAK, 0, a*.75)
			turn(0, 1, 0, 1.1, 30, OAK)
			turn(0, 31, 0, 1.6, 2, EDGE, .6)
			for a in SIDES: box(a*3, 26, 0, 7, 1, 1, HONEY, a*.5)
			for i in 4: box(3+i, 7-i%2, 0, 1.1, 21+i%2, 3+i%2, SEA if i%2 else BLUE)
			turn(-5, 28, 0, 4, .6, FLAX)
			turn(-5, 28.6, 0, 2.4, 2.4, HONEY, 2)
		947: # Bathing Tub
			for i in 16:
				var ang = i*PI/8
				box(sin(ang)*10, 0, cos(ang)*10, 4, 11, 1.1, HONEY if i%2 else OAK, 0, ang)
			for y in [2, 8]: turn(0, y, 0, 10.8, 1, IRON)
			turn(0, 9, 0, 9.6, .2, "5999ab")
			box(0, 11, -5, 21, 1, 3, HONEY)
			box(-5, 12, -5, 3, 1, 2, CREAM)
			for x in [2, 4]: turn(x, 9.2, 3, 1.1, .35, CREAM)
		948: # Ewer Washstand
			board(18, 10, 15)
			dish(-3, 15, 0, 4.7, CREAM, SEA)
			jug(5, 15, 0, BLUE)
			box(4, 9, 5.2, 5, 6, .5, CREAM)
			box(4, 10, 5.5, 5, .55, .2, SEA)
		949: # Washboard Pail
			hoop(0, 0, 0, 6, 8)
			turn(0, 8.1, 0, 5.2, .2, SEA)
			box(0, 8, -1, 8, 12, 1, OAK)
			for i in 8: box(0, 9+i*1.2, -.3, 6, .6, .6, FLAX)
			box(-3, 8.3, 3, 4, 1, 2, CREAM)
		950: # Laundry Horse
			for a in SIDES:
				box(a*10, 0, 0, 2, 1, 11, OAK)
				box(a*10, 1, 0, 1.3, 23, 1.4, HONEY)
			box(0, 22, 0, 22, 1, 1, OAK)
			for i in 3:
				var x = i*6-6
				box(x, 6+i*3, 0, 5.5, 17.2-i*3, 1.4, CREAM if i%2 else FLAX)
				for j in [7, 8]: box(x, j+i*3, .75, 5.5, .4, .2, BLUE)
				box(x, 22, 0, .7, 2, 2, OAK)
		951: # Birch Broom and Pan
			for i in 8: box(-6+i*.8, 0, 0, .85, 7, 2, EDGE if i%2 else FLAX, (i-3.5)*.13)
			box(-3, 5, 0, 4, 2, 2.3, OAK)
			turn(-3, 7, 0, .65, 22, HONEY)
			box(4, 0, 1, 8, .6, 7, IRON)
			for a in SIDES: box(4+a*3.8, .6, 1, .5, 2, 7, TIN)
			box(4, .6, -2, 8, 2, .6, IRON)
			turn(4, 2, -2, .65, 12, OAK)
		952: # Log Scuttle
			for i in 5: wheel(i*3-6, 2, 0, 1.6, 10, OAK)
			for i in 4:
				wheel(i*3-4.5, 5, 0, 1.55, 11, DARK)
				wheel(i*3-4.5, 5, 5.6, 1.35, .3, EDGE)
			for a in SIDES:
				box(0, 0, a*4, 17, 1, 1, IRON)
				for x in SIDES: box(x*8, 1, a*4, 1, 7, 1, IRON)
				box(a*8, 8, 0, 1, 1, 10, TIN)
		953: # Fireplace Irons
			turn(0, 0, 0, 5, 1.4, IRON)
			turn(0, 1.4, 0, .65, 20, IRON)
			box(0, 19, .4, 13, .8, 1.8, IRON)
			for x in [-5, -2, 2, 5]:
				turn(x, 4, 1, .32, 16, IRON)
				turn(x, 18, 1, .6, 4, OAK)
				turn(x, 22, 1, .75, .65, GOLD)
			box(-5, 2, 1, 3, 4, .5, TIN)
			box(4.5, 3, 1, 3, 1.1, .65, IRON)
			box(2, 2, 1, 2.5, 3, 1.5, FLAX)
		954: # Ember Guard
			for a in SIDES:
				box(a*10, 0, 0, 2, 1, 7, IRON)
				box(a*10, 1, 0, 1, 14, 1, IRON)
				turn(a*10, 15, 0, .85, 1, GOLD)
			for y in [2, 13]: box(0, y, 0, 20, 1, 1, IRON)
			for i in 9:
				box(i*2-8, 3, 0, .55, 10, .55, TIN)
				box(i*2-8, 7, 0, 1.4, 1.4, .75, GOLD, PI/4)
		955: # Carved Rocking Horse
			for a in SIDES:
				box(0, 0, a*3, 15, 1.4, 1.5, OAK)
				for x in SIDES:
					box(x*8, 1, a*3, 4, 1.4, 1.5, HONEY, x*.55)
					box(x*5, 1, a*3, 1.6, 7, 1.4, HONEY, x*.2)
			box(0, 7, 0, 14, 4, 7, HONEY)
			box(-1, 11, 0, 7, 1, 8, RED)
			box(5, 10, 0, 4, 6, 4, EDGE, -.28)
			box(7, 15, 0, 7, 3, 4, HONEY)
			for a in SIDES:
				wheel(6, 17, a*2, .5, .4, INK)
				box(5, 18, a, 1, 2, 1, OAK)
			box(-8, 6, 0, 2, 5, 2, FLAX, -.3)
		956: # Nursery Dollhouse
			box(0, 0, 0, 16, 1, 8, HONEY)
			box(0, 1, -3, 14, 12, 1, FLAX)
			for x in [-7, 0, 7]: box(x, 1, 0, .7, 12, 7, OAK)
			box(0, 6, 0, 14, 1, 7, HONEY)
			for a in SIDES: box(a*4, 15, 0, 10, 1.4, 9, RED, -a*.59)
			for i in 3: box(0, 13+i*1.3, -3, 12-i*4, 1.3, 1, CREAM)
			box(-3, 1, 0, 4, 2, 3, SEA)
			turn(4, 7, 0, 1.5, 2, BLUE, .8)
			turn(4, 9, 0, .9, 1.5, FLAX)
		957: # Sewing Hamper
			hoop(0, 0, 0, 5, 5)
			for y in [1, 2, 3, 4]: turn(0, y, 0, 5.2, .35, FLAX)
			for i in 3:
				var x = i*3-3
				turn(x, 5.1, 0, 1.5, 3, [RED, SEA, CREAM][i])
				for y in [5.1, 8]: turn(x, y, 0, 1.65, .3, OAK)
				box(x, 8.2, 0, .22, 3, .22, TIN, -.14)
		958: # Patchwork Pouffe
			turn(0, 0, 0, 5, 1, OAK, 6)
			turn(0, 1, 0, 6, 5, RED)
			turn(0, 6, 0, 6.1, .6, GOLD)
			turn(0, 6.6, 0, 6, .8, SEA, 5.5)
			for i in 8: box(sin(i*PI/4)*3.5, 7.4, cos(i*PI/4)*3.5, 2, .2, 2, CREAM if i%2 else ROSE, 0, i*PI/4)
			turn(0, 7.4, 0, 1, .45, GOLD)
		959: # Folding Privacy Screen
			for i in 3:
				var x = i*10-10
				var ang = .36 if i%2 else -.36
				box(x, 3, 0, 10.5, 26, 1, SEA, 0, ang)
				for y in [3, 27]: box(x, y, 0, 10.7, 1.6, 1.4, OAK, 0, ang)
				for a in SIDES: box(x+a*4.8, 0, -a*sin(ang)*5, 1, 31, 1.5, HONEY)
				for y in [9, 15, 21]: box(x, y, .65, 3, 3, .45, GOLD if y==15 else CREAM, PI/4, ang)

func trades(id):
	match id:
		960: # Mercer Bolt Stand
			rack(26, 26, 9)
			for i in 5:
				var x = i*4.5-9
				var h = 14+(i*7)%6
				turn(x, 3, 0, 2, h, [RED, SEA, FLAX, BLUE, LEAF][i])
				turn(x, 3+h, 0, .9, 1, HONEY)
				for y in [5, h]: turn(x, y, 0, 2.1, .7, GOLD)
			box(0, 9, 3, 25, 1.3, 1, HONEY)
		961: # Tailor Dress Form
			turn(0, 0, 0, 5, 1.3, DARK, 4)
			turn(0, 1.3, 0, .8, 13, HONEY)
			turn(0, 12, 0, 5, 7, RED, 3)
			turn(0, 19, 0, 3, 7, ROSE, 5)
			turn(0, 26, 0, 5, 2, RED, 1.5)
			turn(0, 28, 0, 1.5, 2, HONEY)
			turn(0, 18.5, 0, 3.4, 1.5, OAK)
			box(0, 18.5, 3.4, 2, 1.5, .35, GOLD)
			for i in 4: wheel(0, 21+i*1.5, 3.6+i*.42, .4, .5, GOLD)
		962: # Hatter Perch
			turn(0, 0, 0, 5, 1.5, OAK, 3)
			turn(0, 1.5, 0, .7, 21, HONEY)
			box(0, 12, 0, 15, 1.2, 1.2, OAK)
			for x in [-7, 0, 7]:
				var y = 22 if not x else 14
				turn(x, 12, 0, .75, y-11, OAK)
				turn(x, y, 0, 4, .55, FLAX if x else RED)
				turn(x, y+.55, 0, 2.8, 3 if x else 5, HONEY if x else RED, 2)
				turn(x, y+1, 0, 2.8, .6, DARK)
		963: # Cobbler Last
			box(0, 0, 0, 14, 1, 8, HONEY)
			for a in SIDES:
				box(a*3, 1, 0, 4, 1, 7, DARK)
				box(a*3, 2, 0, 4, 2.5, 7, OAK)
				box(a*3, 4, -1, 4, 5, 4, OAK)
				box(a*3, 8, -1, 4.5, 1.4, 4.5, HONEY)
				box(a*3, 9.4, -1, 2, 3, 2, EDGE)
				for i in 3: box(a*3, 5+i, 1.1, 2.8, .35, .3, FLAX, .23 if i%2 else -.23)
		964: # Counting Balance
			box(0, 0, 0, 20, 1.5, 7, DARK)
			turn(0, 1.5, 0, 2, 2, GOLD, .65)
			turn(0, 3.5, 0, .65, 15, GOLD)
			box(0, 16, 0, 19, .8, 1, GOLD)
			wheel(0, 16, 1, 1.1, 1, IRON)
			for a in SIDES:
				for n in SIDES: box(a*8+n*1.6, 7, 0, .25, 9.5, .28, GOLD, n*.35)
				dish(a*8, 5, 0, 3.7, GOLD, HONEY)
				turn(a*8, 7.5, 0, 1.5, 2, IRON, 1)
		965: # Money Changer Tray
			tray(17, 10)
			for x in [-3, 3]: box(x, 1, 0, .5, 2, 8.5, OAK)
			for i in 6:
				for j in range(i%3+2): turn(i*2.5-6.25, 1+j*.45, 1, 1.2, .45, TIN if i<3 else GOLD)
			for x in [-6, 0, 6]: box(x, 1, -2, 4, 1.2, 1.8, GOLD)
		966: # Counting Frame
			rack(18, 17, 2)
			for i in 5:
				box(0, 4+i*2.5, 0, 16, .3, .35, TIN)
				for j in 7:
					var x = j*1.6-6.6 if j<=i else 6.6-(6-j)*1.6
					wheel(x, 4.2+i*2.5, 0, .76, 1.5, RED if j<4 else GOLD)
		967: # Jeweler Velvet Case
			tray(16, 10)
			box(0, 1, 0, 14, 1, 8, RED)
			box(0, 1, -5, 16, 9, 1, OAK)
			box(0, 2, -4.4, 14, 7, .5, BLUE)
			for i in 9: wheel(sin(i*.39-1.56)*5, 7-cos(i*.39-1.56)*3, -4, .6, .5, GOLD)
			box(0, 2.5, -3.6, 2, 2, .6, SEA, PI/4)
			for i in 4:
				turn(i*3.4-5, 2, 1, 1.4, .8, GOLD)
				turn(i*3.4-5, 2.8, 1, 1, 1, [BLUE, ROSE, SEA, CREAM][i], .45)
		968: # Perfume Carousel
			turn(0, 0, 0, 7, 1.3, OAK)
			turn(0, 1.3, 0, 7.2, .45, GOLD)
			turn(0, 1.75, 0, 1, 10, GOLD)
			for i in 7: flask(sin(i*TAU/7)*4.5, 1.75, cos(i*TAU/7)*4.5, [SEA, RED, BLUE][i%3], 5+i%2)
			wheel(0, 12, 0, 2, .8, GOLD)
			wheel(0, 12, .5, 1.3, .3, RED)
		969: # Apothecary Pigeonholes
			rack(25, 32, 7)
			box(0, 3, -3, 23, 28, .8, DARK)
			for i in 3:
				var y = 3+i*9
				if i: box(0, y-1, 0, 23, 1, 7, HONEY)
				for x in [-6, 0, 6]: box(x, y, 0, .65, 9, 6, OAK)
				for j in 4:
					var x = j*5.6-8.4
					if (i+j)%3: flask(x, y, 0, [SEA, RED, MOSS][(i*j)%3], 6+i%2)
					else:
						turn(x, y, 0, 2, 5, CREAM)
						turn(x, y+5, 0, 2.2, .8, OAK)
						turn(x, y+2, 0, 2.1, .6, BLUE)
		970: # Distillation Alembic
			turn(-4, 0, 0, 5, 2, IRON)
			turn(-4, 2, 0, 3, 4, CLAY, 5)
			turn(-4, 6, 0, 5, 5, CLAY, 1)
			turn(-4, 11, 0, 1, 4, GOLD)
			box(1, 11, 0, 13, .9, .9, GOLD, -.55)
			turn(7, 0, 0, 3, 4, SEA, 2)
			turn(7, 4, 0, 2, 2, SEA, .8)
			turn(7, 6, 0, .8, 2.5, GOLD)
			for y in [5, 6]: turn(-4, y, 0, 5.1, .45, GOLD)
		971: # Dye Vat
			hoop(0, 0, 0, 8, 12)
			turn(0, 12.08, 0, 7.5, .2, BLUE)
			box(-3, 11, 0, 1, 14, 1, HONEY, .32)
			box(3, 5, 7, 5, 8, 1, SEA)
			box(3, 12.4, 5, 5, .6, 4, SEA)
			for i in 3: box(3, 6+i, 7.6, 5, .4, .3, BLUE)
		972: # Wool Carding Paddles
			for a in SIDES:
				box(4*a, 0, -2, 7, 1, 7, HONEY)
				box(a*4, 0, 4, 1.5, 1, 6, OAK)
				for i in 5:
					for j in 4: box(4*a+i*1.2-2.4, 1, j*1.45-4, .35, .85, .35, TIN, .2)
			box(-4, 1.7, -1, 6, 1.2, 4, CREAM)
		973: # Embroidery Hoop
			box(0, 0, 0, 12, 1.2, 6, HONEY)
			box(0, 1, 0, 2, 6, 1, OAK)
			wheel(0, 10, 0, 7, 1.5, HONEY)
			wheel(0, 10, .7, 6, .4, CREAM)
			for a in SIDES:
				box(a*1.4, 6, 1, .55, 6, .25, MOSS, a*.45)
				blossom(a*2.6, 11, 1, ROSE)
			box(0, 6, 1, .5, 8, .3, LEAF)
			blossom(0, 13, 1, BLUE)
		974: # Rushlight Maker
			hoop(0, 0, 0, 4, 6)
			for i in 8:
				var h = 8+i%3*3
				var x = sin(i*PI/4)*2.5
				var z = cos(i*PI/4)*2.5
				turn(x, 6.08, z, .45, h, FLAX)
				turn(x, 6+h, z, .65, 3, OAK)
			turn(0, 9, 0, 3.3, .65, HONEY)
		975: # Poultry Market Rail
			rack(24, 26, 5)
			for x in [-7, 0, 7]:
				box(x, 18, 0, .4, 7, .4, IRON)
				for a in SIDES: box(x+a, 15, 0, .7, 5, .8, EDGE, a*.24)
				turn(x, 9, 0, 2, 5, FLAX, 3)
				turn(x, 14, 0, 3, 2, FLAX, 1.4)
				for a in SIDES: box(x+a*2.4, 10, 0, 1.2, 4, 2, HONEY, -a*.3)
				turn(x, 7, 0, .8, 2, ROSE)
		976: # Fishmonger Ice Box
			tray(20, 13)
			for i in 4:
				for j in 3: box(i*4.4-6.6, 1, j*3.5-3.5, 4.3, 1.3, 3.4, "b9ddda" if (i+j)%2 else CREAM)
			for z in [-3, 0, 3]:
				box(-1, 2.3, z, 11, 1.6, 2.6, SEA)
				box(5, 2.3, z, 2, 1.4, 2, TIN)
				box(7, 2.3, z, 2, .8, 2.9, BLUE)
				turn(-5, 3.9, z, .4, .2, INK)
				for i in 3: box(i*2-2, 3.9, z, .35, .2, 2, FLAX, 0, .45)
		977: # Tallow Dip Rack
			rack(18, 21, 4)
			for i in 6:
				var x = i*2.45-6
				box(x, 15, 0, .2, 5, .2, FLAX)
				turn(x, 6+i%2, 0, .95, 10-i%2, CREAM, .65)
			turn(0, 3, 0, 5, 2, IRON)
			turn(0, 5, 0, 4.5, .2, FLAX)
		978: # Candied Nut Cones
			tray(16, 8)
			for x in [-5, 0, 5]:
				turn(x, 1, 0, .6, 6, FLAX, 2.5)
				turn(x, 7, 0, 2.6, .45, CREAM)
				for i in 6: turn(x+sin(i*PI/3)*1.4, 7.45, cos(i*PI/3)*1.4, .7, 1.15, HONEY if i%2 else CLAY, .4)
				turn(x, 7.45, 0, .85, 1.7, OAK, .5)
			box(0, 3, 2, 15, .6, .6, HONEY)
		979: # Florist Tiered Display
			for i in 3:
				var z = 6-i*6
				box(0, 0, z, 23, 2+i*5, 6, OAK)
				box(0, 2+i*5, z, 24, .8, 6, HONEY)
				for x in [-8, -3, 3, 8]:
					var y = 2.8+i*5
					turn(x, y, z, 1.5, 3, CLAY, 2.2)
					box(x, y+3, z, .4, 3, .4, MOSS)
					for a in SIDES: box(x+a*.85, y+3, z, 2, .65, .8, LEAF, a*.5)
					blossom(x, y+5, z, [RED, CREAM, BLUE, ROSE][(i+absi(x))%4])

func hall(id):
	match id:
		980: # Scribe Writing Desk
			board(28, 13, 16)
			box(0, 16, -5, 26, 5, 3, OAK)
			for x in [-9, -3, 3, 9]:
				box(x, 16.5, -3.4, 5.5, 3.8, .65, HONEY)
				wheel(x, 18, -2.9, .55, .6, GOLD)
			box(0, 16, 1, 12, .2, 8, CREAM)
			for i in 4: box(-1, 16.2, i*1.3, 7+i%2, .12, .3, DARK)
			candle(-10, 16, 0, 6)
			turn(9, 16, 2, 1.6, 2, INK)
			box(10, 17.5, 2, .4, 7, .4, FLAX, -.35)
			box(11, 21, 2, 1.6, 4, .6, CREAM, -.35)
		981: # Scroll Cylinder
			hoop(0, 0, 0, 4, 8)
			for i in 6:
				var x = sin(i*PI/3)*2.5
				var z = cos(i*PI/3)*2.5
				turn(x, 8.08, z, 1.15, 6+i%3, CREAM)
				turn(x, 14.08+i%3, z, .65, .12, OAK)
				turn(x, 10, z, 1.2, .8, RED)
		982: # Mapmaking Table
			board(26, 16, 16)
			box(0, 16, 0, 20, .25, 13, FLAX)
			for a in SIDES: box(a*10, 16, 0, 1.7, 1.7, 14, CREAM)
			for i in 6:
				box(i*2-6, 16.25, sin(i)*2, 2.5, .1, 2.8, SEA, 0, .25)
				box(i*2-6, 16.25, -4, 1, .15, .45, OAK)
			turn(6, 16.25, 3, 2.3, .7, GOLD)
			turn(6, 16.95, 3, 1.8, .2, CREAM)
			box(6, 17.15, 3, .55, .2, 3, RED, 0, .6)
		983: # Illuminated Psalter
			box(0, 0, 0, 16, 1, 11, RED)
			for a in SIDES:
				box(a*3.8, 1, 0, 7.3, 1.5, 10, FLAX)
				box(a*3.8, 2.5, 0, 7.3, .3, 10, CREAM)
				for i in 6: box(a*3.8, 2.8, i-1, 5-i%2, .1, .32, DARK)
				box(a*3.8, 2.8, -3, 5, .2, 2, BLUE if a<0 else RED)
				box(a*3.8, 3, -3, 1, .1, 1, GOLD, 0, PI/4)
			box(0, 2.4, 1, .55, .3, 12, RED)
		984: # Hourglass Cage
			for y in [0, 13]: turn(0, y, 0, 4.5, 1, OAK)
			for i in 4: turn(sin(i*PI/2)*3.7, 1, cos(i*PI/2)*3.7, .45, 12, GOLD)
			turn(0, 1, 0, 3, 6, "8ebcc1", .5)
			turn(0, 7, 0, .5, 6, "8ebcc1", 3)
			turn(0, 1, 0, 3.1, 2, EDGE, 2.3)
			turn(0, 7, 0, .58, 3.5, FLAX, 2.05)
		985: # Brass Star Dial
			turn(0, 0, 0, 5, 1.5, OAK, 4)
			turn(0, 1.5, 0, 1, 5, GOLD)
			wheel(0, 13, 0, 8, 1, GOLD)
			wheel(0, 13, .6, 7, .5, BLUE)
			for i in 12: box(sin(i*PI/6)*6, 12.4+cos(i*PI/6)*6, 1, .45, 1.2, .3, CREAM, -i*PI/6)
			for a in SIDES: box(0, 8, 1.15, .65, 10, .65, GOLD, a*.7)
			wheel(0, 13, 1.65, 1, .65, ROSE)
		986: # Sealed Letter Bundle
			for i in 4: box(0, i*.55, 0, 10, .55, 6, CREAM if i%2 else FLAX, 0, i*.045)
			box(0, 0, 0, .6, 2.4, 7.5, RED)
			box(0, 0, 0, 11, 2.45, .6, RED)
			turn(0, 2.45, 0, 1.5, .55, RED)
			box(0, 3, 0, 1.4, .2, 1.4, GOLD, 0, .75)
		987: # Bookbinding Screw Press
			rack(19, 23, 9)
			for i in 3:
				box(0, 3+i*2, 0, 13, 2, 8, FLAX)
				box(0, 3+i*2, 4, 13, 1.94, .45, [SEA, RED, BLUE][i])
			box(0, 9, 0, 15, 2, 9, HONEY)
			turn(0, 11, 0, 1.2, 16, IRON)
			for i in 6: turn(0, 12+i*1.6, 0, 1.55, .6, TIN)
			box(0, 26, 0, 15, 1.3, 1.4, OAK)
		988: # Manuscript Lectern
			box(0, 0, 0, 12, 2, 10, OAK)
			box(0, 2, 0, 8, 2, 7, HONEY)
			box(0, 4, 0, 4, 16, 4, OAK)
			box(0, 9, 2, 2, 2, .6, GOLD, PI/4)
			for i in 4: box(0, 19+i, 0, 6+i*3, 1, 6+i, HONEY)
			box(0, 23, 0, 19, 1, 12, OAK)
			box(0, 24, 0, 15, 2, 10, RED)
			box(0, 26, 0, 13, .3, 8, DARK)
			box(0, 26.3, 0, 4, .25, 4, GOLD, 0, PI/4)
			for a in SIDES: box(a*5, 26.3, 0, .7, .25, 8, GOLD)
		989: # Painting Easel
			for a in SIDES:
				box(a*6, 0, 0, 1.4, 31, 2, OAK, a*.26)
				box(a*10, 0, 0, 2, 1, 8, DARK)
			box(0, 8, 1, 22, 1.2, 5, HONEY)
			box(0, 9, 2, 18, 17, 1, FLAX)
			box(0, 10, 2.6, 16, 15, .4, "7ba7bd")
			wheel(4, 21, 3, 2, .4, GOLD)
			for i in 7: box(i*2.2-6.6, 10, 3, 2.25, 6-abs(i-3), .4, BLUE)
			box(0, 10, 3.25, 16, 3, .3, MOSS)
			box(-4, 12, 3.5, .8, 5, .3, OAK)
			for i in 3: box(-4, 15+i, 3.6, 5-i, 1, .4, LEAF)
		990: # Pigment Palette
			turn(0, 0, 0, 6, .8, HONEY)
			for i in 6: turn(sin(i*PI/3)*4, .8, cos(i*PI/3)*4, 1.15, .6, [BLUE, LEAF, GOLD, CREAM, RED, INK][i], .7)
			box(0, .8, 0, 12, .55, .55, OAK, 0, .52)
			box(5, .8, -2.9, 2, .75, 1, FLAX, 0, .52)
		991: # Chapel Kneeler
			box(0, 0, 3, 17, 2, 7, OAK)
			box(0, 2, 3, 16, 1.7, 6, RED)
			for a in SIDES:
				box(a*7, 0, -2, 1.6, 16, 4, HONEY)
				box(a*7, 0, 0, 2, 1, 10, OAK)
			box(0, 15, -2, 18, 1.5, 6, OAK)
			box(0, 16.5, -2, 17, .7, 5, RED)
			box(0, 6, -2, 14, 7, 1, DARK)
			box(0, 7, -1, 4, 4, 1, GOLD, PI/4)
		992: # Votive Candle Steps
			for i in 3:
				var z = 4-i*4
				box(0, 0, z, 17, 2+i*3, 4, "918884")
				for x in [-6, -2, 2, 6]: candle(x, 2+i*3, z, 2+(x+i+8)%3)
		993: # Reliquary Shrine
			box(0, 0, 0, 16, 2, 9, "948884")
			box(0, 2, 0, 13, 2, 7, GOLD)
			box(0, 4, 0, 12, 9, 6, RED)
			for a in SIDES:
				box(a*5, 4, 3, 1, 9, 1, GOLD)
				box(a*3.5, 14, 0, 9, 1, 9, GOLD, -a*.52)
			for i in 3: box(0, 13+i, 0, 10-i*3, 1, 6, RED)
			wheel(0, 8.5, 3, 3, 1, GOLD)
			wheel(0, 8.5, 3.6, 2, .5, SEA)
			box(0, 7.5, 4, 2, 2, .5, CREAM, PI/4)
		994: # Herald Pennant
			turn(0, 0, 0, 4, 1, OAK)
			turn(0, 1, 0, 2, 2, HONEY, 1)
			turn(0, 3, 0, .7, 28, OAK)
			turn(0, 31, 0, 1.4, 3, GOLD, .1)
			box(0, 28, 0, 17, 1, 1, GOLD)
			for i in 7:
				var y = 8+abs(i-3)*2
				box(i*2-6, y, .6, 2, 21-y, .6, BLUE if i%2 else SEA)
				box(i*2-6, y, 1, 2, 1, .35, GOLD)
			box(0, 18, 1, 6, 6, .5, CREAM, PI/4)
			box(0, 19, 1.4, 4, 4, .4, GOLD, PI/4)
		995: # Falcon Perch
			turn(0, 0, 0, 6, 1.5, OAK, 5)
			turn(0, 1.5, 0, 1, 19, HONEY)
			box(0, 20, 0, 16, 2, 2, DARK)
			for i in 8: box(i*1.2-4, 19.8, 0, 1, 2.5, 2.5, FLAX)
			for x in [4, 6]: box(x, 9, 1, .5, 12, .55, OAK)
			wheel(5, 9, 1, 1.4, .7, GOLD)
			wheel(5, 9, 1.5, .8, .4, DARK)
		996: # Songbird Cage
			turn(0, 0, 0, 6, 2, OAK)
			for i in 12:
				var x = sin(i*PI/6)*5.5
				var z = cos(i*PI/6)*5.5
				turn(x, 2, z, .27, 12, GOLD)
			turn(0, 14, 0, 6, 1, GOLD)
			turn(0, 15, 0, 6, 3, SEA, 1)
			turn(0, 18, 0, 1, 1, GOLD)
			box(0, 7, 0, 11, 1, 1, OAK)
			box(0, 8, 0, 3, 2, 2, GOLD)
			box(1, 10, 0, 2, 1.8, 2, GOLD)
			wheel(1.35, 11, 1, .3, .2, INK)
			box(2.4, 10, 0, 1, .7, 1, CLAY)
		997: # Travel Pack Frame
			rack(15, 24, 3)
			for i in 3: box(0, 5+i*7, 0, 14, 1.4, 1, OAK)
			box(0, 5, 4, 12, 12, 7, HONEY)
			box(0, 14, 7.5, 12, 3, 1, OAK)
			bale(0, 17, 4, 14, 7, SEA)
			bale(0, 19, 4, 14, 7, SEA)
			for a in SIDES:
				box(a*4, 5, 8, .9, 12, .5, DARK)
				box(a*4, 12, 8.5, 1.5, 1.6, .65, GOLD)
		998: # Pilgrim Staff Stand
			tray(13, 7)
			for a in SIDES: box(a*6, 1, 0, 1, 10, 6, OAK)
			box(0, 10, 0, 13, 1.5, 6, HONEY)
			for i in 3:
				var x = i*4-4
				turn(x, 1, 0, .6, 24+i*3, OAK)
				turn(x, 24+i*3, 0, 1, .85, GOLD)
				turn(x, 25+i*3, 0, 1.3, 2, EDGE, .8)
			box(-4, 21, 0, 5, 1, 1, HONEY)
			turn(-3, 15, 1, 1.7, 4, CLAY, .75)
			box(-3, 19, 1, .45, 2, .5, FLAX)
		999: # Doorstep Boot Scraper
			box(0, 0, 0, 23, 1, 12, OAK)
			for i in 12: box(i*1.1-9, 1, 0, 1, 1.4, 10, FLAX if i%2 else EDGE)
			for a in SIDES:
				box(7, 1, a*4, 2, 4, 1, IRON)
				wheel(7, 4, a*4, .55, 1.4, GOLD)
				box(-3, 2.4, a*4, 13, .28, .7, RED)
			box(7, 3, 0, 1, 1.5, 8, IRON)
			box(7, 4.5, 0, .7, .3, 8, TIN)
