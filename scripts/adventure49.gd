extends RefCounted
## Adventure props in sixteenths of a block, facing +Z. One indexed surface per ID.
static var _cache := {}

static func catalog() -> Dictionary:
	return {
		1100: ["Oathblade in Stone", [0,4,2]],
		1101: ["Starfall Orrery", [1, 2, 3, 1]],
		1102: ["Wyvern Egg Nest", [2, 2, 0, 2]],
		1103: ["Sorcerer Mirror", [2, 0, 2, 3]],
		1104: ["Crystal Bloom", [0, 3, 0, 3]],
		1105: ["Rune Portal", [0, 6, 2, 3]],
		1106: ["Enchanter Lectern", [3, 1, 1, 2]],
		1107: ["Moon Harp", [3, 0, 2, 1]],
		1108: ["Mimic Coffer", [3, 1, 2]],
		1109: ["Phoenix Perch", [3, 1, 2, 0, 1]],
		1110: ["Sunburst Altar", [0, 4, 1, 2]],
		1111: ["Tidal Offering Pool", [0, 4, 0, 2]],
		1112: ["Pilgrim Bell", [3, 2, 2]],
		1113: ["Crescent Shrine", [1, 4, 2, 1]],
		1114: ["Spirit Tree", [3, 2, 0, 2]],
		1115: ["Votive Stair", [1, 3, 0, 1, 1]],
		1116: ["Winged Reliquary", [2, 3, 2, 1]],
		1117: ["Wayside Chapel", [4, 4, 1, 1]],
		1118: ["Lotus Font", [0, 3, 0, 3]],
		1119: ["Ancestor Totem", [4, 1, 1]],
		1120: ["Fractured Colonnade", [0, 6]],
		1121: ["Fallen Capital", [0, 4]],
		1122: ["Thorned Arch", [1, 6, 0, 1]],
		1123: ["Buried Titan Head", [0, 5, 0, 1]],
		1124: ["Rubble Stairway", [0, 5]],
		1125: ["Ivy Window Ruin", [1, 4, 0, 1]],
		1126: ["Lost Aqueduct", [0, 8]],
		1127: ["Ancient Sundial", [0, 3, 2]],
		1128: ["Split Runestone", [0, 3, 2, 1]],
		1129: ["Sunken Mosaic", [0, 4, 0, 2]],
		1130: ["Prison Cage", [3, 2, 4]],
		1131: ["Spiked Pit Grate", [0, 2, 3]],
		1132: ["Dungeon Stocks", [4, 0, 2]],
		1133: ["Bone Throne", [2, 4, 1]],
		1134: ["Crypt Sarcophagus", [0, 5, 2]],
		1135: ["Skull Cairn", [0, 3, 0, 2]],
		1136: ["Chain Winch", [3, 0, 3]],
		1137: ["Sewer Outfall", [0, 4, 2]],
		1138: ["Pendulum Trap", [3, 2, 3]],
		1139: ["Vault Lock", [0, 3, 4]],
		1140: ["Dragon Ribcage", [0, 4, 0, 2]],
		1141: ["Spider Egg Clutch", [1, 2, 0, 2]],
		1142: ["Giant Mushroom Ring", [2, 2, 0, 1]],
		1143: ["Goblin Barricade", [4, 2, 1]],
		1144: ["Necromancer Circle", [0, 3, 1, 2, 1]],
		1145: ["Treasure Hoard", [1, 2, 2, 1]],
		1146: ["Dwarf Mine Skip", [3, 2, 3]],
		1147: ["Stalagmite Cluster", [0, 4, 0, 0, 1]],
		1148: ["Poison Dart Idol", [0, 3, 2, 0, 1]],
		1149: ["Underworld Ferry", [4, 1, 1, 0, 1]],
		1150: ["Ranger Tent", [5, 0, 0, 2]],
		1151: ["Roasting Spit", [3, 2, 1, 0, 1]],
		1152: ["Scout Bedroll", [2, 0, 0, 1]],
		1153: ["Trail Cookpot", [2, 2, 2, 0, 1]],
		1154: ["Hide Stretcher", [4, 0, 0, 1]],
		1155: ["Firewood Cradle", [5, 0, 1]],
		1156: ["Expedition Map Table", [3, 0, 1, 1]],
		1157: ["Archery Target", [3, 0, 0, 2]],
		1158: ["Watch Horn", [2, 0, 2, 1]],
		1159: ["Field Hammock", [4, 0, 0, 2]],
		1160: ["Pack Panniers", [3, 0, 1, 1]],
		1161: ["Signal Beacon", [3, 3, 1, 0, 1]],
		1162: ["Camp Wash Line", [3, 0, 0, 2]],
		1163: ["Folding Camp Stool", [2, 0, 1, 1]],
		1164: ["Provision Tripod", [3, 0, 1]],
		1165: ["Harbor Anchor", [1, 0, 4]],
		1166: ["Helmsman Wheel", [3, 0, 2]],
		1167: ["Crab Pot", [3, 0, 1, 1]],
		1168: ["Mooring Capstan", [4, 1, 2]],
		1169: ["Fishing Net Frame", [4, 0, 1, 1]],
		1170: ["Sea Buoy", [2, 1, 2, 1]],
		1171: ["Pearl Oyster", [0, 1, 0, 3]],
		1172: ["Coral Garden", [0, 2, 0, 3]],
		1173: ["Harbor Crane", [6, 1, 3]],
		1174: ["Salvaged Figurehead", [4, 0, 2, 1]],
		1175: ["Dock Gangway", [6, 0, 2]],
		1176: ["Mariner Spyglass", [2, 0, 3, 2]],
		1177: ["Harpoon Stand", [3, 0, 3]],
		1178: ["Fish Drying Rack", [4, 0, 1, 1]],
		1179: ["Reef Lighthouse", [1, 6, 2, 2]],
		1180: ["River Skiff", [6, 0, 1]],
		1181: ["Striped Sailboat", [8, 0, 2, 2]],
		1182: ["Timber Raft", [7, 0, 1]],
		1183: ["Royal Sedan Chair", [6, 0, 2, 2]],
		1184: ["Ore Sledge", [5, 3, 2]],
		1185: ["Siege Ballista", [6, 0, 3]],
		1186: ["Courier Chariot", [5, 0, 2, 1]],
		1187: ["Caravan Wheel", [3, 0, 1]],
		1188: ["Canal Barge", [8, 2, 2]],
		1189: ["Sky Balloon", [6, 0, 3, 3]],
	}

static func model(id: int) -> Mesh:
	if id < 1100 or id > 1189: return null
	if not _cache.has(id):
		var maker := new()
		maker.build(id)
		_cache[id] = maker.bake()
	return _cache[id]

# Ashlar, timber, forged metal, precious trim and enamel.
const ROCK = "777885"
const SLATE = "484658"
const LIMESTONE = "b3aa99"
const IVORY = "f3dfb2"
const OAK = "975336"
const BARK = "552e29"
const PINE = "ce8b51"
const IRON = "302d40"
const STEEL = "8792a3"
const EDGE = "d4e3ed"
const GOLD = "efad41"
const BRONZE = "a86231"
const TEAL = "158788"
const ICE = "60f1db"
const RED = "bc3945"
const MOSS = "61874a"
const LEAF = "98bc54"
const PURPLE = "763b99"
const PINK = "ec8ed5"
const BLUE = "395595"
const SIDES = [-1,1]
var parts := []
var static_fire := true

