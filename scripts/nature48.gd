extends RefCounted
# Sixteen design units per block. Bake oriented cuboids into one lit surface.
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const O := Vector3.ZERO
const GREEN := "568839"
const LIME := "95b94e"
const PINE := "28614a"
const WOOD := "925533"
const BARK := "593827"
const OAK := "c6894e"
const IRON := "475260"
const STEEL := "96a6ae"
const GOLD := "eeb23e"
const CREAM := "fff0bc"
const RED := "c43731"
static var cache := {}
var parts := []

static func catalog() -> Dictionary:
	return {
		1000: ["Sunflower",[1]],
		1001: ["Oxeye Daisies",[2]],
		1002: ["Scarlet Poppies",[1]],
		1003: ["Bluebell Drift",[2]],
		1004: ["Foxglove Spires",[1]],
		1005: ["Wild Lavender",[2]],
		1006: ["Golden Daffodils",[1]],
		1007: ["Marsh Iris",[2]],
		1008: ["Wild Lupine",[1]],
		1009: ["Cotton Grass",[2]],
		1010: ["Sword Fern",[1]],
		1011: ["Fiddleheads",[2]],
		1012: ["Silver Agave",[1]],
		1013: ["Prickly Pear",[2]],
		1014: ["Spiny Barrel Cactus",[1]],
		1015: ["Wood Sorrel",[2]],
		1016: ["Fly Agaric Ring",[1]],
		1017: ["Honey Fungus",[2]],
		1018: ["Morel Patch",[1]],
		1019: ["Chanterelle Fans",[2]],
		1020: ["Ancient Oak",[5, 1]],
		1021: ["Silver Birch",[6, 1]],
		1022: ["Weeping Willow",[7, 1]],
		1023: ["Autumn Maple",[8, 1]],
		1024: ["Blossoming Cherry",[5, 1]],
		1025: ["Cider Apple Tree",[6, 1]],
		1026: ["Lemon Tree",[7, 1]],
		1027: ["Rowan Tree",[8, 1]],
		1028: ["Lombardy Poplar",[5, 1]],
		1029: ["Flat Top Acacia",[6, 1]],
		1030: ["Mountain Spruce",[7, 1]],
		1031: ["Blue Fir",[8, 1]],
		1032: ["Redwood",[5, 1]],
		1033: ["Windswept Pine",[6, 1]],
		1034: ["Date Palm",[7, 1]],
		1035: ["Lightning Snag",[8, 1]],
		1036: ["Coppiced Hazel",[5, 1]],
		1037: ["Bracket Fungus Stump",[6, 1]],
		1038: ["Hollow Fallen Log",[7, 1]],
		1039: ["Bamboo Stand",[8, 1]],
		1040: ["Mossy Granite",[0, 3]],
		1041: ["Split Monolith",[0, 5]],
		1042: ["Basalt Pipes",[0, 6]],
		1043: ["Slate Scree",[0, 2]],
		1044: ["Sandstone Arch",[0, 2, 0, 4]],
		1045: ["Wind Carved Hoodoo",[0, 2, 0, 3]],
		1046: ["River Pebbles",[0, 1, 0, 1]],
		1047: ["Balanced Cairn",[0, 4]],
		1048: ["Limestone Needles",[0, 5]],
		1049: ["Stone Fairy Ring",[0, 3]],
		1050: ["Amethyst Geode",[0, 4, 2, 2]],
		1051: ["Quartz Fan",[0, 3, 0, 3]],
		1052: ["Copper Outcrop",[0, 4, 2]],
		1053: ["Sulfur Vent",[0, 3, 0, 1, 2]],
		1054: ["Glacial Shard",[0, 2, 0, 3]],
		1055: ["Barley Plot",[2, 0, 0, 1]],
		1056: ["Oat Patch",[2, 0, 0, 1]],
		1057: ["Sweetcorn Row",[2, 0, 0, 1]],
		1058: ["Rice Paddy",[2, 0, 0, 1]],
		1059: ["Millet Stand",[2, 0, 0, 1]],
		1060: ["Red Cabbage Bed",[2, 0, 0, 1]],
		1061: ["Butter Lettuce",[2, 0, 0, 1]],
		1062: ["Beetroot Row",[2, 0, 0, 1]],
		1063: ["Spring Onions",[2, 0, 0, 1]],
		1064: ["Leek Furrow",[2, 0, 0, 1]],
		1065: ["Pumpkin Patch",[2, 0, 0, 1]],
		1066: ["Striped Melon Vine",[2, 0, 0, 1]],
		1067: ["Strawberry Mound",[2, 0, 0, 1]],
		1068: ["Tomato Stakes",[4, 0, 0, 1]],
		1069: ["Climbing Beans",[4, 0, 0, 1]],
		1070: ["Grape Arbor",[4, 0, 0, 1]],
		1071: ["Hop Poles",[4, 0, 0, 1]],
		1072: ["Pepper Plants",[2, 0, 0, 1]],
		1073: ["Eggplant Bed",[2, 0, 0, 1]],
		1074: ["Potato Blossoms",[2, 0, 0, 1]],
		1075: ["Field Scarecrow",[3, 0, 0, 1]],
		1076: ["Orchard Ladder",[4]],
		1077: ["Tine Harrow",[3, 0, 2]],
		1078: ["Walking Plough",[4, 0, 2]],
		1079: ["Seed Drill",[5, 1, 2]],
		1080: ["Cider Press",[6, 2, 2]],
		1081: ["Winnowing Sieve",[2, 0, 1]],
		1082: ["Threshing Flail Stand",[3]],
		1083: ["Compost Bin",[4, 1]],
		1084: ["Bee Skep",[2, 0, 0, 2]],
		1085: ["Herb Drying Frame",[3]],
		1086: ["Rain Catcher",[4, 0, 1]],
		1087: ["Garden Wheelbarrow",[4, 0, 2]],
		1088: ["Copper Watering Can",[1, 0, 3]],
		1089: ["Stone Field Roller",[3, 4, 1]],
		1090: ["Cattail Bank",[1]],
		1091: ["Papyrus Clump",[2]],
		1092: ["Flowering Lily Pads",[1, 0, 0, 1]],
		1093: ["Pink Lotus",[2, 0, 0, 1]],
		1094: ["Floating Duckweed",[1]],
		1095: ["River Driftwood",[2]],
		1096: ["Reed Fish Trap",[3]],
		1097: ["Net Drying Poles",[4]],
		1098: ["Rope Mooring Post",[3, 0, 1]],
		1099: ["Rush Bundle Raft",[5]],
	}

