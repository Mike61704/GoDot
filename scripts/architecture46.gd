extends RefCounted
# 24 subdivisions per block. Coordinates specify centre X/Z and bottom Y.
const Builder = preload("res://scripts/bastion.gd")
const BEAM = "613921"
const OAK = "915633"
const PEG = "d9a15b"
const IRON = "34323b"
const GOLD = "e2aa4b"
const CHALK = "e3ceaa"
const ROCK = "847a70"
const SIDES = [-1,1]
const STOCK = [
	["93532f","a96437","bd7d49","deaa68"],
	["634338","7b5140","996749","bb8458"],
	["9c8c75","b19e81","c5b497","e0d1b6"],
	["596070","6a7182","808897","aaaeb3"],
	["8e4032","a65037","bc6548","d88655"],
	["826146","ae7951","ce9865","e8bc82"]
]
static var cache := {}
var build := Builder.new()

static func catalog() -> Dictionary:
	return {
		800: ["Pegged Elm Stairs", [3]],
		801: ["Ironbound Walnut Stairs", [3, 0, 1]],
		802: ["Abbey Limestone Stairs", [0, 3, 0, 1]],
		803: ["Highland Basalt Stairs", [0, 4]],
		804: ["Kiln Brick Stairs", [0, 2, 0, 1, 1]],
		805: ["Desert Sandstone Stairs", [0, 1, 0, 3]],
		806: ["Pegged Elm Slab", [3]],
		807: ["Ironbound Walnut Slab", [3, 0, 1]],
		808: ["Abbey Limestone Slab", [0, 3, 0, 1]],
		809: ["Highland Basalt Slab", [0, 4]],
		810: ["Kiln Brick Slab", [0, 2, 0, 1, 1]],
		811: ["Desert Sandstone Slab", [0, 1, 0, 3]],
		812: ["Pegged Elm Wall", [3]],
		813: ["Ironbound Walnut Wall", [3, 0, 1]],
		814: ["Abbey Limestone Wall", [0, 3, 0, 1]],
		815: ["Highland Basalt Wall", [0, 4]],
		816: ["Kiln Brick Wall", [0, 2, 0, 1, 1]],
		817: ["Desert Sandstone Wall", [0, 1, 0, 3]],
		818: ["Pegged Elm Pier", [3]],
		819: ["Ironbound Walnut Pier", [3, 0, 1]],
		820: ["Abbey Limestone Pier", [0, 3, 0, 1]],
		821: ["Highland Basalt Pier", [0, 4]],
		822: ["Kiln Brick Pier", [0, 2, 0, 1, 1]],
		823: ["Desert Sandstone Pier", [0, 1, 0, 3]],
		824: ["Reed Thatch Roof", [3]],
		825: ["Reed Thatch Hip", [3]],
		826: ["Reed Thatch Valley", [3]],
		827: ["Reed Thatch Ridge", [3]],
		828: ["Reed Thatch Eaves", [3]],
		829: ["Cedar Shake Roof", [4]],
		830: ["Cedar Shake Hip", [4]],
		831: ["Cedar Shake Valley", [4]],
		832: ["Cedar Shake Ridge", [4]],
		833: ["Cedar Shake Eaves", [4]],
		834: ["Barrel Tile Roof", [1, 1, 0, 2, 1]],
		835: ["Barrel Tile Hip", [1, 1, 0, 2, 1]],
		836: ["Barrel Tile Valley", [1, 1, 0, 2, 1]],
		837: ["Barrel Tile Ridge", [1, 1, 0, 2, 1]],
		838: ["Barrel Tile Eaves", [1, 1, 0, 2, 1]],
		839: ["Fishscale Slate Roof", [1, 3]],
		840: ["Fishscale Slate Hip", [1, 3]],
		841: ["Fishscale Slate Valley", [1, 3]],
		842: ["Fishscale Slate Ridge", [1, 3]],
		843: ["Fishscale Slate Eaves", [1, 3]],
		844: ["Saltire Half Timber", [2, 0, 0, 1]],
		845: ["Lozenge Half Timber", [2, 0, 0, 1]],
		846: ["Close Stud Wall", [2, 0, 0, 1]],
		847: ["Herringbone Timber", [2, 0, 0, 1]],
		848: ["Crown Post Panel", [2, 0, 0, 1]],
		849: ["Fan Brace Panel", [2, 0, 0, 1]],
		850: ["Chevron Half Timber", [2, 0, 0, 1]],
		851: ["Ladder Frame Panel", [2, 0, 0, 1]],
		852: ["Hourglass Timber", [2, 0, 0, 1]],
		853: ["Sunwheel Timber", [2, 0, 0, 1]],
		854: ["Brick Nogging", [2, 1, 0, 1]],
		855: ["Wattle Panel", [2]],
		856: ["Norman Arch", [0, 3, 0, 1]],
		857: ["Lancet Arch", [0, 4]],
		858: ["Shouldered Arch", [3]],
		859: ["Horseshoe Arch", [0, 2, 0, 3]],
		860: ["Tudor Arch", [2, 2]],
		861: ["Trefoil Arch", [0, 4, 0, 1]],
		862: ["Ogee Arch", [0, 2, 1, 2]],
		863: ["Corbel Arch", [0, 4]],
		864: ["Segmental Arch", [0, 2, 0, 1, 1]],
		865: ["Double Arcade", [0, 4, 0, 2]],
		866: ["Mullion Window", [2, 0, 0, 2]],
		867: ["Amber Bullseye", [1, 0, 1, 2]],
		868: ["Abbey Twin Lights", [0, 2, 1, 2]],
		869: ["Sapphire Lancet", [0, 2, 1, 3]],
		870: ["Iron Grille", [1, 1, 2]],
		871: ["Bell Loft Louvers", [3]],
		872: ["Cottage Casement", [2, 0, 1, 2]],
		873: ["Sunburst Fanlight", [2, 0, 0, 2]],
		874: ["Quatrefoil Window", [0, 2, 1, 3]],
		875: ["Crosslet Loop", [0, 3]],
		876: ["King Post Truss", [3]],
		877: ["Queen Post Truss", [4]],
		878: ["Hammerbeam Truss", [4, 0, 1]],
		879: ["Scissor Truss", [3]],
		880: ["Cruck Frame", [4]],
		881: ["Cross Braced Bay", [3, 0, 1]],
		882: ["Knee Brace Bay", [3]],
		883: ["Gallery Bracket", [2]],
		884: ["Turned Elm Rail", [2]],
		885: ["Cloister Balustrade", [0, 3]],
		886: ["Spearhead Railing", [1, 0, 2]],
		887: ["Diamond Trellis", [2]],
		888: ["Split Rail", [2]],
		889: ["Lombard Parapet", [0, 3, 0, 1]],
		890: ["Shingled Paling", [3]],
		891: ["Woven Hurdle", [2]],
		892: ["Crocketed Pinnacle", [0, 4]],
		893: ["Onion Finial", [1, 0, 2]],
		894: ["Brick Chimney Pot", [0, 2, 0, 1, 1]],
		895: ["Louvred Roof Vent", [2, 1]],
		896: ["Dovecote Crown", [3, 1]],
		897: ["Beacon Cresset", [1, 2, 1, 0, 1]],
		898: ["Fleur Finial", [0, 1, 2]],
		899: ["Stepped Gable End", [0, 3, 0, 1]],
	}