func b(x,y,z,w,h,d,color,rot := Basis.IDENTITY) -> void:
	parts.append([Transform3D(rot*Basis.from_scale(Vector3(w,h,d)),Vector3(x,y,z)),color])

func beam(x,y,z,u,v,w,width,color,depth=0) -> void:
	var a := Vector3(x,y,z)
	var delta := Vector3(u,v,w)-a
	var mid := a+delta*0.5
	var rot := Basis(Quaternion(Vector3.UP,delta.normalized()))
	b(mid.x,mid.y,mid.z,width,delta.length()+0.04,depth if depth else width,color,rot)

func bake() -> Mesh:
	var faces := BoxMesh.new().get_faces()
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bounds: AABB = parts[0][0]*AABB(-Vector3.ONE*0.5,Vector3.ONE)
	for part in parts:
		bounds = bounds.merge(part[0]*AABB(-Vector3.ONE*0.5,Vector3.ONE))
	var pivot := bounds.get_center()
	pivot.y = bounds.position.y
	for part in parts:
		var xf: Transform3D = part[0]
		surface.set_color(Color(part[1]).srgb_to_linear())
		for i in range(0,36,3):
			surface.set_normal(Plane(xf*faces[i],xf*faces[i+1],xf*faces[i+2]).normal)
			for j in 3: surface.add_vertex((xf*faces[i+j]-pivot)/16.0)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.82
	surface.set_material(mat)
	surface.index()
	return surface.commit()

func sword(x,y,z) -> void:
	b(x,y+6,z,2.6,12,0.9,EDGE)
	b(x,y+6,z,1.1,11.9,1.1,STEEL)
	b(x,y+12,z,8,1.1,1.5,GOLD)
	for s in SIDES: beam(x+s*3,y+12,z,x+s*5,y+10,z,1.2,BRONZE)
	b(x,y+12,z,2.6,2.6,2,GOLD,Basis(Vector3.BACK,PI/4))
	b(x,y+12,z+1,1.6,1.6,0.5,TEAL,Basis(Vector3.BACK,PI/4))
	b(x,y+15,z,1.3,5,1.3,BARK)
	for i in 3: b(x,y+14+i,z,1.4,0.32,1.4,BRONZE)
	b(x,y+18,z,2,1.7,2,GOLD)

func ring(x,y,z,r,t,color,axis := Vector3.BACK,n := 16,steps := 0) -> void:
	var turn := Basis(Quaternion(Vector3.BACK,axis))
	for i in (steps if steps else n):
		var a := turn*Basis(Vector3.BACK,TAU*i/n)
		var p: Vector3 = Vector3(x,y,z)+a*Vector3.UP*r
		b(p.x,p.y,p.z,(2*r+t)*tan(PI/n),t,t,color,a)

func drum(x,y,z,r,h,color) -> void:
	for i in 4: b(x,y,z,r*0.828,h,r*2,color,Basis(Vector3.UP,PI*i/4))

func jewel(x,y,z,r,color) -> void:
	b(x,y,z,r,r,r,color,Basis(Vector3.BACK,PI/4))

func base(r,h=3) -> void:
	drum(0,1,0,r,2,SLATE)
	drum(0,2+h*0.5,0,r-1,h,ROCK)
	drum(0,h+2,0,r,1,LIMESTONE)
	drum(0,h+1,0,r-0.8,0.55,GOLD)

func plume(x,y,z,h,color,tip) -> void:
	for i in 5:
		var size: float = h*(0.22 if i else 0.33)
		var angle := TAU*i/5
		var dx: float = sin(angle)*size
		var dz: float = cos(angle)*size
		var length: float = h*(1 if not i else 0.4+0.09*i)
		beam(x,y,z,x+dx,y+length,z+dz,size,color)
		b(x+dx,y+length,z+dz,size*0.7,size*0.64,size*0.7,tip)

func posts(x,h,z=0) -> void:
	for s in SIDES:
		b(s*x,h/2.0,z,2,h,2,OAK)
		b(s*x,1,z,2.6,2,2.6,BARK)
		b(s*x,h-1,z,2.4,1,2.4,PINE)
	b(0,h-2,z,x*2+4,1.6,1.7,BARK)

func wings(x,y,z,color,trim) -> void:
	for s in SIDES:
		for i in 5:
			beam(s*(x+i),y+i*0.75,z,s*(x+3+i*1.6),y-2+i*2.65,z,1.5,color,1.1)
		beam(x*s,y,z+0.6,s*(x+5),y+5,z+0.6,1.2,trim)

func candle(x,y,z,h) -> void:
	b(x,y+h/2.0,z,1.3,h,1.3,IVORY)
	b(x,y+h+0.45,z,0.35,1,0.35,IRON)
	jewel(x,y+h+1.4,z,0.87,GOLD)

func vine(x,y,z,n) -> void:
	for i in n:
		b(x+sin(i)*0.6,y-i*1.4,z,0.8,2,0.8,MOSS)
		jewel(x+sin(i)*0.6+(-1 if i%2 else 1),y-i*1.4,z+0.4,1.6,LEAF if i%3 else MOSS)

func rubble(x,z) -> void:
	for i in 5:
		b(x+i*2,1+i%2,z+sin(i)*2,3+i%2,2+i%3,3,[LIMESTONE,ROCK,MOSS][i%3],Basis(Vector3.UP,i))

func skull(x,y,z) -> void:
	b(x,y+1,z,5,4,4,IVORY)
	for s in SIDES:
		b(x+s*1.25,y+1,z+2,1.4,1.5,0.5,IRON)
		b(x+s,y-1.4,z+1,0.8,1.5,1.4,IVORY)
	b(x,y-1,z+1,0.75,2,1.4,IVORY)

func chain(x,y,z,n) -> void:
	for i in n:
		ring(x,y-i*1.8,z,1,0.45,STEEL,Vector3.RIGHT if i%2 else Vector3.BACK,6)

func arch(x,h,r,shared_pier := false) -> void:
	for s in SIDES:
		if shared_pier and s < 0: continue
		for i in h: b(x+s*r,2+4*i,0,5,3.92,6,LIMESTONE if i%3 else ROCK)
		b(x+s*r,4*h-1,0,6,2,7,SLATE)
	for i in range(-5,6):
		var angle := i*PI/11
		b(x+r*sin(angle),4*h+r*cos(angle),0,(r+2)*0.28,5,6.5,ROCK if i%3 else LIMESTONE,Basis(Vector3.BACK,-angle))

func fire() -> void:
	ring(0,1,0,6,2,ROCK,Vector3.UP,10)
	for s in SIDES: b(0,2,0,12,2,2,BARK,Basis(Vector3.UP,s*0.65))
	if static_fire: plume(0,3,0,6,"ec5726",GOLD)

func tripod(h,r) -> void:
	for i in 3:
		var angle := TAU*i/3+PI
		beam(r*sin(angle),0,r*cos(angle),0,h,0,1.2,OAK)
	b(0,h-1,0,3,2,3,PINE)

func hull(length,width,color) -> void:
	for i in range(-length,length+1):
		var end := maxi(0,absi(i)-length+4)
		var w: float = width-end*(width-1)/4.0
		b(0,1+end*0.55,i*2,w*2,2,2,PINE if i%2 else OAK)
		for s in SIDES:
			b(s*w,3+end*0.7,i*2,1.6,5,2.05,color)
			b(s*w,6+end*0.7,i*2,2,1,2.08,BRONZE)
	for s in SIDES: b(0,5,s*(length-5)*2,width*2,1,3,PINE)