static func model(id:int) -> Mesh:
	if id<1000 or id>1099: return null
	if not cache.has(id):
		var m := new()
		m.build(id-1000)
		cache[id] = m.bake()
	return cache[id]

func bake() -> Mesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := BoxMesh.new().get_faces()
	var bounds := AABB(parts[0][0],O)
	for part in parts:
		var half: Vector3 = part[1]*.5
		bounds = bounds.merge(Transform3D(part[3],part[0])*AABB(-half,half*2))
	var origin := bounds.get_center()
	origin.y = bounds.position.y
	for part in parts:
		var rot: Basis = part[3]
		surface.set_color(Color(part[2]).srgb_to_linear())
		for i in range(0,faces.size(),3):
			surface.set_normal(rot*Plane(faces[i],faces[i+1],faces[i+2]).normal)
			for j in 3: surface.add_vertex((part[0]+rot*(faces[i+j]*part[1])-origin)/16.0)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = .87
	surface.set_material(mat)
	surface.index()
	return surface.commit()

func box(p:Vector3,w:float,h:float,d:float,c:String,r:=Basis.IDENTITY) -> void:
	parts.append([p,Vector3(w,h,d),c,r])

func rod(a:Vector3,b:Vector3,w:float,c:String,depth:=0.0) -> void:
	box((a+b)*.5,w,a.distance_to(b),depth if depth else w,c,Basis(Quaternion(U,a.direction_to(b))))

func radial(angle:float) -> Vector3:
	return Vector3(sin(angle),0,cos(angle))

func leaf(p:Vector3,angle:float,length:float,rise:float,w:float,c:String) -> void:
	var r := Basis(U,angle)*Basis(X,-atan2(rise,length))
	var v := radial(angle)*length+U*rise
	box(p+v*.4,w,w*.24,v.length()*.8,c,r)
	box(p+v*.85,w*.55,w*.2,v.length()*.3,c,r)

func build(k:int) -> void:
	if k==0: sunflower()
	elif k<10: flowers(k)
	elif k<20: floor_plants(k)
	elif k<40: tree(k)
	elif k<55: rocks(k)
	elif k<75: crop(k)
	elif k<90: farm(k)
	else: shore(k)

func sunflower() -> void:
	rod(O,U*20,.75,GREEN)
	for i in 5: leaf(U*(3+i*2.7),1.5+i*2.65,5,2,3,LIME if i%2 else GREEN)
	for i in 5:
		var v := radial(1.5+i*2.65)*5+U*2
		var a := U*(3.36+i*2.7)
		rod(a,a+v*.77,.18,"b5cb58")
	var p := U*20
	for i in 14:
		var r := Basis(Z,i*TAU/14)
		box(p+r*U*(3.05+.31*(i%2))+Z*.12*(i%2),1.39,2.8,.73,GOLD if i%2 else "ffdc44",r)
	box(p,4.6,4.6,1.5,WOOD,Basis(Z,.785))
	box(p+Z*.2,4.6,4.6,1.4,BARK)
	for x in range(-1,2):
		for y in range(-1,2): box(p+Vector3(x,y,1),.6,.6,.3,"ac6736" if (x+y)%2 else "784324")

# Irregular phyllotaxis keeps clumps legible from all four rotations.
func rosette(p:Vector3,n:int,length:float,h:float,width:float,c:String,tint:String) -> void:
	for i in n: leaf(p,i*2.4,length*(1-.11*(i%3)),h*(1+.34*(i%4)),width,c if i%2 else tint)

func bloom(p:Vector3,n:int,s:float,c:String,heart:String,rise:=.35) -> void:
	for i in n:
		var a := i*TAU/n
		box(p+radial(a)*s*.67+U*rise*s*.48,s*minf(.96,4.6/n),s*.31,s,c,Basis(U,a)*Basis(X,-atan(rise)))
	box(p+U*s*.25,s*.86,s*.64,s*.86,heart)

