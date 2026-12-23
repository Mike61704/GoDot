extends RefCounted
## Coordinates follow tools/icon56_art.py: +Y down, axe mirrored to strike left.
## Each silhouette and its raised fittings share one cached, flat-shaded surface.
const WOOD := [Color("381c1b"),Color("6a3321"),Color("9b4e29"),Color("c97b3e"),Color("eba755"),Color("ffda89")]
const STONE := [Color("252435"),Color("39394b"),Color("565265"),Color("79717a"),Color("9d9492"),Color("c5bdad")]
const IRON := [Color("19223a"),Color("2c3b57"),Color("506787"),Color("829fbb"),Color("b5d0dd"),Color("e0f3f9")]
const GOLD := [Color("4e231e"),Color("88421c"),Color("bd6922"),Color("ec9f2e"),Color("ffc954"),Color("ffe88c")]
const ICE := [Color("112759"),Color("124a7b"),Color("057f9c"),Color("10babb"),Color("4decd5"),Color("a0fff0")]
const TIERS := [WOOD,STONE,IRON,GOLD,ICE]
static var meshes := {}
var surface := SurfaceTool.new()
var tier: int
var metal: Array
var trim: Array
var jewel: Color


static func model(id: int) -> MeshInstance3D:
	if not (id >= 101 and id <= 115 or id >= 200 and id <= 204): return null
	var part := MeshInstance3D.new()
	if not meshes.has(id): meshes[id] = new().build(id)
	part.mesh = meshes[id]
	var grip := Marker3D.new()
	grip.name = "Grip"
	# Leave the sword boss above the thumb and the D loop below the palm.
	grip.position.y = -29 if id >= 200 else (-11 if id >= 111 else -22)
	part.add_child(grip)
	return part


func build(id: int) -> ArrayMesh:
	tier = id - 200 if id >= 200 else (id - 101) % 5
	metal = TIERS[tier]
	trim = [WOOD,IRON,GOLD,IRON,GOLD][tier]
	jewel = [WOOD[3],STONE[3],Color("d6413a"),Color("d6413a"),ICE[4]][tier]
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = .72
	surface.set_material(mat)
	if id >= 200:
		sword()
	elif id >= 111:
		shovel()
	else:
		haft(-12,35)
		if id >= 106: axe()
		else: pick()
		socket()
	surface.index()
	return surface.commit()


func haft(top: int, bottom: int) -> void:
	bar(WOOD[2],-3.6,top,3.6,bottom,3.6)
	plate(WOOD[4],3.7,[-3.6,top,-1,top,-2,6,-1,12,-3.6,12])
	plate(WOOD[1],3.8,[0,top,1,top,2,4,1,10])
	leather_wrap(10,bottom)


func leather_wrap(top: int, bottom: int) -> void:
	bar(Color("261723"),-4,top,4,bottom,4)
	for y in range(top+1,bottom-2,4):
		plate(Color("74382b"),4.2,[-4,y,4,y+1,4,y+4,-4,y+3])
		plate(Color("aa6041"),4.3,[-4,y,4,y+1,4,y+2,-4,y+1])
	bar(trim[4],-4.6,top-1,4.6,top+1,4.6)
	bar(trim[3],-5,bottom-2,5,bottom,5)


func socket() -> void:
	bar(metal[0],-6,-28,6,-11,5.5)
	bar(metal[2],-5,-27,5,-12,6)
	for y in [-29,-13]:
		bar(trim[2],-6,y,6,y+3,6.3)
		bar(trim[5],-6,y,6,y+1,6.4)
	stud(0,-20,4,6.6,trim[4],jewel)


func pick() -> void:
	for d in [-1,1]:
		plate(metal[1],3,[0,-29,15*d,-25,26*d,-16,32*d,-5,34*d,4,23*d,-6,13*d,-11,0,-10])
		plate(metal[3],3.3,[0,-29,15*d,-25,26*d,-16,32*d,-5,34*d,4,24*d,-8,14*d,-15,0,-17])
		plate(metal[5],3.5,[0,-29,15*d,-25,26*d,-16,32*d,-5,24*d,-13,14*d,-21,0,-24])
		if tier >= 2:
			plate(trim[2],3.8,[10*d,-26,13*d,-25,10*d,-11,7*d,-11])
			plate(trim[5],4,[11*d,-26,13*d,-25,10*d,-11,9*d,-11])