func wheel(x,y,z,r,axis := Vector3.RIGHT) -> void:
	ring(x,y,z,r,1.5,BARK,axis)
	ring(x,y,z,r+0.8,0.5,STEEL,axis)
	var rot := Basis(Quaternion(Vector3.BACK,axis))
	for i in 4: b(x,y,z,1,r*2,1,OAK,rot*Basis(Vector3.BACK,PI*i/4))
	b(x,y,z,3,3,3,GOLD)

func build(id: int) -> void:
	match floori(id/10.0):
		110: enchanted(id)
		111: shrines(id)
		112: ruins(id)
		113: dungeon(id)
		114: caverns(id)
		115: campsite(id)
		116: outfitters_and_dock(id)
		117: maritime(id)
		118: transport(id)

func enchanted(id: int) -> void:
	var a
	var h
	match id:
		1100: # Oathblade in Stone
			b(0,2,0,13,4,10,SLATE)
			b(-1,4,0,10,5,9,ROCK,Basis(Vector3.UP,0.22))
			b(0,7,0,7,2,6,LIMESTONE)
			b(5,2,3,5,4.5,5,ROCK)
			b(-6,1,4,4,2,5,MOSS)
			b(-3,3,4,4,4.8,4,ROCK,Basis(Vector3.UP,0.6))
			b(-3,5.5,4,4.1,0.8,4.1,MOSS,Basis(Vector3.UP,0.6))
			b(4,1,6,3,2,2,LIMESTONE)
			for i in 3: b(-5+i,5.9+i%2,5,0.6,2,0.6,LEAF)
			sword(0,7,0)
		1101: # Starfall Orrery
			base(6,5)
			ring(0,17,0,9,1,BRONZE)
			ring(0,17,0,8,0.7,GOLD,Vector3(1,1,0).normalized())
			ring(0,17,0,7,0.6,STEEL,Vector3.UP)
			jewel(0,17,0,5,GOLD)
			b(0,17,0,0.6,19,0.6,BRONZE)
			jewel(7,17,0,2,ICE)
			jewel(-5,22,0,2.4,RED)
		1102: # Wyvern Egg Nest
			for i in 3: ring(0,i+1,0,6+i*0.5,2,[BARK,OAK,PINE][i],Vector3.UP,9)
			for i in 6: drum(0,2+i*2,0,[3,5,5,4.5,3.5,2][i],2,TEAL if i%2 else "246771")
			for s in SIDES:
				jewel(s*2,7,4.5,1.4,ICE)
				jewel(s*3,5,4,1,GOLD)
			jewel(0,10,3.7,1.5,ICE)
		1103: # Sorcerer Mirror
			for s in SIDES:
				b(8*s,1,0,3,2,9,BARK)
				b(8*s,8,0,1.7,14,1.7,BRONZE)
				jewel(8*s,15,0,2,GOLD)
			for i in range(-5,6):
				h = 22-i*i*0.56
				b(i*1.2,14,0,1.2,h,2,GOLD)
				b(i*1.2,14,0,1.18,h-2,2.1,BLUE if i%3 else PURPLE)
				if abs(i)<4: b(i*1.2,16+i,1.1,1.18,2,0.2,PINK)
			jewel(0,25,0,3,ICE)
		1104: # Crystal Bloom
			base(7,1)
			plume(0,3,0,16,PURPLE,PINK)
			for s in SIDES: plume(s*5,3,3,6,TEAL,ICE)
		1105: # Rune Portal
			for s in SIDES:
				b(s*14,2,0,9,4,10,SLATE)
				b(s*14,5,0,7,2,8,ROCK)
			ring(0,19,0,18,5,SLATE,Vector3.BACK,24)
			ring(0,19,0,15.5,1,ICE,Vector3.BACK,24)
			for i in 12:
				a = TAU*i/12
				b(18*sin(a),19+18*cos(a),0,4,6,6,ROCK,Basis(Vector3.BACK,-a))
				jewel(18*sin(a),19+18*cos(a),3,1.6,ICE if i%3 else GOLD)
		1106: # Enchanter Lectern
			base(6,1)
			b(0,9,0,5,11,5,BARK)
			jewel(0,9,2.5,2,GOLD)
			b(0,15,0,16,2,10,OAK)
			for s in SIDES:
				b(s*3.4,16.6,0,7,0.75,9,RED,Basis(Vector3.BACK,s*0.14))
				b(s*3.2,17.3,0,6.3,1,8,IVORY,Basis(Vector3.BACK,s*0.14))
				for i in 4: b(s*3.2,17.84,i*1.3-2,4-i%2,0.12,0.35,BARK,Basis(Vector3.BACK,s*0.14))
		1107: # Moon Harp
			b(0,1,0,16,2,6,BARK)
			beam(-7,2,0,-5,24,0,2,GOLD)
			beam(-5,24,0,8,17,0,2,OAK)
			beam(8,17,0,3,2,0,3,BRONZE)
			for i in 6: b(-4+i*1.45,12.7-i*0.4,0,0.3,21.4-i*0.8,0.3,IVORY)
			for end in [-5,8]: jewel(end,21-end*0.52,0,2,ICE)
		1108: # Mimic Coffer
			b(0,4,0,17,8,12,OAK)
			b(0,8,0,17,1,12,IRON)
			b(0,10,-5,17,5,2,BARK)
			b(0,14,0,17,4,13,OAK,Basis(Vector3.RIGHT,-0.32))
			for s in SIDES:
				b(s*6,4,0,2,8.2,12.4,IRON)
				b(s*6,14,0,2,4.4,13.4,IRON,Basis(Vector3.RIGHT,-0.32))
				jewel(s*3,15,6.6,2.2,GOLD)
				b(s*3,15,7.7,0.6,2,0.5,IRON)
			for i in range(-3,4):
				b(i*2,9,5,1.3,2+(i%2),1.4,IVORY)
				b(i*2,12.6,5,1.4,2.5-(i%2),1.4,IVORY)
			beam(0,9,3,0,6,11,2.7,RED)
		1109: # Phoenix Perch
			base(5,8)
			wings(2,16,0,RED,GOLD)
			b(0,15,0,5,8,4,RED)
			b(0,20,1,4,4,4,GOLD)
			b(0,19,4,2,1.6,3,BRONZE)
			for i in range(-1,2): beam(i,21,0,2*i,24-i*i,-2,1.2,RED)
			for s in SIDES:
				b(s,21,3,0.7,0.7,0.4,IRON)
				beam(s,14,2,s*3,5,6,1.6,GOLD)