func flowers(k:int) -> void:
	var n:int = [0,6,4,5,3,9,3,2,4,7][k]
	for i in n:
		var p := radial(i*2.4)*sqrt(i)*2.2
		var h:float = [0,7,10,9,18,10,9,12,15,10][k]*(1-.12*(i%3))
		var top := p+U*h+radial(i*2.4)*1.1
		rod(p,top,.35,GREEN)
		rosette(p,4,2.8,3.4 if k in [3,6,7,9] else 1.3,.65 if k==9 else 1.25,PINE,GREEN)
		leaf(p.lerp(top,.37),i*3.4,2,1.4,1,LIME)
		match k:
			1: bloom(top,9,1.32,"fffced",GOLD)
			2: bloom(top,5,1.85,"f14332","392636",.78)
			3,4:
				for j in (7 if k==4 else 4):
					var a := j*2.4 if k==4 else i*2.4+.7*(j%2)
					var start := top.lerp(p,j*.071)
					var bell := start+radial(a)*(1+j*.09)
					rod(start,bell,.23,GREEN)
					box(bell-U*.48,.99,1.22,1,"e36b9f" if k==4 else "6463d8")
					box(bell-U*1.08,1.3,.41,1.32,"ffb9cf" if k==4 else "9b9bff")
					box(bell-U*1.36,.58,.2,.56,CREAM)
			5,8:
				for j in (9 if k==8 else 5):
					var w := (.96+j*.145) if k==8 else (.64+j*.09)
					box(top.lerp(p,j*.054),w,.91,w,["d1a5ee","a469ce","703b9e"][mini(2,j/2)] if k==5 else ["c8e4ff","828ae6","5441b3"][mini(2,j/3)],Basis(U,j*.8))
			6:
				bloom(top,6,1.92,"ffe461",GOLD)
				box(top+U,1.35,1.85,1.35,"ed921a")
				box(top+U*1.89,1.9,.45,1.9,GOLD)
			7:
				bloom(top,3,2.2,"673895",GOLD,-.5)
				rosette(top,3,1.1,2,1.4,"b496eb","8261d2")
			9:
				box(top,1.5,1.75,1.6,CREAM)
				box(top+U*.7,1,1.1,1,"fffdf5",Basis(U,i))

func floor_plants(k:int) -> void:
	match k:
		10,11:
			for i in (8 if k==10 else 4):
				var a := i*2.4
				var f := radial(a)
				var last := O
				for j in 8:
					var t := (j+1)*.125
					var p := f*t*7+U*(13*t-9*t*t+i%3*t)
					if k==11: p = f*(1.5+cos(t*TAU-4)*1.5)+U*(t*9+i%3) if j>=4 else f*.15*t+U*(t*9+i%3*t*2)
					rod(last,p,.42,LIME)
					if k==10:
						for s in [-1,1]: leaf(p,a+s*1.12,1.66-t,.23,.66,GREEN if j<5 else LIME)
					last = p
				if k==11:
					rod(last,last-f*1.65,.76,GREEN)
					rod(last-f*1.65,last-f*1.65-U*1.45,.69,LIME)
			if k==11: rosette(O,12,4,2,1.6,GREEN,PINE)
		12:
			for j in 3: rosette(U*j*.65,9-j,7-j*2,1.7+j*1.8,2.3-j*.4,["376960","548c7a","7ab7a0"][j],"89b9a0")
		13:
			for p in [Vector3(0,3,0),Vector3(2,8,0),Vector3(-3,6,1),Vector3(4,12,0),Vector3(-3,10,1)]:
				box(p,4,5,1.9,GREEN)
				box(p,3,6,2,PINE)
				for j in 5: box(p+Vector3(j%2*1.5-.75,j-2,1),.31,.3,.37,CREAM)
				if p.y>=10: bloom(p+U*3,5,1.1,"f35578",GOLD,.85)
		14:
			for i in 10:
				var p := radial(i*TAU/10)*3.2+U*4
				box(p,2.38,8,2.3,GREEN if i%2 else PINE,Basis(U,i*TAU/10))
				for j in 4: box(p*1.35+U*(j*1.8-4),.39,.48,.5,CREAM)
			box(U*5,5,8.4,5,LIME)
			bloom(U*9,9,2.4,"ed5174",GOLD,.8)
		15:
			for i in 13:
				var p := radial(i*2.4)*sqrt(i)*1.45
				var t := p+U*(1.8+i%4*.45)
				rod(p,t,.2,GREEN)
				bloom(t,3,1.57,LIME if i%2 else GREEN,PINE)
				if i%4==0:
					rod(t,t+U*1.7,.22,GREEN)
					bloom(t+U*1.7,5,.8,CREAM,GOLD)
		_:
			for i in (6 if k==16 else 8):
				var p:Vector3 = radial(i*2.4)*(5 if k==16 else sqrt(i)*1.6)
				var h := 2.2+(i*3%5)*.66
				var t := p+U*h
				rod(p,t,1.15,CREAM)
				match k:
					16:
						box(t-U*.56,2,.44,2,CREAM)
						box(t,3.7,1,3.7,RED)
						box(t+U*.87,2.9,1,2.9,"eb422b")
						for j in 3: box(t+U*1.4+radial(i+j*2),.64,.26,.65,CREAM)
					17:
						box(t,2.9,.62,2.9,OAK,Basis(U,i))
						box(t+U*.55,2,1,2,"ae652d",Basis(U,i))
					18:
						for j in 5:
							var w := 2.4-j*.28
							box(t+U*j*.66,w,.76,w,WOOD if j%2 else BARK,Basis(U,j*.76))
					19: bloom(t,6,1.5,"f7ab32","c36c20",.8)

func crown(p:Vector3,w:float,h:float,c:String,tint:String,seed_index:int) -> void:
	box(p,w*1.48,h,w*1.42,c)
	box(p+U*h*.45,w*1.23,h*.51,w*1.13,tint)
	for j in 7:
		var f := radial(j*2.4+seed_index)
		box(p+f*w*.73+U*h*(j%3-1)*.23,w*.66,h*.61,w*.65,tint if j%3 else c)