static func model(id:int) -> Mesh:
	if not cache.has(id) and id >= 800 and id <= 899:
		cache[id] = bake(id)
	return cache.get(id)

static func bake(id:int, static_fire := true) -> Mesh:
	if id < 800 or id > 899: return null
	var m := new()
	m.build.surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	if id < 806: m.stairs(id-800)
	elif id < 812: m.slab(id-806)
	elif id < 818: m.wall(id-812)
	elif id < 824: m.pier(id-818)
	elif id < 844: m.roof((id-824)/5,(id-824)%5)
	elif id < 856: m.timber(id-844)
	elif id < 866: m.arch(id-856)
	elif id < 876: m.window(id-866)
	elif id < 884: m.truss(id-876)
	elif id < 892: m.rail(id-884)
	else: m.crown(id-892, static_fire)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = .88
	m.build.surface.set_material(mat)
	m.build.surface.index()
	return m.build.surface.commit()

func box(x:float,y:float,z:float,w:float,h:float,d:float,color:String) -> void:
	build.box(Vector3(x,y+h*.5,z)/24,Vector3(w,h,d)/24,color)

func stairs(f:int) -> void:
	var p: Array = STOCK[f]
	for i in 4:
		var z := 9-6*i
		var y := 6*i
		if f == 1:
			box(0,0,z,23,y+5,5.8,p[i%2])
			box(0,y+5,z,24,1,6,p[3])
			for side in SIDES:
				box(9*side,y,z+2.9,2,4.9,.18,IRON)
				box(9*side,y+3,z+2.95,.8,.8,.1,GOLD)
			continue
		if f >= 2:
			for course in i+1:
				bond(f,6*course,z,6,6,course+i)
			continue
		for side in SIDES:
			box(side*8,maxi(0,y-6),z,3,mini(y+4,10),6,p[0])
			box(side*8,y+5.6,z-1,.85,.4,.85,IRON)
		box(0,y+4,z,24,1.6,6,p[i%2+1])
		box(0,y+5.6,z,24,.39,5.96,p[2])
		box(-4+i*2,y+5.2,z+2.98,7-i,.22,.04,p[0])
		for side in SIDES:
			box(8*side,y+2,z+2.96,1,1,.08,PEG)
			box(side*(3+i),y+5.99,z+1.5,4,.01,.32,p[1])