func shrines(id: int) -> void:
	var a
	var x
	var h
	var z
	match id:
		1110: # Sunburst Altar
			b(0,2,0,22,4,12,SLATE)
			for s in SIDES:
				b(s*7,7,0,4,6,8,LIMESTONE)
				candle(s*9,12,2,4)
			b(0,11,0,24,2,11,IVORY)
			b(0,10,0,23,0.6,11.3,GOLD)
			jewel(0,19,-3,8,GOLD)
			ring(0,19,-3,7,1,BRONZE)
			for i in 12:
				a = TAU*i/12
				b(8*sin(a),19+8*cos(a),-3,1,5,1,GOLD,Basis(Vector3.BACK,-a))
		1111: # Tidal Offering Pool
			base(10,2)
			ring(0,6,0,9,2,LIMESTONE,Vector3.UP)
			drum(0,5,0,8.4,1.5,TEAL)
			for i in 5: b(i-3,5.8,i*2-4,4-i%2,0.2,0.55,ICE)
			for s in SIDES:
				b(s*5,8,-7,3,6,3,ROCK)
				jewel(s*5,12,-7,3,ICE)
		1112: # Pilgrim Bell
			posts(9,24)
			b(0,19,0,2,6,2,IRON)
			for i in 5: drum(0,8+i*2,0,[7,6,5,5,4][i],2,GOLD if i in [0,3] else BRONZE)
			jewel(0,6,0,3,IRON)
			for s in SIDES: b(s*9,1,0,4,2,10,BARK)
		1113: # Crescent Shrine
			base(7,4)
			ring(0,15,0,8,3,IVORY,Vector3.BACK,20,13)
			ring(0,15,1,7,1,GOLD,Vector3.BACK,20,13)
			b(0,19,0,0.35,8,0.35,GOLD)
			jewel(0,15,0,4,ICE)
		1114: # Spirit Tree
			base(8,1)
			b(0,12,0,4,18,4,BARK)
			for i in 7:
				x = i*3-9
				h = 25-abs(x)*0.7+i%2*3
				z = (i%3-1)*4
				beam(0,10,0,x,h,z,2,OAK)
				b(x,h,z,7,4,7,TEAL)
				b(x,h+2,z,5,2,5,ICE)
				b(x,h-4,z,0.3,5,0.3,GOLD)
				jewel(x,h-7,z,1.3,GOLD)
		1115: # Votive Stair
			for i in 4:
				b(0,1+i*1.5,-i*4,18,2+i*3,4,ROCK if i%2 else SLATE)
				for j in 5: candle(j*3-6,2+i*3,-i*4,2+(j*3+i)%4)
		1116: # Winged Reliquary
			base(6,6)
			wings(4,12,0,IVORY,GOLD)
			b(0,12,0,9,7,6,RED)
			for s in SIDES: b(s*4,12,0,1,8,6.3,GOLD)
			for i in 4: b(0,16+i,0,11-2*i,1,8-i,GOLD if not i else BRONZE)
			jewel(0,12,3,3,ICE)
		1117: # Wayside Chapel
			b(0,1,0,20,2,15,ROCK)
			posts(7,21,-2)
			b(0,10,-5,14,18,2,OAK)
			b(0,6,0,15,2,9,PINE)
			for s in SIDES:
				beam(0,27,0,s*11,18,0,2,BLUE,16)
				candle(s*5,7,2,3)
			b(0,15,-3,1.6,11,1.5,GOLD)
			b(0,17,-3,7,1.5,1.5,GOLD)
		1118: # Lotus Font
			base(5,7)
			drum(0,11,0,7,2,TEAL)
			for i in 10:
				a = TAU*i/10
				beam(3*sin(a),10,3*cos(a),8*sin(a),15+i%2,8*cos(a),3,PINK if i%2 else IVORY)
			plume(0,12,0,5,GOLD,IVORY)
		1119: # Ancestor Totem
			for i in 3:
				h = 5+i*9
				b(0,h,0,8,9,7,OAK)
				b(0,h-4,0,9,1,8,TEAL)
				for s in SIDES:
					jewel(2*s,h+1,3.5,2,IVORY)
					b(2*s,h+1,4.5,1,1,1,IRON)
				b(0,h-1,4,2,3,2,GOLD)
			wings(4,22,0,TEAL,PINE)

func ruins(id: int) -> void:
	var a
	var x
	var h
	match id:
		1120: # Fractured Colonnade
			for s in SIDES:
				x = s*9
				b(x,1,0,12,2,12,SLATE)
				drum(x,3,0,5,2,LIMESTONE)
				h = 5+2*s
				for i in h: drum(x,6+i*4,0,4,3.9,ROCK if i%3 else LIMESTONE)
				for i in 3: b(x-2+i*2,h*4+4,0,2,2+2*i,5,ROCK)
				vine(x+1,h*4+4,4,3+h)
			rubble(-5,4)
		1121: # Fallen Capital
			for i in 4: b(i*4,5,0,3.95,9,9,LIMESTONE if i%2 else ROCK,Basis(Vector3.RIGHT,0.55))
			b(-3,6,0,3,12,12,SLATE)
			b(-5,6,0,2,13,13,LIMESTONE)
			for s in SIDES: b(-3,10,5*s,6,4,4,ROCK)
			rubble(6,5)
			vine(4,10,4,5)
		1122: # Thorned Arch
			arch(0,5,11)
			for s in SIDES:
				vine(s*10,29,3,12)
				for i in 6: beam(s*12,4+i*3,2,s*(15+i%3),7+i*3,3,1.2,BARK)
				rubble(s*11-4,4)
			jewel(0,31,3,4,TEAL)
		1123: # Buried Titan Head
			b(0,8,0,17,16,12,ROCK)
			b(0,17,0,19,3,14,SLATE)
			b(0,19,0,13,2,10,LIMESTONE)
			b(0,9,7,4,8,5,LIMESTONE)
			b(0,3,6,10,1,2,SLATE)
			for s in SIDES: b(5*s,11,7,2,1,1,TEAL)
			for s in SIDES:
				b(5*s,11,6,5,3,2,IRON)
				b(5*s,14,7,7,3,3,LIMESTONE,Basis(Vector3.BACK,s*0.16))
				b(9*s,9,0,3,7,4,LIMESTONE)
				rubble(8*s-4,6)
			vine(-6,19,8,7)
		1124: # Rubble Stairway
			for i in 6:
				for s in SIDES:
					if i==4 and s==1: continue
					b(s*4,1+i*1.5,-i*4,7.9,2+i*3,4,LIMESTONE if (i+s)%3 else ROCK)
				b(-10,3+i*1.5,-i*4,4,6+i*3,4,ROCK)
			rubble(0,-10)
			vine(-9,21,-17,4)
		1125: # Ivy Window Ruin
			for i in 7:
				for j in 5:
					if (j==2 and i in [2,3,4]) or j>7-i: continue
					b(j*5,2+i*4,0,4.95,3.94,5,ROCK if (i+2*j)%3 else LIMESTONE)
			b(10,21,0,10,2,6,IVORY)
			b(10,8,0,11,2,7,LIMESTONE)
			vine(4,28,3,15)
			vine(13,21,3,5)
			rubble(14,4)
		1126: # Lost Aqueduct
			for s in SIDES: arch(s*10,4,10,s>0)
			for i in 9: b(i*5-20,30,0,4.96,4,7,ROCK if i%3 else LIMESTONE)
			for s in SIDES: b(0,33,s*3,46,3,2,SLATE)
			b(0,32,0,45,1,4,TEAL)
			vine(-14,34,4,7)
			vine(2,33,4,12)
		1127: # Ancient Sundial
			base(6,9)
			drum(0,12,0,9,2,LIMESTONE)
			for i in 12:
				a = TAU*i/12
				b(7*sin(a),13,7*cos(a),0.6,0.35,2,BRONZE,Basis(Vector3.UP,a))
			for i in 7: b(0,13+i*0.6,3-i,1,1+i*1.2,1,GOLD)
		1128: # Split Runestone
			for s in SIDES:
				b(s*4,10,0,7,20,7,SLATE)
				for i in 4: b(s*(1.5+i*1.8),20,0,1.8,1+2*i+(s+1)*3,6,ROCK)
				for i in 3: beam(s,6+i*5,3.7,6*s,10+i*5,3.7,0.8,ICE)
				rubble(s*6-4,4)
		1129: # Sunken Mosaic
			for i in range(-5,6):
				for j in range(-5,6):
					h = abs(i)+abs(j)
					if h>8 or i+j>6: continue
					b(i*2,0,j*2,1.95,1+(i*j)%3*0.13,1.95,[GOLD,TEAL,IVORY,TEAL,TEAL,GOLD,IVORY,ROCK,MOSS][h])
			rubble(-10,-7)