func tree(k:int) -> void:
	if k==38:
		for i in 12:
			var r := Basis(Z,i*TAU/12)
			box(U*5+r*U*4,2.28,1.95,19+i%4,WOOD if i%3 else BARK,r)
			box(U*5+r*U*4+Z*(9.56+i%4*.5),2.19,1.51,.24,OAK,r)
		rod(U*8,U*13+X*5,2.2,BARK)
		rosette(U*10-Z*5,8,3,1.5,1.2,GREEN,LIME)
		return
	if k==39:
		for i in 6:
			var p := radial(i*2.4)*sqrt(i)*2.5
			for j in (4+i%3):
				box(p+U*(j*5+2.5),1.28,5,1.28,GREEN if i%2 else "889c3c")
				box(p+U*(j*5+4.66),1.48,.45,1.48,"c5c76a")
				if j>=3: rosette(p+U*(j*5+4.66),4,4,1,.88,LIME,PINE)
		return
	var h:float = [32,39,31,30,24,22,20,31,43,29,48,36,59,31,36,32,13,11][k-20]
	var w:float = [7,3,6,5,4,4,3,3,3,5,4,4,8,4,3,5,3,9][k-20]
	var bark := "efe4c5" if k==21 else BARK if k in [24,35] else WOOD
	var top := U*h
	if k in [29,33,34,35]: top += X*(12 if k==33 else 6)
	var fork := U*h*.48
	rod(O,fork,w,bark)
	rod(fork,top,w*.79,bark)
	for i in 6:
		var f := radial(i*TAU/6)
		rod(U*w*.67,f*w*(.83 if k==37 else 1.21)+U*w*.21,w*.39,BARK if i%2 else bark)
	for j in 9:
		var p := fork.lerp(top,(j-4)*.2) if j>4 else U*(j+.5)*h*.1
		box(p+Z*w*(.49 if j<5 else .39)+X*(j%3-1)*w*.16,w*.48,h*.039,.26,IRON if k==21 else BARK)
	if k==37:
		for i in 4: box(top+U*i*.13,7.5-i*1.6,.32,7.5-i*1.6,OAK if i%2==0 else WOOD)
		for j in 7:
			var p := U*(2+j*1.15)+radial(j*2.4)*5.2
			box(p,4.15,.52,4.13,CREAM)
			box(p+U*.33,3.66,.63,3.6,"b54e24")
		return
	if k==34:
		for i in 11:
			var a := i*2.4
			var mid := top+radial(a)*8+U*(2+i%4)
			leaf(top,a,8,2+i%4,3.5,LIME)
			leaf(mid,a,6,-6-i%3,3.6,GREEN)
			if i%2: box(top+radial(a)*2-U*1.6,2,4,2,"ad5525")
		return
	if k in [30,31,32]:
		var n := 7 if k==30 else 5 if k==31 else 9
		for j in n:
			var y := h*(.27+.73*j/(n-1)) if k!=32 else h*(.44+.56*j/(n-1))
			var size := (n-j+1)*(1.58 if k==31 else 1.31)
			crown(U*y,size,5 if k!=31 else 7,["1b5139","295560","274331"][k-30],["357454","558a89","507249"][k-30],j)
		return
	var low:String = ["46732f","628635","69902e","b34220","d77390","396d37","65832b","5d692a","4d7631","738139"][k%10]
	var high:String = ["7ca83f","9ab94d","a6bb4a","ee7824","ffc3cb","689442","9cb843","a49b3a","81a443","a0a949"][k%10]
	var n:int = [9,7,8,8,6,6,5,6,9,6,0,0,0,6,0,5,7][k-20]
	for i in n:
		var f := radial(i*2.4)
		var t := float(i)/n
		var start := fork.lerp(top,t)
		var p := start+f*(1-t*.72)*(16 if k==20 else 10)+U*6
		var radius := 11.0 if k==20 else 7.5
		var depth := 9.0
		match k:
			24:
				p = start+f*(12-t*5)+U*3
				radius = 8.3
				depth = 6.5
			21,28:
				p = start+f*(3 if k==28 else 5)+U*4
				radius = 4.2 if k==28 else 5.6
				depth = 11
			22,29:
				p = top+f*(13 if i else 0)-U*(i%3)*2
				depth = 5 if k==29 else 9
				radius = 9
			33:
				p = start+X*(9 if i%3 else -5)+U*3+Z*(i%3-1)*4
				depth = 4
				low = PINE
				high = "527e54"
			36:
				start = U*2
				p = f*6+U*(9+i%3*3)
				radius = 5
				depth = 6
		var elbow := start.lerp(p,.65)-U*2
		rod(start,elbow,w*.53,bark)
		rod(elbow,p,w*.36,bark)
		if k==35:
			rod(elbow,elbow+U*5+f*4,1.1,BARK)
			continue
		crown(p,radius,depth,low,high,i)
		if k==22:
			for j in 6:
				var length := 12+(j*7+i)%11
				var q := p+radial(j+i)*7
				rod(q,q-U*length,1.7,low if j%2 else high)
				box(q-U*length,1,3,1,high)
		if k==24:
			for j in 6:
				var q := p+radial(j*2.4+i)*6.1+U*(j%3-1)*3
				box(q,2.26,1.8,2.3,"fff0dd" if j%2 else "ee92ae")
		if k in [25,26,27]:
			for j in 5:
				var q := p+radial(j*2.4+i)*5.3-U*(5.35+j%2)
				rod(q,q+U*4,.45,BARK)
				if k==27:
					for l in 4: box(q+radial(l*2)*.73,1,1.33,1,"f34920")
				else: box(q,2.65,3.1 if k==26 else 2.6,2.6,"ffdb32" if k==26 else RED)

func boulder(p:Vector3,w:float,h:float,d:float,c:String,cap:String,a:float) -> void:
	var r := Basis(U,a)
	box(p+U*h*.35,w,h*.7,d,c,r)
	box(p+U*h*.61,w*.78,h*.78,d*.8,cap,r)
	box(p+U*h*.36,w*1.04,h*.61,d*.68,c,r)