# Running bonds: a recessed mortar bed, staggered headers and dressed faces.
func bond(f:int,y:float,z:float,h:float,d:float,row:int) -> void:
	var p: Array = STOCK[f]
	var pitch: int = [24,24,12,8,6,16][f]
	box(0,y,z,23.8,h-.2,d-.38,"594f48" if f!=4 else "b69a80")
	var x := -12
	while x<12:
		var width := mini(12-x,pitch/2 if row%2 and x==-12 else pitch)
		var k := (x+12+row*7+width+(x+12)/pitch)%3
		box(x+width*.5,y+.15,z,width-.24,h-(.8 if f in [2,5] else .15),d-(.04 if f in [2,5] else .06),p[k])
		if width>=5 and k!=1:
			var chip := x+width*.35
			for side in SIDES:
				box(chip,y+h*.45,z+side*(d*.5-.025),1.8,.38,.04,p[(k+1)%3])
		if f==5 or f==2:
			box(x+width*.5,y+h-.65,z,width-.08,.65,d,p[3])
		x += width

func slab(f:int) -> void:
	var p: Array = STOCK[f]
	if f<2:
		for side in SIDES:
			box(8*side,0,0,4,9,23.94,p[0])
			box(8*side,1,0,2,7,24,p[1] if not f else IRON)
		for i in 6:
			var z := i*4-10
			box(0,9,z,24,2.96,3.95,p[1+i%2])
			box(i-3,11.96,z+.7,8,.04,.34,p[0])
			for side in SIDES: box(8*side,11.96,z,1+f,.04,3.95 if f else 1,IRON)
	else:
		for i in 2: bond(f,i*4,0,4,24,i)
		var n: int = [0,0,2,3,6,4][f]
		for i in n: bond(f,8,(i+.5)*24/n-12,4,24.0/n,i)

func wall(f:int) -> void:
	if f>=2:
		var rows: int = [0,0,4,5,8,3][f]
		for i in rows: bond(f,i*24.0/rows,0,24.0/rows,10,i)
		return
	for i in 6:
		if f: box(i*4-10,0,0,3.97,24,5,STOCK[f][i%3])
		else: box(0,i*4,0,24,3.97,6,STOCK[f][i%3])
	for side in SIDES:
		if f: box(0,11+side*8,0,24,2,6,IRON)
		else: box(side*9,0,0,3,24,7,BEAM)
		for i in 6: box(side*(10-i*4) if f else side*9,11.5+8*side if f else i*4+1.5,0,1,1,6.4 if f else 7.4,GOLD if f else PEG)