func dungeon(id: int) -> void:
	var a
	var h
	match id:
		1130: # Prison Cage
			for i in 2:
				b(0,1+i*25,0,18,2,18,BARK)
				b(0,2+i*23,0,18.3,1,18.3,IRON)
			for i in range(-8,9,4):
				for s in SIDES:
					b(i,13,s*8,0.85,24,0.85,STEEL)
					if abs(i)<8: b(s*8,13,i,0.85,24,0.85,STEEL)
			b(0,14,8,17,2,1.5,IRON)
			b(3,13,9,4,5,1,GOLD)
			b(3,13,10,1,2,1,IRON)
			ring(0,29,0,2,1,IRON)
		1131: # Spiked Pit Grate
			b(0,0,0,17,1,17,IRON)
			for i in range(-6,7,4):
				b(i,1,0,2,2,17,SLATE)
				b(0,1,i,17,1.8,2,ROCK)
				for j in range(-6,7,4):
					for k in 4: b(i,3+k*1.7,j,2.5-k*0.65,1.8,2.5-k*0.65,STEEL if k<3 else EDGE)
		1132: # Dungeon Stocks
			posts(11,20)
			for s in SIDES:
				b(s*11,1,0,4,2,11,BARK)
				b(0,12+4*s,0,22,3,2.7,OAK)
				for i in [4,9]: b(i*s,12,0,2,6,2.6,PINE)
				for i in [8,16]: b(s*10,i,1.5,1,1,1,STEEL)
			chain(-11,15,2,6)
		1133: # Bone Throne
			b(0,5,0,16,10,13,SLATE)
			b(0,10,1,13,2,11,RED)
			for i in range(-3,4):
				h = 30-abs(i)*3
				b(i*2,12,-6,2,h,3,IRON)
				b(i*2,12+h*0.5,-6,1.2,6,1.2,IVORY)
			for s in SIDES:
				b(s*7,12,0,3,5,13,ROCK)
				skull(s*7,16,5)
			skull(0,25,-4)
		1134: # Crypt Sarcophagus
			b(0,1,0,16,2,31,SLATE)
			b(0,6,0,14,8,29,ROCK)
			b(0,11,0,16,2,31,LIMESTONE)
			b(0,5,14.6,9,5,0.5,SLATE)
			jewel(0,5,15,2,GOLD)
			for s in SIDES:
				for i in 4: b(7*s,6,i*7-10,1,8,3,SLATE)
				b(0,12,s*12,15,1,1,GOLD)
			b(0,12.5,0,2,1,18,IVORY)
			b(0,12.6,-4,10,1,2,IVORY)
			jewel(0,13,-4,2,GOLD)
		1135: # Skull Cairn
			base(7,2)
			for i in 3:
				for j in 3-i: skull((j-1+i*0.5)*5,6+i*5,0)
			for s in SIDES: candle(4*s,4,5,4+s)
		1136: # Chain Winch
			posts(7,13)
			for i in 8: b(i*1.6-5.6,10,0,1.5,6,6,STEEL if i%2 else IRON,Basis(Vector3.RIGHT,i))
			for s in SIDES: b(s*7,1,0,4,2,12,BARK)
			b(9,10,0,6,2,2,IRON)
			b(12,13,0,1.5,7,2,BRONZE)
			b(15,16,0,6,2,2,PINE)
			chain(0,9,3,5)
		1137: # Sewer Outfall
			b(0,8,-2,22,16,5,SLATE)
			ring(0,8,1,7,2.5,ROCK)
			for i in range(-2,3): b(i*2.5,8,2,1,14-abs(i)*2,1,IRON)
			b(0,8,2,13,1.2,1.4,IRON)
			for i in range(-3,4): b(i*2,1,6,2,1.8,13-abs(i)*2,TEAL if i%2 else MOSS)
			vine(-8,16,2,7)
		1138: # Pendulum Trap
			posts(14,34)
			for s in SIDES:
				b(s*14,1,0,5,2,13,SLATE)
				beam(14*s,24,0,6*s,32,0,2,PINE)
			beam(0,32,0,5,11,0,2,IRON)
			for i in range(-5,6):
				h = i*i*0.15
				b(5+i*1.8,7+h,0,1.8,7,1.5,STEEL)
				b(5+i*1.8,3+h,0,1.8,1.4,1.6,EDGE)
			jewel(5,10,0,3,RED)
		1139: # Vault Lock
			for i in 6: b(0,2+i*4,0,23,3.95,4,SLATE if i%2 else IRON)
			ring(0,12,3,10,2,BRONZE)
			ring(0,12,4,7,1,GOLD)
			for i in 8:
				a = TAU*i/8
				jewel(10*sin(a),12+10*cos(a),4,1.5,STEEL)
			b(0,12,3,7,10,2,GOLD)
			jewel(0,14,4,3,IRON)
			b(0,11,4,1.6,4,1,IRON)

func caverns(id: int) -> void:
	var a
	var x
	var h
	var z
	match id:
		1140: # Dragon Ribcage
			b(0,2,0,4,4,24,LIMESTONE)
			for i in range(-2,3):
				z = i*5
				h = 13-i*i
				b(0,4,z,5,2,3,IVORY)
				for s in SIDES:
					beam(0,3,z,s*h*0.75,h*0.52,z,2,IVORY)
					beam(s*h*0.75,h*0.52,z,s*h*0.6,h,z,1.7,IVORY)
					beam(s*h*0.6,h,z,s*3,h+3,z,1.2,LIMESTONE)
		1141: # Spider Egg Clutch
			for i in 5:
				a = TAU*i/5
				x = sin(a)*5
				z = cos(a)*5
				h = 6+i%3*2
				b(x,h*0.5,z,5,h,5,IVORY)
				b(x,h,z,3,2,3,EDGE)
				b(x,h*0.65,z,5.1,1,5.1,LIMESTONE)
				beam(x,1,z,-x,h,-z,0.3,EDGE)
			b(0,11,0,4,3,4,IRON)
			for s in SIDES:
				for i in 4: beam(s,11,i-2,s*5,9,i*2-3,0.6,IRON)
				b(s,11,2,0.8,0.8,0.8,RED)
		1142: # Giant Mushroom Ring
			for i in 7:
				a = TAU*i/7
				x = sin(a)*10
				z = cos(a)*10
				h = 4+i%3*3
				b(x,h*0.5,z,2,h,2,IVORY)
				drum(x,h,z,3.5,2,RED)
				drum(x,h+2,z,2.5,2,"dc5544")
				for s in SIDES: b(x+s,h+3,z+s,1,0.5,1,IVORY)
		1143: # Goblin Barricade
			for i in range(-4,5):
				h = 13+(i*5)%7
				b(i*3,h*0.5,0,2.9,h,3,OAK if i%2 else BARK)
				b(i*3,h+1,0,2,2,2,PINE)
				b(i*3,h+3,0,1,2,1,IVORY)
				if i%2: beam(i*3,3,0,i*3,10,9,2,BARK)
			beam(-13,10,2,13,5,2,2,PINE)
			skull(0,12,2)
		1144: # Necromancer Circle
			ring(0,1,0,12,1,PURPLE,Vector3.UP,20)
			for i in 5:
				a = TAU*i/5
				x = 12*sin(a)
				z = 12*cos(a)
				beam(x,1,z,12*sin(a+TAU*0.4),1,12*cos(a+TAU*0.4),0.5,PINK)
				b(x,1,z,4,2,4,SLATE)
				candle(x,2,z,4)
			skull(0,3,0)
		1145: # Treasure Hoard
			for i in range(-3,4):
				for j in range(-2,3):
					h = 8-abs(i)-abs(j)*2+(i*j)%3
					drum(i*2.6,h*0.5,j*2.6,1.4,h,GOLD if (i+j)%3 else BRONZE)
					drum(i*2.6,h,j*2.6,1.6,0.45,GOLD)
			for s in SIDES: jewel(s*5,5,3,2,RED if s<0 else ICE)
			drum(0,8.5,0,3,2.5,BRONZE)
			ring(0,10,0,3,1.2,GOLD,Vector3.UP)
			for i in 5: jewel(3*sin(i*TAU/5),11,3*cos(i*TAU/5),1.7,GOLD)
		1146: # Dwarf Mine Skip
			for s in SIDES:
				for i in SIDES: wheel(s*8,4,i*6,3)
				b(0,4,s*6,16,2,2,IRON)
			b(0,6,0,14,2,21,BARK)
			for i in 4: b(0,8+i*2,0,14+i,1.95,20+i,STEEL if i==3 else SLATE)
			for i in range(-1,2):
				for j in range(-2,3): b(i*5,15,j*4,5,3+(i+j)%3,4,IRON,Basis(Vector3.UP,i+j))
		1147: # Stalagmite Cluster
			for i in 7:
				a = TAU*i/7
				x = sin(a)*6
				z = cos(a)*6
				h = 5+(i*5)%14
				for j in 5: drum(x,(j+0.5)*h/5,z,3-j*0.6,h/5.0,ROCK if j<4 else LIMESTONE)
			plume(0,1,0,10,SLATE,STEEL)
		1148: # Poison Dart Idol
			b(0,9,0,14,18,10,SLATE)
			for i in [1,12,18]: b(0,i,0,16,2,12,ROCK)
			for s in SIDES:
				jewel(3*s,15,5,3,LEAF)
				b(5*s,7,6,2,6,3,IVORY)
			for i in range(-1,2):
				b(i*3,7,6,2.9,3,3,BRONZE)
				b(i*3,7,7.6,1.8,1.8,0.4,IRON)
			vine(-7,19,6,6)
		1149: # Underworld Ferry
			hull(10,7,IRON)
			beam(0,5,15,0,19,19,2,BARK)
			skull(0,20,19)
			beam(4,0,-14,4,24,5,1.1,PINE)
			for s in SIDES: candle(s*7,6,-6,5)