func axe() -> void:
	var beard := 3 + tier*2
	plate(metal[1],3,[11,-27,-8,-27,-20,-20,-26,-19,-28,-8,-26,1,-20,beard,-10,-8,11,-13])
	plate(metal[3],3.3,[11,-27,-8,-27,-18,-20,-23,-18,-22,-7,-19,0,-12,-11,11,-16])
	plate(metal[4],3.5,[11,-27,-8,-27,-17,-20,-11,-18,11,-23])
	plate(metal[5],3.7,[-20,-20,-26,-19,-28,-8,-26,1,-20,beard,-23,-8])
	plate(metal[1],3.9,[-9,-20,-16,-17,-19,-10,-14,-13])
	bar(metal[2],8,-27,11,-13,4)
	bar(metal[5],10,-27,11,-13,4.1)


func shovel() -> void:
	haft(-9,24)
	var r := 13 + floori(tier*.5)
	plate(metal[5],2,[0,-39,r,-27,r,-10,-r,-10,-r,-27])
	for d in [-1,1]:
		var x: int = d*(r-2)
		plate(metal[4 if d < 0 else 3],2.4,[0,-35,x,-26,x,-11,0,-11])
		bar(metal[1],minf(0,d*r),-13,maxf(0,d*r),-10,4)
		plate(WOOD[2],3, [d*2,23,d*5,22,d*12,31,d*12,35,d*8,35,d*8,32])
	bar(WOOD[4],-12,32,12,36,3.5)
	bar(WOOD[2],-12,34,12,36,3.6)
	plate(metal[1],4.2,[0,-32,5,-12,4,-6,-4,-6,-5,-12])
	plate(metal[5],4.4,[0,-32,0,-8,-4,-8])
	bar(trim[3],-5,-9,5,-6,5)
	stud(0,-12,3,5.2,trim[4],metal[2])


func sword() -> void:
	leather_wrap(16,34)
	stud(0,35,5,5,trim[4],metal[2])
	var r: int = [6,7,6,7,8][tier]
	plate(metal[5],1.5,[0,-39,r,-26,r,12,-r,12,-r,-26])
	for d in [-1,1]:
		var x: int = d*(r-2)
		plate(metal[4 if d < 0 else 3],2,[0,-35,x,-24,x,11,0,11])
		var tip: int = d*(14+tier)
		var y := 12-tier*2
		plate(trim[1],3,[0,10,tip,y-2,tip,y+5,d*8,16,0,18])
		plate(trim[4],3.5,[0,10,tip,y-2,tip,y+2,d*8,14,0,15])
		stud(tip,y,3,4,trim[5],trim[2])
	plate(metal[1],2.2,[0,-25,1,-18,1,6,0,9,-1,6,-1,-18])
	if tier >= 2: stud(0,3,2,2.5,trim[4],trim[2])
	stud(0,13,7,5.3,trim[3],jewel)


func stud(x: float, y: float, r: float, z: float, rim: Color, core: Color) -> void:
	plate(rim,z,[x-r,y,x,y-r,x+r,y,x,y+r])
	r *= .62
	plate(core,z+.6,[x-r,y,x,y-r,x+r,y,x,y+r])
	plate(core.lightened(.45),z+.8,[x-r,y,x,y-r,x,y])


func bar(color: Color, left: float, top: float, right: float, bottom: float, z: float) -> void:
	plate(color,z,[left,top,right,top,right,bottom,left,bottom])


# Extrude the profile on both sides of the haft, with clockwise front faces.
func plate(color: Color, depth: float, xy: Array) -> void:
	var outline := PackedVector2Array()
	for i in range(0,xy.size(),2): outline.append(Vector2(xy[i],-xy[i+1]))
	if Geometry2D.is_polygon_clockwise(outline): outline.reverse()
	var indices := Geometry2D.triangulate_polygon(outline)
	var front := PackedVector3Array()
	var back := PackedVector3Array()
	for p in outline:
		front.append(Vector3(p.x,p.y,depth))
		back.append(Vector3(p.x,p.y,-depth))
	surface.set_color(color.srgb_to_linear())
	for i in range(0,indices.size(),3):
		var a := indices[i]
		var b := indices[i+1]
		var c := indices[i+2]
		triangle(front[c],front[b],front[a])
		triangle(back[a],back[b],back[c])
	for i in outline.size():
		triangle(front[i-1],front[i],back[i])
		triangle(front[i-1],back[i],back[i-1])


func triangle(a: Vector3,b: Vector3,c: Vector3) -> void:
	surface.set_normal((c-a).cross(b-a).normalized())
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)