func pier(f:int) -> void:
	var p: Array = STOCK[f]
	var w: int = [7,9,11,13,14,10][f]
	if f==4:
		for i in 8:
			for side in SIDES:
				box(0 if i%2 else side*3.5,i*3,side*3.5 if i%2 else 0,14 if i%2 else 6.8,2.86,6.8 if i%2 else 14,p[(side+i+1)%3])
		box(0,0,0,13.5,24,13.5,CHALK)
		return
	box(0,.2,0,w,23.6,w,p[1])
	for side in SIDES:
		box(0,10+side*10,0,w+5,4,w+5,p[2])
		box(0,11.5+side*7,0,w+2,1,w+2,IRON if f==1 else p[3])
		for other in SIDES:
			box(side*w*.47,4,other*w*.47,1.6,16,1.6,p[0] if f<2 else p[2])
		if f==0: box(0,11+side*8,0,3,2,w+6,PEG)
		if f==1: box(0,11+side*8,0,w+6,2,w+6,IRON)
		if f==2: box(3*side,5,0,1.5,14,w+1,p[3])
		if f==3: box(0,11+side*2,0,w+1,2,w+1,p[0])
		if f==5:
			for i in 5: box(side*abs(i-2),9+i,0,1.2,1,w+1,"477f80")

const COVER = [
	["aa6d30","c48938","d8a849","edc568"],
	["643624","83432b","a95a36","c5784b"],
	["85372a","b4462d","ce5935","ee8651"],
	["2e384f","404e6b","536988","7389a3"]
]

# Roof boundaries share the same six course heights, even through a hip turn.
func roof(f:int,shape:int) -> void:
	var p: Array = COVER[f]
	for row in 6:
		var z := 10-4*row
		var col := 0
		while col < 6:
			var run := 1 if shape in [1,2] else 2
			var x := -12+4*col+2*run
			var rise := row
			match shape:
				1: rise = mini(row,col)
				2: rise = maxi(row,col)
				3: rise = mini(row,5-row)
				4: rise = row/2
			var y := rise*4
			var w := run*4
			box(x,maxi(0,y-2),z,w,2+mini(y,2),4,BEAM if f<2 else p[0])
			box(x,y+2,z,w-.04,1.3,4,p[1+(col+row)%2])
			match f:
				0:
					for j in w:
						box(x-w*.5+j+.5,y+3.3,z,.96,.7-.13*((j*7+row)%4),4,p[1+(row+j*2)%3])
				1:
					box(x,y+3.3,z,w-.22,.68,3.96,p[1+(row+col)%3])
					box(x+1,y+3.98,z,.35,.02,2.6,p[0])
				2:
					for j in run:
						box(x-w*.5+4*j+2,y+3.3,z,1.6,.7,4,p[3])
				3:
					box(x,y+3.3,z-.6,w-.2,.65,2.8,p[2])
					box(x,y+3.3,z+1.4,w-1.5,.7,1.2,p[3])
			col += run
	if shape==3:
		for i in 6: box(i*4-10,12,0,3.94,2,5,p[3-i%2])
	if shape==4:
		box(0,.1,0,23.9,1.8,23.9,OAK)
		for i in 6: box(4*i-10,0,0,2,2.1,23.98,PEG)
		for side in SIDES:
			for i in 2: box(side*8,1,-8*i,3,3+4*i,7.95,OAK)

# A stair-stepped beam in the facade plane. Slight depth offset at crossings.
func line(a:float,b:float,c:float,d:float,w:float,depth:float,col:String) -> void:
	var steps := maxi(1,ceili(maxf(absf(c-a),absf(d-b))))
	for j in steps+1:
		var t := float(j)/steps
		box(lerpf(a,c,t),lerpf(b,d,t)-w*.5,0,w,w,depth,col)

func frame(col:String,depth:float) -> void:
	for side in SIDES:
		box(11*side,0,0,2,24,depth,col)
		box(0,11+11*side,0,20,2,depth,col)
		for end in SIDES: box(11*side,11.5+10*end,0,1,1,depth+.35,PEG)