func rocks(k:int) -> void:
	var stone := ["676779","858391","5a5869","8d8885"]
	match k:
		40,52,53:
			for i in 7:
				var p := radial(i*2.4)*sqrt(i)*3
				var h := 10.0-i if k==40 else 3.0+i%3
				if k==53: p = radial(i*TAU/7)*5
				boulder(p,8-i*.5,h,7-i*.42,stone[i%4],GREEN if k==40 else IRON,i*.6)
				for j in 3:
					var q := p+U*h+radial(i+j*2)*1.6
					box(q,1.56,1+j*.63,1.8,[LIME,"64b292","ecca39"][0 if k==40 else k-51],Basis(Z,j*.4))
				if k==52: box(p+U*h,2.56,2.9,2.8,"c47544",Basis(X,i))
		41:
			for s in [-1,1]:
				var r := Basis(Z,-s*.13)
				for j in 4: box(X*s*3+r*U*(3+j*5),5,5.07,8-j,stone[(j+2)%4],r)
				boulder(X*s*6,5,4,9,IRON,stone[1],s*.45)
		42,48:
			for i in 10:
				var p := radial(i*2.4)*sqrt(i)*3.4
				var h := 21-i*1.5
				if k==42:
					box(p+U*h*.5,4.7,h,4.7,stone[i%3],Basis(U,.78))
					box(p+U*h,4.69,.48,4.69,STEEL,Basis(U,.78))
				else:
					for j in 5: box(p+U*h*(.1+j*.2),5-j,h*.21,5-j,["9b8771","c6b097","e3cdb1"][mini(j/2,2)],Basis(U,i))
		43,46,49:
			for i in (11 if k==49 else 16):
				var p := radial(i*2.4)*sqrt(i)*2.1
				if k==49: p = radial(i*TAU/11)*10
				if k==43: p = radial(i*2.4)*sqrt(i)*1.5+U*(15-i)*.35
				var w := 2.0+i%3
				boulder(p,6 if k==43 else w,1.3 if k==43 else 4+i%4 if k==49 else w*.45,w,stone[i%4],stone[(i+1)%4],i)
		44:
			for s in [-1,1]:
				for j in 5: boulder(X*s*(10-maxi(0,j-2)*2)+U*j*4,8-j*.6,5,9-j,"ac5736","e29055",j*.08)
			boulder(U*19,14,4,6,"b9623e","eda56b",.12)
		45,47:
			var y := 0.0
			for j in 7:
				var w:float = [11,8,7,6,5,14,10][j] if k==45 else 12-j*1.37
				var h := 4.0 if k==45 else 2.35-j*.11
				boulder(U*y+X*sin(j)*.64,w,h,w*.8,"ac5036" if k==45 else stone[j%4],"db8250" if k==45 else stone[(j+1)%4],j*.7)
				y += h
		50:
			for i in 14:
				var r := Basis(Z,i*TAU/14)
				var p := U*9+r*U*7
				box(p,4,4,7,stone[i%3],r)
				box(p-r*U*1.7+Z*.3,3,1.9,7,"b6a8cd",r)
				box(p-r*U*3+Z,.98+i%2,2+i%3,4,"9553d7" if i%2 else "d696ff",r)
			box(U*9-Z*2.6,11,11,2,"502963")
		51,54:
			boulder(O,13,3,9,IRON,STEEL,.1)
			for i in (7 if k==51 else 3):
				var r := Basis(U,i*2.4)*Basis(X,.18*i)
				var p := U*2+radial(i*2.4)*sqrt(i)*1.55
				var h := 14-i if k==51 else 23-i*6
				var w := 2.44 if k==51 else 5.2
				box(p+r*U*h*.5,w,h,w,"ccb8cb" if k==51 else "4393c4",r)
				for j in 3: box(p+r*U*(h+j),w*(1-j*.3),1.15,w*(1-j*.3),"fff5ef" if k==51 else "a5eeff",r)