func campsite(id: int) -> void:
	var h
	var z
	match id:
		1150: # Ranger Tent
			for s in SIDES:
				for i in range(-3,4):
					beam(0,23,i*4,s*15,0,i*4,1.3,TEAL if abs(i)!=3 else IVORY,4)
				beam(0,25,s*14,15,0,s*14,1.5,OAK)
				beam(0,25,s*14,-15,0,s*14,1.5,OAK)
				for i in 4: b(s*(12-i*3),3+i*4,13,4,5,1,PINE)
			for i in 5: b(0,2.5+i*4.5,-13,26-i*5,4.5,1,TEAL)
			b(0,23,0,2,2,33,BARK)
			b(0,0,0,26,1,28,BARK)
			b(-4,1,0,10,1,21,RED)
			b(-4,2,-8,9,2,4,IVORY)
		1151: # Roasting Spit
			fire()
			for s in SIDES:
				for j in SIDES: beam(s*10,0,j*4,s*10,15,-j,1.3,OAK)
			b(0,13,0,26,1,1,STEEL)
			for i in range(-3,4): b(i*1.5,13,0,1.5,7-abs(i),7-abs(i),BRONZE if i%2 else OAK,Basis(Vector3.RIGHT,i*0.4))
			for s in SIDES: b(s*6,13,0,2,2,2,IVORY)
		1152: # Scout Bedroll
			b(0,1,0,13,2,29,BARK)
			for i in 9: b(0,2.3,11-i*2.5,12,2+i%2*0.3,2.45,TEAL if i not in [1,6] else IVORY)
			b(0,3,-11,10,4,6,IVORY)
			b(0,4,12,13,4,4,TEAL,Basis(Vector3.RIGHT,0.4))
			for s in SIDES: b(s*4,4,12,1.5,4.5,4.5,BARK,Basis(Vector3.RIGHT,0.4))
		1153: # Trail Cookpot
			fire()
			tripod(24,12)
			chain(0,21,0,3)
			for s in SIDES: beam(0,17,0,5*s,15,0,0.55,STEEL)
			drum(0,12,0,5,5,IRON)
			drum(0,10,0,4,2,SLATE)
			ring(0,15,0,5,1,STEEL,Vector3.UP)
			drum(0,14,0,4.7,1,BRONZE)
		1154: # Hide Stretcher
			posts(10,23)
			b(0,3,0,22,1,1,BARK)
			for i in range(-3,4):
				h = [16,11,13,16,13,11,16][i+3]
				b(i*2,12,0,2,h,0.8,PINE if abs(i)<3 else OAK)
				for s in SIDES: beam(i*2,12+6*s,0,i*2,12+9*s,0,0.45,IVORY)
			for s in SIDES:
				for i in 4: b(s*8,6+i*4,0,4,0.5,0.5,IVORY)
				b(s*10,1,0,3,2,9,BARK)
		1155: # Firewood Cradle
			for s in SIDES:
				b(s*7,1,0,2,2,17,BARK)
				for j in SIDES: b(s*7,6,j*7,2,12,2,OAK)
			for i in 4:
				for j in 5-i:
					z = (j-2+i*0.5)*3
					b(0,3+i*3,z,21+i%2,3,3,BARK if j%2 else OAK)
					for s in SIDES: b(s*(10.6+i%2*0.5),3+i*3,z,0.3,2.4,2.4,PINE)
		1156: # Expedition Map Table
			for s in SIDES:
				for j in SIDES: b(s*9,6,j*5,2,12,2,BARK)
			for i in 5: b(0,13,i*3-6,24,2,2.95,OAK if i%2 else PINE)
			b(0,14,0,16,0.6,12,IVORY)
			for s in SIDES: b(8*s,15,0,2,2,13,LIMESTONE)
			for i in range(-5,6): b(i,14.4,sin(i)*2,1,0.2,1.2,TEAL if i%3 else RED)
			candle(10,14,-5,4)
		1157: # Archery Target
			tripod(22,9)
			for i in 5:
				for j in 4: b(0,15,4+i*0.5,7-i*1.4,17-i*3.5,2,[OAK,IVORY,RED,IVORY,RED][i],Basis(Vector3.BACK,j*PI/4))
			beam(2,16,7,5,19,17,0.6,BARK)
			b(5,19,17,1,2,3,IVORY)
		1158: # Watch Horn
			b(0,1,0,20,2,8,OAK)
			for s in SIDES: b(s*6,5,0,2,8,2,BARK)
			for i in 12:
				h = 2+i*0.65
				b(i*1.6-9,9+i*i*0.045,0,1.7,h,h,IVORY if i not in [1,5,9,11] else GOLD)
			b(9.6,14.4,0,0.3,7,7,BARK)
		1159: # Field Hammock
			posts(19,19)
			for i in range(-9,10):
				h = 5+i*i*0.13
				b(i*2,h,0,2.2,1.6,12-abs(i),TEAL if abs(i)%4 else IVORY,Basis(Vector3.BACK,i*0.12))
			for s in SIDES: b(s*19,1,0,4,2,12,BARK)