func timber(k:int) -> void:
	frame(BEAM,6)
	if k==10:
		for i in 6: bond(4,i*4,0,4,4,i)
	elif k==11:
		for i in 10:
			for j in 5: box(j*4-8,i*2+2,.35 if (i+j)%2 else -.35,4,1.96,3,STOCK[0][(i+j)%3])
		for j in 4: box(j*4-6,2,0,1,20,4,BEAM)
	else:
		box(0,2,0,20,20,3.8,CHALK)
		for i in 7: box((i*7)%16-8,3+(i*11)%17,0,2+i%3,.65,3.9,"d6ba94")
	if k in [3,4,5,9,10]: box(0,2,0,2,20,5.65,OAK)
	for side in SIDES:
		var x: int = side*9
		match k:
			0: line(x,3,-x,21,2,5.2,BEAM)
			1,9:
				for v in SIDES: line(0,12+9*v,x,12,2,5,OAK)
				if k==9: box(0,11,0,20,2,5.4,BEAM)
			2:
				for i in [3,7]: box(i*side,2,0,1.6,20,5,OAK)
			3:
				for i in 3: line(0,3+6*i,x,9+6*i,1.6,5,BEAM)
			4:
				line(0,10,x,21,2,5,OAK)
				box(5*side,8,0,10,2,5,BEAM)
			5:
				for h in [10,20]: line(0,3,x,h,1.8,5,OAK)
			6:
				for i in 2: line(x,3+9*i,0,12+9*i,2,5,BEAM)
			7:
				box(5*side,2,0,2,20,5,OAK)
				for h in [6,12,18]: box(7*side,h-.7,0,6,1.4,4.8,BEAM)
			8:
				for v in SIDES: line(0,12,side*6,12+9*v,2,5,OAK)
				box(0,11+side*7,0,20,1.6,5.3,BEAM)
			10: line(x,3,0,12,2,5,BEAM)

# Width of the clear opening above each spring line, in half spans.
const SPANS = [
	[9,9,9,8,8,7,6,5,3], [9,9,8,8,7,7,6,6,5,5,4,4,3,2,1],
	[9,9,7,7,7,6,6], [7,8,9,9,9,9,8,7,6,5,3],
	[9,9,8,7,6,4,2], [8,9,9,8,6,5,5,5,4,3],
	[9,9,8,7,5,4,3,3,2,2,2,1,1], [9,9,7,7,5,5,3,3],
	[9,9,7,5,3], [4,4,4,3,2]
]

func arch(k:int) -> void:
	var p: Array = STOCK[[2,3,0,5,1,2,5,3,4,2][k]]
	var shape: Array = SPANS[k]
	var start := 20-shape.size()
	for side in SIDES:
		var width: int = (6 if k==9 else 12)-shape[0]
		var x: float = (12-width*.5)*side
		for i in 3: box(x,i*start/3.0,0,width,start/3.0,7,p[i%2])
		for y in [0,start-2]: box(side*(11-width*.5),y,0,width+2,2,9,p[3])
		for i in shape.size():
			var w: int = (6 if k==9 else 12)-shape[i]
			box(side*(12-w*.5),start+i,0,w,1,7,p[1])
			box(side*(12-w+minf(w,3)*.5),start+i,0,minf(w,3),1,8,p[2+i%2])
	if k==9:
		box(0,0,0,3,start,7,p[1])
		for i in shape.size(): box(0,start+i,0,12-2*shape[i],1,8,p[2+i%2])
		box(0,0,0,5,2,9,p[3])
	box(0,20,0,24,3,7,p[0])
	box(0,23,0,24,1,8,p[2])
	box(0,19,0,4,4.8,9,p[3])
	box(0,20,0,2,2,9.4,GOLD if k in [3,6] else p[1])