func crop(k:int) -> void:
	# Soil terminates inside the cell; row edges meet when tiled.
	box(U*.49,16,.98,16,"517c84" if k==58 else "513324")
	for x in [-5,0,5]:
		for j in 4: box(Vector3(x,.99,j*4-6),4.42,.62,3.98,["72472c","70422b","64412c"][(j+x+6)%3])
	if k<60:
		for i in (6 if k==57 else 15):
			var p := Vector3((i%3-1)*(3.4 if k==57 else 5),1.2,floorf(i/3.0)*(7 if k==57 else 2.8)- (3.5 if k==57 else 5.6))
			var h:float = [10,12,21,6,14][k-55]+(i*7%5)*.65
			var t := p+U*h+X*sin(i)
			rod(p,t,.64 if k==57 else .29,GREEN if k in [57,58] else "b68c3a")
			for j in (5 if k==57 else 2): leaf(p.lerp(t,.15+j*.14),i+j*3,3.54 if k==57 else 2,3,1.42 if k==57 else .6,GREEN if j%2 else LIME)
			match k:
				55:
					for j in 5:
						var q := t-U*j*.61+X*(j%2-.5)*.65
						box(q,.74,.9,.91,GOLD if j%2 else "ffd877")
						rod(q,q+U*2.3,.13,CREAM)
				56,58:
					for j in 3:
						var q := t-U*j+radial(i+j*2)*1.14
						rod(t-U*j,q,.21,OAK)
						box(q-U*.7,.6,1.55,.6,CREAM if k==56 else GOLD)
				57:
					for j in 2:
						var q := p.lerp(t,.43+j*.25)+X*(j*2-1)*.8
						box(q,1.69,4,1.61,GOLD)
						box(q-U,1.9,2.55,1.87,LIME)
						box(q+U*2.2,.84,.96,.83,OAK)
					rosette(t,4,1.4,1.1,.4,GOLD,CREAM)
				59:
					for j in 4: box(t+U*j*.91,1.48-j*.18,1.2,1.45-j*.18,"994329" if j%2 else "c66a2b",Basis(U,j))
		return
	if k<65:
		for i in (4 if k<62 else 9):
			var p := Vector3(i%2*8-4,1.25,floorf(i*.5)*8-4) if k<62 else Vector3(i%3*5-5,1.25,floorf(i/3.0)*5-5)
			match k:
				60,61:
					rosette(p,9,3.6,1.35,2.3,PINE,GREEN)
					if k==60: crown(p+U*2.5,2.64,3,"742d63","aa5d96",i)
					else: rosette(p+U,13,2,2.3,2.2,"83b238","c6da58")
				62:
					box(p+U*.79,2.6,1.92,2.7,"9f234d")
					rosette(p+U*1.5,5,2,2.6,1.1,"733140",GREEN)
				63,64:
					box(p+U,1.8,2,1.77,CREAM)
					if k==64: rod(p,p+U*5,1.5,"c8da8b")
					rosette(p+U*(4.5 if k==64 else 1.7),5,1.7,3.3,1.21 if k==64 else .52,PINE,LIME)
		return
	if k<=67:
		for i in (8 if k==67 else 2 if k==66 else 3):
			var p := U*1.3+radial(i*2.4)*4.44
			if k==66: p = U*1.3+Z*(i*7-3.5)
			rod(U*1.3,p,.45,GREEN)
			rosette(p,5,2.9,1.2,1.5,GREEN,PINE)
			if k==67:
				bloom(p+U*2,5,.78,CREAM,GOLD)
				for j in 3: box(p+radial(j*2.11)*1.6+U*1.4,1.23,1.66,1.28,RED)
			elif k==66:
				for j in 12:
					var r := Basis(X,j*TAU/12)
					box(p+U*3+r*U*2.1,8,1.74,1.42,PINE if j%2 else LIME,r)
				box(p+U*3,10,3.9,3.9,GREEN)
				leaf(p+U*3+X*5,1.5,2.2,1.1,1.5,GREEN)
			else:
				for j in 10:
					var a := j*TAU/10
					var c:String = ["cc5419","f4801b"][j%2]
					box(p+U*2.9+radial(a)*2.2,1.68,4.85,2.16,c,Basis(U,a))
				box(p+U*3,4.3,5.6,4.3,"df6c12")
				rod(p+U*5,p+U*7+X,.78,BARK)
		return
	if k==70:
		for z in [-4,4]: box(U*22+Z*z,16,1.35,1.38,WOOD)
		for j in 6: box(Vector3(j*3-7.5,22.7,0),1,1,13,OAK)
	for i in (4 if k in [70,72,73,74] else 3):
		var p := Vector3(i%2*7-3.5,1,floorf(i*.5)*7-3.5) if k in [70,72,73,74] else Vector3(i*4-4,1,0)
		var h:float = [14,19,21,25,10,8,5][k-68]
		var q := p+U*h
		if k==69: q.x *= .1
		rod(p,q,1.1 if k<72 else .56,WOOD if k<72 else PINE)
		if k==70: crown(q,4.0,2.9,GREEN,LIME,i)
		if k==74: crown(p+U*2,4,3,PINE,GREEN,i)
		for j in 6:
			var a := j*2.4+i
			var start := p.lerp(q,.31+.124*j)
			var t := start+radial(a)*2+U*.9
			rod(start,t,.36,GREEN)
			leaf(t,a,1.83,1,1.53,LIME if j%2 else GREEN)
			match k:
				68,72,73:
					var w := 2.1 if k==68 else 1.2 if k==72 else 1.76
					box(t-U*1.21,w,2 if k==68 else 3,w,"542257" if k==73 else RED if j%3 else GOLD)
					box(t,w*.71,.62,w*.71,PINE)
					if k==72: box(t-U*2.8+X*.25,.72,1,.72,RED if j%3 else GOLD)
				69: rod(t,t-U*3.56+X*.46,.76,"99cc42")
				70,71:
					for l in 3:
						var w := 1.98-l*.39 if k==70 else 1.4-l*.22
						box(t-U*(.53+l*.86),w,1.08,w,["713579","512b67"][l%2] if k==70 else "cbda64",Basis(U,l))
				74: bloom(t,5,1.04,"efdafe",GOLD)

func wheel(p:Vector3,radius:float,solid:=false) -> void:
	for i in 12:
		var r := Basis(X,i*TAU/12)
		box(p+r*U*radius,1.42,.8,radius*.56,IRON,r)
		if not i%2: box(p+r*U*radius*.5,1,radius,.66,OAK,r)
		if solid: box(p+r*U*radius*.48,11,radius,radius*.55,"85858a" if i%2 else "989392",r)
	rod(p-X*1.25,p+X*1.25,1.4,WOOD)

func slats(p:Vector3,width:float,depth:float,n:int) -> void:
	box(p,width,.8,depth,BARK)
	for i in n:
		for s in [-1,1]:
			var q:Vector3 = p+U*(.9+1.27*i)
			box(q+X*s*width*.5,.66,1.22,depth+.6,WOOD if i%2 else OAK)
			box(q+Z*s*depth*.5,width-.04,1.22,.66,OAK if i%2 else WOOD)

func frame(w:float,h:float) -> void:
	for s in [-1,1]:
		box(X*s*w+U*h*.5,1.44,h,1.44,WOOD)
		box(X*s*w+U*.56,2.2,1.12,8,BARK)
		box(X*s*w+U*(h-1),1.62,.75,1.61,IRON)
	box(U*h,w*2+3,1.3,1.34,OAK)