func outfitters_and_dock(id: int) -> void:
	var a
	var x
	var h
	match id:
		1160: # Pack Panniers
			for s in SIDES:
				b(6*s,5,0,9,10,11,OAK)
				for i in 5: b(6*s,2*i+1,0,9.6,1.25,11.6,PINE)
				b(6*s,11,0,10,2,12,TEAL)
				b(6*s,6,0,2,12.5,12.3,BARK)
				b(6*s,8,6,2.4,2,1,GOLD)
			b(0,12,0,12,2,3,BARK)
		1161: # Signal Beacon
			for s in SIDES:
				for j in SIDES: beam(s*8,0,j*8,s*4,24,j*4,2,BARK)
				beam(-7,4,s*7,5,19,s*5,1.5,OAK)
			for i in 3: b(0,21+i*2,0,11+3*i,2,11+3*i,IRON if i%2 else SLATE)
			if static_fire: plume(0,25,0,14,"ee6022",GOLD)
		1162: # Camp Wash Line
			posts(16,23)
			for i in range(-3,4):
				h = 7+(i*3)%5
				b(i*4,21-h*0.5,1,3.9,h,0.7,[IVORY,TEAL,RED][floori((i+3)/3.0)])
				b(i*4,21,1,0.8,2,1,PINE)
			for s in SIDES: b(16*s,1,0,4,2,9,BARK)
		1163: # Folding Camp Stool
			for s in SIDES:
				for j in SIDES: beam(s*6,0,j*5,-s*6,10,j*5,1.5,OAK)
				b(0,5,6*s,2,2,2,GOLD)
				b(s*6,10,0,2,2,14,PINE)
			for i in range(-2,3): b(i*2,9+abs(i)*0.4,0,2,1,12,RED if abs(i)<2 else IVORY)
		1164: # Provision Tripod
			tripod(23,11)
			for i in range(-1,2):
				beam(0,22,0,i*4,15,0,0.5,PINE)
				b(i*4,10+i,0,4,7,5,[RED,TEAL,PINE][i+1])
				b(i*4,14+i,0,2,2,2,IVORY)
				b(i*4,12+i,0,4.2,1,5.2,BARK)
		1165: # Harbor Anchor
			ring(0,25,0,3,1.4,STEEL)
			b(0,13,0,3,22,3,IRON)
			b(0,19,0,18,2,3,OAK)
			for s in SIDES:
				beam(0,2,0,s*7,5,0,2.5,IRON)
				beam(s*7,5,0,s*10,10,0,2,IRON)
				jewel(s*10,10,0,4,STEEL)
				b(7*s,19,0,1,2.3,3.3,GOLD)
		1166: # Helmsman Wheel
			b(0,1,-2,12,2,10,BARK)
			b(0,9,-2,4,16,4,OAK)
			wheel(0,15,1,9,Vector3.BACK)
			for i in 8:
				a = TAU*i/8
				b(11*sin(a),15+11*cos(a),1,1.5,5,1.5,PINE,Basis(Vector3.BACK,-a))
				jewel(13*sin(a),15+13*cos(a),1,1.6,GOLD)
		1167: # Crab Pot
			for i in 3: ring(0,1+i*4,0,8-i,1,PINE,Vector3.UP)
			for i in 16:
				a = TAU*i/16
				beam(8*sin(a),1,8*cos(a),6*sin(a),9,6*cos(a),0.7,OAK)
				beam(6*sin(a),9,6*cos(a),3*sin(a),6,3*cos(a),0.4,IVORY)
			ring(0,6,0,3,0.6,IVORY,Vector3.UP)
			drum(0,0.5,0,8,1,BARK)
			b(0,2,0,5,2,4,RED)
		1168: # Mooring Capstan
			for i in 6: drum(0,1+i*2,0,7 if i in [0,5] else 5,2,IRON if i in [0,5] else OAK)
			for i in 4: ring(0,4+i,0,5.3,0.9,PINE,Vector3.UP)
			for i in 2: b(0,10,0,30,1.6,1.6,BARK,Basis(Vector3.UP,i*PI/2))
			drum(0,13,0,3,2,BRONZE)
		1169: # Fishing Net Frame
			posts(14,24)
			for i in range(-3,4):
				for s in SIDES:
					x = i*4
					h = min(16,13-x*s)
					beam(x,22,0,x+s*h,22-h,0,0.42,IVORY)
				b(x,21,0,2,2,2,RED if i%2 else PINE)
				b(x,6,0,1.6,2,1.6,STEEL)
			b(0,6,0,25,0.55,0.55,IVORY)
			for s in SIDES: b(14*s,1,0,4,2,10,BARK)

func maritime(id: int) -> void:
	var x
	var h
	var z
	match id:
		1170: # Sea Buoy
			for i in 6: drum(0,1+i*2,0,[5,7,7,6,4,3][i],2,IVORY if i in [1,2,5] else RED)
			b(0,16,0,2,9,2,IRON)
			ring(0,22,0,2,0.8,GOLD)
			b(0,17,0,4,4,4,GOLD)
			drum(0,19,0,3,1,IRON)
		1171: # Pearl Oyster
			for i in range(-4,5):
				h = 15-abs(i)*1.5
				b(i*2,1,0,2,2,h,PURPLE if i%2 else PINK)
				beam(i,1,-6,i*2,h,-10,2,IVORY if i%2 else PINK)
				b(i*2,2,0,1.8,1,h-3,IVORY)
			for i in 3: drum(0,3+i*2,1,4 if i==1 else 3,2,EDGE)
		1172: # Coral Garden
			rubble(-5,0)
			for i in range(-2,3):
				h = 8+(i*7)%9
				z = sin(i*2)*4
				x = i*3
				b(x,h*0.5,z,2,h,2,RED if i%2 else TEAL)
				for s in SIDES:
					beam(x,h*0.45,z,x+3*s,h*0.7,z+s*2,1.4,PINK if i%2 else ICE)
					b(x+3*s,h*0.7+1,z+s*2,1.4,4,1.4,PINK if i%2 else ICE)
		1173: # Harbor Crane
			base(9,3)
			b(0,19,0,5,29,5,BARK)
			beam(-10,26,0,24,38,0,3,OAK)
			beam(0,10,0,18,35,0,2,PINE)
			b(-9,24,0,7,8,8,ROCK)
			wheel(0,13,4,5,Vector3.BACK)
			beam(0,13,4,24,38,2,0.55,IRON)
			chain(23,37,0,13)
			ring(23,12,0,2,1,GOLD,Vector3.BACK,12,9)
		1174: # Salvaged Figurehead
			b(0,4,0,8,8,9,BARK)
			for i in 3: b(0,1+i*3,0,8.5,0.8,9.5,BRONZE)
			beam(0,6,0,0,19,6,5,OAK)
			wings(2,15,3,TEAL,GOLD)
			b(0,21,6,6,6,7,PINE)
			b(0,24,6,7,2,8,GOLD)
			for s in SIDES:
				b(s*1.5,21,9.5,1,1,0.6,BARK)
				b(s*3,19,5,1.5,9,4,GOLD)
			jewel(0,25,9,2,ICE)
		1175: # Dock Gangway
			for i in range(-7,8): b(0,3,i*3,17,2,2.92,PINE if i%3 else OAK)
			for s in SIDES:
				b(s*6,1,0,2,2,45,BARK)
				for j in range(-1,2): b(s*8,8,j*21,2,16,2,OAK)
				for j in range(-7,8): b(s*8,12+3*cos(j*TAU/7),j*3,0.8,0.8,4,IVORY,Basis(Vector3.RIGHT,0.7*sin(j*TAU/7)))
		1176: # Mariner Spyglass
			tripod(16,9)
			for i in range(-4,5):
				h = 4+floori((i+4)/3.0)
				b(0,17+i*0.55,i*2,h,h,2.1,GOLD if i in [-4,-1,3,4] else BARK,Basis(Vector3.RIGHT,-0.27))
			b(0,19.5,9.2,4,4,0.5,ICE,Basis(Vector3.RIGHT,-0.27))
		1177: # Harpoon Stand
			b(0,1,0,16,2,8,BARK)
			posts(6,14)
			for i in range(-1,2):
				h = 23+i*3
				b(i*4,h*0.5,1,1.2,h,1.2,PINE)
				b(i*4,h,1,1,7,1,STEEL)
				for s in SIDES: beam(i*4,h+2,1,i*4+s*1.6,h-1,1,0.65,EDGE)
		1178: # Fish Drying Rack
			posts(13,22)
			for i in range(-2,3):
				x = i*5
				b(x,18,0,0.5,6,0.5,IVORY)
				b(x,11,0,3.5,8+i,2,STEEL if i%2 else TEAL)
				b(x,8,1,3,2,0.5,IVORY)
				b(x+0.5,8,1.4,1,1,0.5,IRON)
				for s in SIDES: beam(x,14,0,x+s*1.7,17,0,1.2,BLUE)
			for s in SIDES: b(s*13,1,0,4,2,10,BARK)
		1179: # Reef Lighthouse
			for i in 8: drum(0,2+i*4,0,10-i*0.55,4,IVORY if i%4<2 else RED)
			drum(0,33,0,9,2,SLATE)
			drum(0,38,0,5,8,GOLD)
			for s in SIDES:
				for j in SIDES: b(s*4,38,j*4,1,8,1,IRON)
			for i in 4: drum(0,43+i*2,0,7-i*2,2,BLUE)
			b(0,5,10,5,10,2,BARK)
			for i in 3: b(0,12+i*7,8-i,2,3,1.5,SLATE)