func window(k:int) -> void:
	var wood := k in [0,1,5,6,7]
	var rim := BEAM if wood else ROCK
	frame(rim,7)
	box(0,0,0,24,1.4,9,PEG if wood else CHALK)
	if k==5:
		for i in 6:
			box(0,2+3.4*i,0,20,2.3,4,OAK)
			box(0,2+3.4*i,0,20,.7,5,PEG)
		return
	if k==9:
		for i in 5:
			var w := 5 if i==3 else 9
			for side in SIDES: box(side*(10-w*.5),2+4*i,0,w,4,6,STOCK[3][i%3])
		return
	if k!=4:
		for i in 5:
			for j in 5:
				var glass: Array = ["508391","69a9ad","8cbfc2"] if k!=3 else ["29356d","2e5094","3f7eac"]
				if k in [1,7]: glass = ["c86627","e58b32","ffc654"]
				box(4*i-8,2+j*4,0,4,4,1,glass[(i+2*j+i*j)%3])
	match k:
		0,4,6:
			var n := 2 if k==0 else 3 if k==6 else 5
			for i in range(1,n):
				var off := 20.0*i/n
				box(off-10,2,0,1 if k else 2,20,3,IRON if k==4 else rim)
				box(0,off+1.5,0,20,1,2.8,IRON if k==4 else rim)
				if k==4:
					for j in 4: box(off-10,5.25+4*j,0,1.5,1.5,3.5,GOLD)
			if k==6:
				for y in [4,18]: box(8,y,0,4,1,4,IRON)
		1,8:
			for i in 4:
				var x := 0 if k==1 else roundi(4*cos(i*PI/2))
				var y := 12 if k==1 else 12+roundi(4*sin(i*PI/2))
				var r := 8 if k==1 else 4
				for j in 8*r:
					var angle := j*TAU/(8*r)
					box(x+roundi(cos(angle)*r),y+roundi(sin(angle)*r)-.6,0,1.2,1.2,2.4,IRON)
				if k==1: break
			for side in SIDES: line(0,12,side*9,12,1,2,IRON)
			box(0,10,0,4,4,3,GOLD)
			box(0,11,0,2,2,4,"9e3029")
		2,3:
			box(0,2,0,2,20,4,CHALK if k==2 else IRON)
			for side in SIDES:
				if k==2:
					for v in SIDES: line(5*side,21,5*side+4*v,15,2,4,CHALK)
				else: line(0,21,9*side,11,2,4,CHALK)
				for y in [6,11,16]: box(5*side,y,0,10,.65,2,IRON)
		7:
			for i in range(-2,3): line(0,7,4*i,21,1,2.5,BEAM)
			box(0,6,0,20,2,4,OAK)
			box(0,7,0,4,3,4,GOLD)

func truss(k:int) -> void:
	if k<=4:
		for side in SIDES:
			line(11*side,1,0,23,2,5,BEAM)
			box(10*side,0,0,4,2,6,OAK)
			box(10*side,.5,0,1,1,6.5,PEG)
			match k:
				0: line(0,3,6*side,11,1.6,4,OAK)
				1: box(4*side,2,0,2,13,4,OAK)
				2:
					box(7*side,6,0,6,2,6,OAK)
					box(5*side,4,0,2,10,4,OAK)
					box(5*side,5,0,2.5,1,5,IRON)
					line(10*side,2,5*side,7,1.5,4,BEAM)
				3: line(10*side,2,-4*side,15,2,4,OAK)
				4: line(10*side,1,10*side,9,2,4,OAK)
		if k<2: box(0,0,0,18,2,5,OAK)
		if k==0: box(0,2,0,2,20,4,OAK)
		if k==1: box(0,13,0,8,2,4.5,PEG)
		if k==4:
			for side in SIDES: line(10*side,9,0,23,2,4,OAK)
			box(0,10,0,18,2,5.5,BEAM)
	else:
		box(0,21,0,24,3,6,BEAM)
		for side in SIDES:
			if k==7 and side==1: continue
			box(10*side,0,0,4,21,5,OAK)
			box(10*side,1,0,4,2,5.6,IRON)
			line(9*side,2 if k!=6 else 12,-9*side if k!=6 else 2*side,21,2,4,BEAM)
			box(10*side,22,0,1,1,6.5,PEG)