func farm(k:int) -> void:
	match k:
		75:
			box(U*13,1.5,26,1.5,WOOD)
			box(U*20,24,1.15,1.14,OAK)
			box(U*16,7,10,4,"993b2c")
			box(U*14,7.37,1,4.23,BARK)
			box(U*24,5.7,6,5.5,"e5ba76")
			box(U*27,10,.85,9,GOLD)
			box(U*28.6,6.4,3.25,6.2,OAK)
			box(U*27.8,6.6,.85,6.4,BARK)
			box(U*21,6.53,1.28,6.23,"357280")
			box(Vector3(2,19,2.6),1.62,4,.68,"357280",Basis(Z,.31))
			for s in [-1,1]:
				box(X*s*6.75+U*19,7,3.84,3.26,"bb5436")
				box(Vector3(s*1.28,24.7,2.81),.76,.83,.27,BARK)
				for j in 6: box(Vector3(s*(11+j%2),18+j*.56,j%3-1),4,.53,.65,GOLD if j%2 else CREAM,Basis(Z,j*.12-.3))
			for j in 5: box(Vector3(j*.65-1.3,22.55+absf(j-2)*.26,2.81),.5,.3,.26,BARK)
			for j in 8: box(Vector3(j-3.5,11,1.56),.92,2+j%3,.91,OAK if j%2 else GOLD)
		76:
			for s in [-1,1]:
				rod(X*s*6+Z*5,U*30+X*s*3,1.23,WOOD)
				rod(X*s*4-Z*6,U*29+X*s*3,1,OAK)
				box(X*s*3+U*29,1.75,1.56,1.88,IRON)
			for j in 8: box(U*(2+j*3.7)+Z*(4.65-j*.61),11.5-j*.72,.8,1.54,OAK)
		77:
			for j in 5:
				box(X*(j-2)*4+U*3,1.55,1.1,13,WOOD)
				for z in [-5,0,5]: box(Vector3((j-2)*4,1.8,z),.63,4,.63,IRON,Basis(X,.2))
			for z in [-4,4]: box(U*4+Z*z,19,1.14,1.5,OAK)
			for s in [-1,1]: rod(X*s*7+U*4+Z*4,U*4+Z*12,.77,IRON)
		78:
			box(U*7,2,1.6,23,WOOD)
			box(U*7+Z*10,2.3,1.96,2.2,IRON)
			for s in [-1,1]:
				rod(U*6-Z*4,X*s*4+U*15-Z*12,1.14,OAK)
				box(X*s*4+U*15-Z*13,1.3,1.3,4,BARK)
				rod(U*7+Z*2,U*.55+X*s*2-Z*3,1.24,IRON)
				box(X*s*2+U*1.45-Z*3,4,.88,9,STEEL,Basis(U,-s*.42)*Basis(Z,s*.51))
		79,87,89:
			var p := U*4.4+Z*(5 if k==87 else 0)
			if k==87: wheel(p,4)
			if k==89: wheel(p,4,true)
			box(p,17 if k!=87 else 8,1,1,IRON)
			for s in [-1,1]:
				if k==79: wheel(p+X*s*7,4)
				var q:Vector3 = p+X*s*(3 if k==87 else 6.6)
				rod(q-U*.3,q+U*4-Z*18,1.18,WOOD)
				box(q+U*4-Z*17,1.33,1.33,4,BARK,Basis(X,.22))
				if k==87: rod(q-Z*10+U*2,q-Z*11-U*4.3,1,IRON)
			if k==87: slats(U*7-Z*3,10,11,3)
			if k==89:
				box(U*8-Z*16,15,1.43,1.49,OAK)
				box(U*7-Z*12,14,1,1,IRON)
			if k==79:
				slats(U*6,11,6,3)
				box(U*9,10.6,.45,5.6,GOLD)
				for j in 5: rod(X*(j-2)*2+U*6,X*(j-2)*2+Z*3+U*.48,.81,IRON)
		80:
			frame(7,20)
			box(U*3,15,2,12,WOOD)
			for i in 16:
				var a := TAU*i/16
				box(U*7+radial(a)*5,1.86,6,.88,OAK if i%2 else WOOD,Basis(U,a))
				for y in [5,9]: box(U*y+radial(a)*5.46,2.19,.72,.38,IRON,Basis(U,a))
			box(U*10,7.5,1.44,7.5,BARK)
			box(U*17,2,14,2,IRON)
			for j in 10: box(U*(11+j*1.21),2.62,.47,2.6,STEEL,Basis(Z,.16))
			box(U*23,13,1,1,OAK)
			box(U*3+Z*7,2,.84,5,IRON)
		81:
			for i in 16:
				var a := TAU*i/16
				box(radial(a)*7+U*1.3,2.8,2.6,.76,OAK if i%2 else WOOD,Basis(U,a))
			for j in range(-6,7):
				var length := 2*sqrt(49-j*j)
				box(X*j+U*.5,.31,.25,length,GOLD)
				box(Z*j+U*.7,length,.25,.31,OAK)
			for s in [-1,1]: box(X*s*8+U,3,1.2,1.79,BARK)
		82,85:
			frame(8,18)
			if k==82:
				for j in 3:
					var p := X*(j-1)*5+U*18+Z
					rod(p,p-U*17,1,OAK)
					rod(p,p+X*2-U,1,IRON)
					rod(p+X*2-U,p+X*2-U*9,1.5,WOOD)
			else:
				for j in 6:
					var p := X*(j-2.5)*2.5+U*17
					rod(p+U,p-U*7,.55,GOLD)
					for l in 5: leaf(p-U*(2+l),l*2.4,1.2,-2,1,PINE if j%2 else GREEN)
					box(p-U*8,1.83,2+j%3,1.85,["936ab6",GOLD,RED][j%3])
		83,86:
			slats(U*.5,13,13,8)
			for x in [-6,6]:
				for z in [-6,6]: box(Vector3(x,5.5,z),1.45,11,1.48,BARK)
			if k==83:
				for i in 16:
					var p := Vector3(i%4*3-4.5,9.5,i/4*3-4.5)
					box(p,3,1+i%3,3,[BARK,WOOD,"604424"][i%3])
					leaf(p+U*(.44+.5*(i%3)),i,2,.4,1.2,GREEN if i%3 else GOLD)
			else:
				box(U*10,12,.3,12,"4697ad")
				for s in [-1,1]:
					box(U*12+X*s*5,9,.68,15,IRON,Basis(Z,s*.35))
					box(U*7+X*s*6.9,1,.89,14,STEEL)
				box(U*3+Z*8,1.62,1.63,4,IRON)
				box(U*4+Z*9,2.51,.57,1,GOLD)
		84:
			box(U*.75,14,1.5,14,WOOD)
			for j in 10:
				var w := 11.0-pow(maxi(j-4,0),2)*.29
				box(U*(2+j*1.1),w,1.1,w,OAK if j%2 else GOLD,Basis(U,.12*(j%2)))
			box(U*3+Z*5.78,3,2,1,"34211b")
			box(U*2+Z*6,5,.55,3,OAK)
		88:
			for j in 12:
				var a := j*TAU/12
				box(radial(a)*3.8+U*3.5,2.11,7,.52,"ae5736" if j%2 else "ce7a4d",Basis(U,a))
				box(radial(a)*3.8+U*7,2.24,.44,.67,"74a592",Basis(U,a))
			box(U*.32,6,.64,6,WOOD)
			for s in [-1,1]: box(Z*s*3.8+U*8.4,.67,5,.68,IRON)
			box(U*10.65,1,1,8.25,OAK)
			rod(X*3+U*2,X*10+U*7,1.72,"bb673d")
			box(X*10+U*7,1.45,3,3,"72a08b",Basis(Z,.64))
			for y in [2,6]: box(U*y-X*5,4,.71,.71,IRON)
			box(U*4-X*7,.77,4.56,.77,OAK)