func transport(id: int) -> void:
	var a
	var h
	match id:
		1180: # River Skiff
			hull(10,7,OAK)
			for s in SIDES:
				beam(s*2,8,-6,s*14,2,7,1.1,BARK)
				beam(s*13,2,6,s*18,0,12,2.4,PINE)
		1181: # Striped Sailboat
			hull(12,8,TEAL)
			b(0,23,0,1.8,43,1.8,BARK)
			b(0,40,0,30,1.3,1.3,PINE)
			for i in range(-4,5):
				for j in 6: b(i*3,38-j*4,1+sin(j*PI/5)*4,3,4.1,1,RED if i%2 else IVORY,Basis(Vector3.RIGHT,-0.48*cos(j*PI/5)))
				b(i*3,15,1,3,2,1,RED if i%2 else IVORY)
			for s in SIDES: beam(s*13,40,0,s*7,6,8,0.45,PINE)
			b(4,44,0,8,3,0.7,GOLD)
		1182: # Timber Raft
			for i in range(-3,4):
				b(i*4,2,0,3.9,4,35+i%3,OAK if i%2 else BARK)
				for s in SIDES: b(i*4,2,s*(17.6+i%3*0.5),3,3,0.4,PINE)
			for s in SIDES:
				b(0,5,11*s,28,2,2,PINE)
				for i in range(-3,4): b(i*4,4,s*11,0.8,5,3,IVORY)
			beam(-9,6,-15,8,6,14,1.4,BARK)
		1183: # Royal Sedan Chair
			b(0,4,0,17,4,18,BARK)
			for s in SIDES:
				b(s*7,3,0,2,2,46,PINE)
				for j in SIDES:
					b(s*7,13,j*7,2,26,2,GOLD)
					b(s*6,17,j*7,4,14,2.2,RED)
			b(0,8,0,13,5,13,RED)
			b(0,14,-6,13,11,2,PURPLE)
			for i in 4: b(0,25+i*2,0,21-4*i,2,21-4*i,RED if i%2 else GOLD)
			jewel(0,33,0,3,GOLD)
		1184: # Ore Sledge
			for s in SIDES:
				b(s*6,1,0,2,2,32,BARK)
				beam(s*6,1,15,s*6,5,19,2,PINE)
				for j in SIDES: b(s*6,4,j*9,2,5,2,OAK)
			for i in range(-4,5): b(0,6,3*i,16,2,2.95,OAK if i%2 else PINE)
			for i in 5:
				for j in 3: b(j*5-5,9,i*5-10,5,4+(j*i)%4,5,ROCK if j%2 else SLATE,Basis(Vector3.UP,i))
			for s in SIDES: b(0,13,s*8,17,1,1,IVORY)
			for s in SIDES:
				for j in SIDES: beam(s*8,6,j*8,s*8,13,j*8,1,IVORY)
		1185: # Siege Ballista
			tripod(13,11)
			b(0,14,0,5,4,33,OAK)
			for s in SIDES:
				beam(0,15,10,s*19,15,3,2.5,BARK)
				beam(s*19,15,3,0,16,-12,0.6,IVORY)
				b(s*16,15,4,2,3,4,IRON)
			b(0,17,5,1.4,1.4,35,PINE)
			jewel(0,17,23,3,STEEL)
			wheel(0,14,-18,4,Vector3.BACK)
		1186: # Courier Chariot
			for s in SIDES:
				wheel(s*11,8,0,7)
				b(s*7,7,10,2,2,37,OAK)
				b(s*8,12,0,2,10,15,RED)
				b(s*8,17,0,2.4,1,16,GOLD)
			b(0,8,0,24,2,2,IRON)
			b(0,9,0,17,2,18,PINE)
			b(0,14,8,17,11,2,RED)
			jewel(0,14,9,5,GOLD)
			b(0,19,8,19,2,3,GOLD)
		1187: # Caravan Wheel
			wheel(0,11,0,10,Vector3.BACK)
			ring(0,11,1,3,1,BRONZE)
			for s in SIDES: b(s*6,1,0,5,2,6,OAK)
		1188: # Canal Barge
			hull(14,11,BARK)
			for i in range(-2,3): b(i*4,5,0,3.9,2,38,PINE)
			b(0,12,-9,17,12,17,OAK)
			for i in range(-2,3): b(i*4,19,-9,4,2,21,TEAL if i%2 else IVORY)
			for s in SIDES: b(s*5,13,0,4,5,1,BLUE)
			b(0,10,0,4,9,1,BARK)
			for s in SIDES:
				drum(s*5,10,10,4,8,OAK)
				for i in [7,13]: drum(s*5,i,10,4.3,1,IRON)
		1189: # Sky Balloon
			for i in 5: b(0,1+i*2,0,12+i,2,12+i,PINE if i%2 else OAK)
			for s in SIDES:
				for j in SIDES: beam(s*7,7,j*7,s*10,30,j*10,0.6,IVORY)
			for i in 9:
				h = [7,11,15,18,19,19,17,13,7][i]
				drum(0,22+i*4,0,h,4,GOLD if i in [0,4,8] else RED)
				for j in 8:
					a = TAU*j/8
					b(h*sin(a),22+i*4,h*cos(a),4,4,0.7,IVORY,Basis(Vector3.UP,a))
			for s in SIDES: beam(6*s,8,0,3*s,17,0,0.8,BRONZE)
			drum(0,17,0,4,3,IRON)
			if static_fire: plume(0,18,0,5,GOLD,RED)