func rail(k:int) -> void:
	var stone := k in [1,5]
	var col := ROCK if stone else BEAM
	for side in SIDES:
		box(10.5*side,0,0,3,19,4,col)
		box(10*side,19,0,4,2,5,CHALK if stone else PEG)
		box(10.5*side,17,0,3,1,4.5,IRON)
	if k!=7:
		for y in [2,15]: box(0,y,0,18,2,3,CHALK if stone else OAK)
	match k:
		0,1,2:
			var n := 3 if k==1 else 5
			for i in n:
				var x := (i+.5)*18/n-9
				box(x,4,0,1.4+k*.1,11,2,IRON if k==2 else col)
				if k==2:
					box(x,17,0,2,2,2,IRON)
					box(x,19,0,1,2,1,GOLD)
				elif k==1:
					for j in 5: box(x,5+j,0,5-abs(j-2),1,3,STOCK[2][j%3])
					box(x,12,0,4,2,3,CHALK)
				else:
					for y in [5,10,13]: box(x,y,0,2.5,1.4,2.5,PEG)
		3:
			for side in SIDES:
				for h in [4,15]: line(0,h,9*side,9.5,1.5,2,OAK)
				line(9*side,4,0,15,1,1.8,BEAM)
		4:
			box(0,8,0,18,2,3,PEG)
			for x in [-10,10]:
				for y in [2,8,15]: box(x,y,0,1,1,4.4,PEG)
		5:
			for i in 3:
				box(i*6-6,4,0,2,11,3,ROCK)
				box(i*6-6,12,0,4,3,3.2,ROCK)
				box(i*6-6,17,0,5,3,3.4,ROCK)
		6:
			for i in 6:
				box(i*3-7.5,1,0,2.8,17,2,STOCK[0][i%3])
				box(i*3-7.5,18,0,2,2,2,PEG)
		7:
			for i in 9:
				for j in 6: box(j*3-7.5,1+i*2,1 if (i+j)%2 else -1,3,1.8,2,STOCK[0][(i+j)%3])
			for j in 5: box(j*3-6,0,0,1,19,2,BEAM)

func crown(k:int, static_fire := true) -> void:
	if k==7:
		for i in 6:
			box(0,4*i,0,23-4*i,3,6,STOCK[4][i%3])
			box(0,4*i+3,0,24-4*i,1,7,CHALK)
		return
	box(0,0,0,16,2,16,ROCK)
	box(0,2,0,14,2,14,CHALK)
	match k:
		0,1:
			var widths: Array = [12,10,9,8,7,6,5,4,3,2] if k==0 else [6,10,14,16,14,10,6,4,2,1]
			for i in 10:
				var w: int = widths[i]
				var tint: String = STOCK[2][i%3] if k==0 else ["285656","37706b","54937e",GOLD][mini(3,i/3)]
				box(0,4+2*i,0,w,2,w,tint)
				if k==0 and i in [1,4,7]:
					for side in SIDES:
						box(side*w*.5,4+2*i,0,4,3,2,CHALK)
						box(0,4+2*i,side*w*.5,2,3,4,CHALK)
		2:
			for i in 5:
				var w := 14 if i==4 else 11
				for side in SIDES:
					box(0,4+i*4,(w-3)*side*.5,w,4,3,STOCK[4][i%3])
					box((w-3)*side*.5,4+i*4,0,3,4,w-6,STOCK[4][(i+1)%3])
		3,4:
			box(0,4,0,12,10,12,IRON if k==3 else OAK)
			for side in SIDES:
				for other in SIDES: box(6*side,4,6*other,2,11,2,BEAM)
				if k==4:
					box(0,7,0,4,5,12.2,IRON)
					box(0,6,0,6,1,17,PEG)
					box(0,7,0,12.2,5,4,IRON)
			if k==3:
				for i in 4: box(0,5+2*i,0,14.3,1,14.3,PEG)
			for i in 5: box(0,14+2*i,0,18-4*i,2,18-4*i,COVER[3 if k==3 else 2][i%3])
		5:
			box(0,4,0,7,7,7,ROCK)
			box(0,11,0,13,2,13,IRON)
			box(0,13,0,11,5,11,"462f29")
			for side in SIDES:
				for i in range(-6,7,3):
					box(i,13,6*side,1,7,1,IRON)
					box(6*side,13,i,1,7,1,IRON)
			box(0,19,0,14,1,14,IRON)
			if static_fire:
				for i in 5: box(0,18+i,0,10-i*2,1,10-i*2,"eb652b" if i%2 else GOLD)
		6:
			box(0,4,0,4,17,4,IRON)
			for side in SIDES:
				line(0,9,7*side,16,3,3,IRON)
				box(7*side,13,0,3,3,4,GOLD)
			box(0,8,0,9,2,6,GOLD)
			box(0,18,0,6,3,6,GOLD)
			box(0,21,0,2,3,2,GOLD)