func shore(k:int) -> void:
	match k:
		90,91:
			for i in (8 if k==90 else 5):
				var p := radial(i*2.4)*sqrt(i)*2.1
				var q := p+U*(11+i*3%7)+radial(i*2.4)*1.87
				rod(p,q,.41,GREEN)
				rosette(p,4,2.4,4,.73,LIME,GREEN)
				if k==90:
					box(q,1.25,4,1.3,"783b22")
					box(q+U*2.4,.32,1.2,.31,GOLD)
				else:
					rosette(q,10,3.35,-1,.74,GREEN,LIME)
					rosette(q,6,1.64,.6,.56,LIME,GOLD)
		92,93,94:
			for i in (22 if k==94 else 3):
				var p := radial(i*2.4)*sqrt(i)*(1.52 if k==94 else 5.45)
				if k==94:
					box(p+U*(i%3)*.1,1.44+i%2,.28,1.62,GREEN if i%2 else LIME,Basis(U,i))
					box(p+U*.26+X*.68,1,.29,.91,"b3d361")
					continue
				p.y += i*.13
				for j in 9:
					var a := (j+1)*TAU/10+i
					box(p+radial(a)*1.81,2.16,.33,3.68,GREEN if j%2 else "427944",Basis(U,a))
					rod(p+U*.2,p+U*.2+radial(a)*3,.14,LIME)
				if i==0 or (i==1 and k==92):
					if k==93:
						rod(p,p+U*5,.42,PINE)
						bloom(p+U*5,9,3.22,"f0799a",GOLD,.69)
						bloom(p+U*5.6,6,2,"ffc1cb",GOLD,1.1)
					else: bloom(p+U*.4,8,1.92,CREAM,GOLD,.71)
		95:
			var a := X*-10+U*1.3
			for j in 6:
				var p := a+Vector3(3.5,sin(j)*.96,cos(j)*2)
				rod(a,p,3.1-j*.28,"a48666" if j%2 else "c6ae8d")
				if j%2: rod(a,a+Vector3(2,j,4-j*1.5),1.37,"987a5e")
				a = p
			for j in 6: boulder(Vector3(j*3-7,.5,3*sin(j)),3,1.7,2,IRON,STEEL,j)
		96:
			for i in 16:
				var r := Basis(Z,i*TAU/16)
				var p := U*5+r*U*4
				rod(p-Z*7,p+Z*6,.62,OAK)
				rod(p+Z*6,p+Z*2-r*U*2.53,.48,GOLD)
				for z in [-7,-3,2,6]: box(p+Z*z,1.71,.67,.76,WOOD,r)
			box(U*5-Z*7,6,6,.74,BARK)
		97:
			frame(11,17)
			for j in 11:
				var p := Vector3(j*2-10,17,1)
				rod(p,p-U*(12+sin(j*.32)*2),.18,CREAM)
				box(p-U*11,.92,1.48,.92,RED if j%2 else OAK)
			for j in 7: box(U*(16-j*1.8)+Z,21,.18,.19,CREAM)
		98:
			box(U*6,5,12,5,WOOD)
			box(U*12,4.55,.34,4.55,OAK)
			box(U*10,5.37,1.2,5.37,IRON)
			for j in 5: box(U*(4+j),6,.94,6,OAK if j%2 else "e8bc78",Basis(U,.1*j))
			rod(U*5+Z*3,U*.5+Z*6,.83,OAK)
			for j in 12:
				var a := TAU*j/12
				box(Z*8+U*.54+radial(a)*2.6,1.5,1,.91,OAK,Basis(U,a))
		99:
			for i in 11:
				var p := X*(i-5)*1.45+U*.75
				box(p,1.39,1.5,21+i%3,GOLD if i%2 else OAK)
				for s in [-1,1]:
					rod(p+Z*10*s,p+Z*14*s+U*2,1.4,OAK)
					box(p+Z*7*s,1.51,1.86,1.28,BARK)
			for z in [-6,6]: box(U*2+Z*z,17,1.12,1.36,WOOD)
			rod(Vector3(-7,2.7,-8),Vector3(6,2.7,9),.72,BARK)
			box(Vector3(5,2.7,8),3,.71,5,WOOD,Basis(U,.65))
