extends Node3D
## Bow faces -Z. Each assembly is an indexed mesh; no nodes per plank.
const BRASS := 'f2b953'
const OAK := ['502d21','743920','985027','b66a36','d28b49']
const ROPE := '513526'
const TEAL := '117477'
const IRON := '343037'
const RED := 'bb322a'
const LINEN := 'fff0c6'
enum { FISH, COG, KITE }
const SPEED := [1.88,2.8,3.28]
const NEAR := [14,16,21]
# Half-width, clearance above water, half-length with projecting spars.
const SPACE := [Vector3(3.05,3.45,3.15),Vector3(3,9.25,5.3),Vector3(4.05,12.8,7.65)]
# Bound retained geometry to three immutable kits and one wake. The
# animated parts are independent; never hold a node or world in this cache.
static var kits := [{},{},{}]
static var wash:Mesh
var kind:int
var sleeves:Array[MeshInstance3D] = []
var dipped := false
var oars:Array[MeshInstance3D] = []
var rower:MeshInstance3D
var lookout:MeshInstance3D
var route:AABB
var heading:Vector3
var recheck := 0.0
var revision := -1
var obstructed := false
var start:Vector3
var power := 1.0
var travel := 0.0
var course_length:float
var berth:=Vector3.INF
var dwell:=0.0
var called:=false
var moorings:MeshInstance3D
var phase := 0.0
var deck:MeshInstance3D
var flag:MeshInstance3D
var foam:MeshInstance3D

# Reuse a single indexed unit cube, including hard edge normals.
class Joiner:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var indices := PackedInt32Array()
	var cube := BoxMesh.new().get_mesh_arrays()
	var points:PackedVector3Array = cube[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array = cube[Mesh.ARRAY_NORMAL]
	var order:PackedInt32Array = cube[Mesh.ARRAY_INDEX]

	func box(at:Vector3,size:Vector3,color:String,basis:=Basis.IDENTITY):
		var start := v.size()
		var paint := Color(color).srgb_to_linear()
		for i in points.size():
			v.append(at+basis*(points[i]*size))
			n.append(basis*normals[i])
			c.append(paint)
		for j in order: indices.append(start+j)

	func line(a:Vector3,b:Vector3,t:float,color:String):
		var axis := (b-a).normalized()
		var up := Vector3.UP if absf(axis.y)<.99 else Vector3.RIGHT
		box((a+b)*.5,Vector3(t,t,a.distance_to(b)+t*.4),color,Basis.looking_at(axis,up))

	func finish() -> Mesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = n
		arrays[Mesh.ARRAY_COLOR] = c
		arrays[Mesh.ARRAY_INDEX] = indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.roughness = .82
		mesh.surface_set_material(0,mat)
		return mesh

func _piece(parent:Node,title:String,mesh:Mesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = title
	part.mesh = mesh
	parent.add_child(part)
	return part

static func bounds(type:int,direction:Vector3,at:Vector3,extra:float) -> AABB:
	var dim:Vector3 = SPACE[type]
	var half := Vector3(dim.x,0,dim.z+extra)
	if direction.x!=0: half = Vector3(half.z,0,half.x)
	return AABB(at-half-Vector3.UP*.8,half*2+Vector3.UP*(dim.y+.8))

func _ready():
	name = ['HerringBoat','SpiceCog','BlackKite'][kind]
	var kit:Dictionary = kits[kind]
	if kit.is_empty():
		var j := Joiner.new()
		match kind:
			FISH: _tender(j)
			COG:
				_hull(j)
				_sail(j)
				_crew(j,Vector3(.6,1.07,2.1),RED)
				_boots(j,_station())
				_barrel(j,Vector3(0,1.07,.65))
			KITE: _privateer(j)
		kit.deck = j.finish()
		if kind==FISH:
			_rowlocks(kit)
		else:
			kit.streamer = _pennant()
			kit.lookout = _watch()
	deck = _piece(self,'Deck',kit.deck)
	if berth.is_finite():
		# Ships approach with the quay to starboard. Two hawsers run
		# from the rail to the rope bands on the outer pair of piles.
		if not kit.has('ties'):
			var j:=Joiner.new()
			for s in [-1,1]:
				var rail:=Vector3(1.05,1.37,2.75*s)
				var slack:=Vector3(3.2,.73,2.4*s)
				j.line(rail,slack,.088,'ab743c')
				j.line(slack,Vector3(5.2,.76,2*s),.088,'ab743c')
			kit.ties=j.finish()
		moorings=_piece(self,'Moorings',kit.ties)
	if kind==FISH:
		rower = _piece(deck,'Fisher',kit.rower)
		rower.position = Vector3(0,.51,.22)
		for s in [-1,1]:
			var oar := _piece(deck,'Port' if s<0 else 'Starboard',kit[s])
			oar.position = Vector3(s*.83,.61,.55)
			oars.append(oar)
			sleeves.append(_piece(deck,'Sleeve'+str(s),kit.sleeve))
	else:
		flag = _piece(deck,'Streamer',kit.streamer)
		flag.position = Vector3(0,11.67,1.12) if kind==KITE else Vector3(0,8.36,-.35)
		lookout = _piece(deck,'Lookout',kit.lookout)
		lookout.position = _station()+Vector3.UP*.48
	if not wash: wash = _wake()
	foam = _piece(self,'Foam',wash)
	foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	animate(0)

func _pennant() -> Mesh:
	var j := Joiner.new()
	for i in 10:
		var y := .08*sin(i*1.3)
		var x := .114*sin(i)
		if kind==KITE:
			for s in [-1,1]:
				var h := .49-maxf(i-5,0)*.088
				j.box(Vector3(x,y+s*(.49-h*.5),.17+.33*i),Vector3(.14,h,.34),RED if i%3 else 'f44332')
		else:
			j.box(Vector3(x,y,.12+.24*i),Vector3(.13,.59-.056*i,.25),BRASS if i%3 else 'd5841d')
	return j.finish()

func _wake() -> Mesh:
	var j := Joiner.new()
	for s in [-1,1]:
		for i in 19:
			var k := i/18.0
			var x := .43+minf(1.2,k*3.7)+k*.52
			if i%5==0: continue
			if i>11: j.box(Vector3(s*(x+.34),.034,-3.4+8.3*k),Vector3(.13,.048,.24),'88c3cd')
			j.box(Vector3(s*x,.025,-3.7+8.3*k),Vector3(.17+.16*fmod(i*.67,1),.069,.415),'d7ffff' if i%3 else '8bcbd6',Basis(Vector3.UP,s*(.6-k*.55)))
	return j.finish()

func animate(dt:float) -> Vector3:
	phase = fposmod(phase+dt*(3.45 if kind==FISH else 1.68),TAU)
	deck.position.y = .048*sin(phase*2)
	deck.rotation = Vector3(.016*cos(phase),0,.035*sin(phase))
	var size:float = [.57,1.0,1.43][kind]
	foam.visible = power>.1
	if moorings: moorings.visible=dwell>0
	foam.position.z = .18*sin(phase*3)
	foam.scale = Vector3(size*(1.0+.04*cos(phase*4)),1,size)
	if flag:
		lookout.rotation.y = .59*sin(phase+kind)
		flag.rotation = Vector3(.046*sin(phase*4),.18*sin(phase*5),0)
		return Vector3.INF
	rower.rotation.x = .18*cos(phase)*power
	var dip := .13+power*(.18+.18*sin(phase))
	var low := Vector3.INF
	for i in 2:
		var s := i*2-1
		oars[i].rotation = Vector3(0,s*.72*cos(phase)*power,-s*dip)
		var shoulder := rower.transform*Vector3(s*.27,.45,0)
		var hand := oars[i].transform*Vector3(-s*.5,0,0)
		var arm := Basis.looking_at(hand-shoulder,Vector3.RIGHT)
		sleeves[i].transform = Transform3D(arm*Basis.from_scale(Vector3(1,1,hand.distance_to(shoulder))),(hand+shoulder)*.5)
		var blade := oars[i].global_transform*Vector3(s*1.72,0,0)
		if blade.y<low.y: low = blade
	var dry := not dipped
	dipped = low.y<=global_position.y
	return low if dry and dipped and power>.9 else Vector3.INF

# Flared lapstrake sides, contrasting wales, rail pins and curved sheer.
func _hull(j:Joiner):
	var widths := [.18,.43,.73,.99,1.18,1.32,1.41,1.44,1.44,1.41,1.36,1.28,1.17,1.04,.94,.84]
	for i in widths.size():
		var w:float = widths[i]
		var z := (i-7.5)*.5
		var rise := maxf(0,absf(z)-2.25)*.32
		j.box(Vector3(0,.31,z),Vector3(w*1.78,1.32,.502),OAK[1])
		j.box(Vector3(0,1.0,z),Vector3(w*2.0-.06,.14,.498),OAK[3+i%2])
		for s in [-1,1]:
			for k in 6:
				var col:String = OAK[mini(k,3)]
				if k==4: col = TEAL
				if k==2: col = ['914724','a0522a','944924'][i%3]
				var pos := Vector3(s*(w-.15+k*.036),-.105+k*.246+rise*.66,z)
				j.box(pos,Vector3(.22,.255,.504),col)
				if k==4:
					j.box(pos+Vector3(.12*s,0,0),Vector3(.037,.081,.081),BRASS)
			var post := Vector3(s*(w+.06),1.29+rise*.77,z)
			j.box(post,Vector3(.127,.55,.119),OAK[0])
			j.box(post+Vector3.UP*.24,Vector3(.167,.085,.507),OAK[4])
			j.box(post-Vector3.UP*.29,Vector3(.178,.069,.51),BRASS)
	j.box(Vector3(0,1.12,-4.02),Vector3(.23,2.4,.24),OAK[0])
	j.line(Vector3(0,1.76,-4.02),Vector3(0,2.4,-4.54),.21,OAK[1])
	j.box(Vector3(0,2.4,-4.54),Vector3(.26,.27,.28),BRASS)
	for s in [-1,1]:
		var anchor := Vector3(s*1.17,1.24,-2.21)
		j.line(anchor,anchor+Vector3(.19*s,-.82,0),.09,IRON)
		j.box(anchor,Vector3(.16,.15,.16),BRASS)
		for d in [-1,1]:
			j.line(anchor+Vector3(.19*s,-.82,0),anchor+Vector3(.21*s,-.63,d*.31),.108,IRON)
		# Three bales lashed to the deck beneath the sail.
		for i in 3:
			var bale := Vector3(.89*s,1.47,.31+i*.52)
			j.box(bale,Vector3(.6,.8,.5),'c59b58')
			j.box(bale,Vector3(.62,.82,.075),ROPE)
			j.box(bale+Vector3.UP*.14,Vector3(.625,.062,.51),ROPE)
	j.box(Vector3(0,.98,3.96),Vector3(1.66,1.75,.18),OAK[2])
	j.box(Vector3(0,1.9,3.96),Vector3(1.88,.135,.25),BRASS)
	j.box(Vector3(0,.42,4.16),Vector3(.19,1.66,.32),OAK[0])

func _sail(j:Joiner):
	var mast := Vector3(0,7.0,-.35)
	j.box(Vector3(0,4.81,-.35),Vector3(.23,7.88,.23),OAK[1])
	for y in [1.4,2.1,6.8,7.25,8.75]: j.box(Vector3(0,y,-.35),Vector3(.265,.118,.265),BRASS)
	var yard := Basis(Vector3.UP,-.89)
	j.box(mast,Vector3(6,.16,.16),OAK[2],yard)
	for s in [-1,1]:
		var tip := mast+yard*Vector3(s*2.93,0,0)
		j.box(tip,Vector3(.12,.2,.2),BRASS,yard)
		j.line(tip,mast+Vector3.UP*.95,.041,ROPE)
		if s>0: j.line(mast,Vector3(0,1.86,3.94),.055,ROPE)
		else: j.line(tip,Vector3(0,2.2,-4.25),.052,ROPE)
		var a := Vector3(s*1.42,1.5,.17)
		var b := a+Vector3.BACK*1.48
		for base in [a,b]: j.line(base,mast,.055,ROPE)
		for i in range(1,12): j.line(a.lerp(mast,i*.065),b.lerp(mast,i*.065),.041,'98643b')
	# A bellying striped sail stitched to a braced yard.
	for row in 9:
		var fraction := (row+.5)/9
		var width := lerpf(5.4,4.45,fraction)/9
		for stripe in 9:
			var edge := absf(stripe-4)/4
			if row==0: j.box(mast+yard*Vector3(width*(stripe-4),-.088,-.08),Vector3(.062,.25,.235),ROPE,yard)
			var pos := Vector3(width*(stripe-4),-fraction*4.18,-.14-.56*sin(fraction*PI)+.08*edge)
			var col:String = [RED,'d34727'][row%2] if stripe%2==0 else [LINEN,'f1d9a6'][row%2]
			j.box(mast+yard*pos,Vector3(width+.006,.47,.26),col,yard)
			if row==8: j.box(mast+yard*(pos+Vector3.DOWN*.24),Vector3(width+.012,.075,.28),BRASS,yard)

func _station() -> Vector3:
	return Vector3(.85,3.59,4.92) if kind==KITE else Vector3(-.48,1.07,-2.18)

# Feet planted, upper body turning to scan the horizon under a raised hand.
func _watch() -> Mesh:
	var j := Joiner.new()
	var coat := RED if kind==KITE else TEAL
	_tunic(j,Vector3.DOWN*.48,coat,true)
	j.line(Vector3(-.29,.48,0),Vector3(-.39,.61,-.33),.17,coat)
	j.line(Vector3(-.39,.61,-.33),Vector3(-.22,.88,-.32),.14,coat)
	j.box(Vector3(-.125,.88,-.29),Vector3(.27,.092,.15),'e1a56c')
	j.box(Vector3(0,.62,-.038),Vector3(.45,.1,.39),BRASS)
	if kind==KITE:
		j.box(Vector3(0,.98,0),Vector3(.78,.095,.76),IRON)
		j.box(Vector3(0,1.1,0),Vector3(.56,.21,.55),IRON)
		j.box(Vector3(0,1.04,0),Vector3(.58,.089,.57),'bc2e39')
		for i in 4:
			j.box(Vector3(.31,1.14+.069*i,.11*i),Vector3(.09,.14,.16),LINEN if i%2 else BRASS)
	return j.finish()

func _crew(j:Joiner,base:Vector3,coat:String):
	_boots(j,base)
	_tunic(j,base,coat,false)

func _boots(j:Joiner,base:Vector3):
	for s in [-1,1]:
		j.box(base+Vector3(.115*s,.25,0),Vector3(.17,.5,.23),IRON)
		j.box(base+Vector3(.12*s,.09,-.055),Vector3(.19,.18,.32),OAK[0])

func _tunic(j:Joiner,base:Vector3,coat:String,watching:bool):
	for s in [-1,1]:
		if watching and s<0: continue
		j.box(base+Vector3(.29*s,.81,0),Vector3(.17,.43,.24),coat)
		j.box(base+Vector3(.29*s,.59,-.09),Vector3(.15,.18,.24),'d69057')
	j.box(base+Vector3.UP*.74,Vector3(.48,.66,.32),coat)
	j.box(base+Vector3.UP*.6,Vector3(.49,.102,.348),OAK[0])
	j.box(base+Vector3.UP*1.26,Vector3(.42,.42,.4),'e1a56c')
	j.box(base+Vector3(0,1.22,.15),Vector3(.445,.37,.18),OAK[0])
	j.box(base+Vector3.UP*1.48,Vector3(.49,.17,.51),coat)
	j.box(base+Vector3.UP*1.56,Vector3(.34,.12,.36),coat)
	for s in [-1,1]: j.box(base+Vector3(s*.105,1.29,-.205),Vector3(.065,.062,.038),IRON)

func _barrel(j:Joiner,base:Vector3):
	for i in 4: j.box(base+Vector3.UP*.35,Vector3(.5,.7,.21),OAK[2+i%2],Basis(Vector3.UP,i*PI*.25))
	for h in [.13,.56]:
		for i in 4: j.box(base+Vector3.UP*h,Vector3(.53,.073,.22),IRON,Basis(Vector3.UP,i*PI*.25))

# Open fishing tender with fish basket, cork floats and an aft trolling line.
func _tender(j:Joiner):
	var widths := [.17,.38,.58,.72,.81,.85,.85,.85,.81,.74,.65,.52,.43]
	for i in widths.size():
		var w:float = widths[i]
		var rise := (.85-w)*.46
		var z := (i-6)*.38
		j.box(Vector3(0,.02,z),Vector3(w*1.92,.33,.389),OAK[1])
		j.box(Vector3(0,.205,z),Vector3(w*1.8,.046,.373),OAK[3+i%2])
		for s in [-1,1]:
			for k in 4:
				var col:String = [OAK[0],OAK[2],'247462','309880'][k]
				j.box(Vector3(s*(w+.028*k-.09),-.09+.173*k+rise,z),Vector3(.155,.18,.385),col)
			j.box(Vector3(s*w,.54+rise,z),Vector3(.16,.073,.386),BRASS)
			if i%2: j.box(Vector3(s*(w+.087),.38+rise,z),Vector3(.035,.055,.077),LINEN)
	j.box(Vector3(0,.44,-2.42),Vector3(.19,1.07,.21),OAK[0])
	j.box(Vector3(0,.99,-2.42),Vector3(.23,.12,.23),BRASS)
	j.box(Vector3(0,.29,2.44),Vector3(.89,.79,.15),OAK[0])
	for z in [-1.1,.22,1.43]: j.box(Vector3(0,.47,z),Vector3(1.45,.095,.3),OAK[4])
	_barrel(j,Vector3(.12,.23,1.94))
	j.line(Vector3(-.33,.29,1.23),Vector3(-1.06,2.85,2.52),.054,OAK[3])
	j.line(Vector3(-1.06,2.85,2.52),Vector3(-1.61,.26,2.73),.022,ROPE)
	for i in 3: j.box(Vector3(-1.61,.21+i*.087,2.73),Vector3(.095,.1,.096),RED if i!=1 else LINEN)
	for i in 5:
		var b := Vector3(.68,.62+.067*sin(i),.85+i*.25)
		j.box(b,Vector3(.31,.22,.28),'a5946b')
		j.box(b+Vector3(.18,.04,0),Vector3(.12,.14,.135),RED if i%2 else LINEN)
	for y in [.59,.73]: j.box(Vector3(0,y,-1.18),Vector3(1.08,.126,.62),OAK[2])
	for i in 4:
		var fish := Vector3(.21*(i-1.5),.83,-1.21)
		j.box(fish,Vector3(.169,.19,.48),'739da8')
		j.box(fish+Vector3(0,.05,.29),Vector3(.2,.079,.124),'2d646f')
		j.box(fish+Vector3(0,.1,-.04),Vector3(.14,.03,.31),LINEN)
	for s in [-1,1]:
		j.box(Vector3(s*.83,.61,.55),Vector3(.12,.24,.125),IRON)
		j.box(Vector3(s*.115,.42,.41),Vector3(.18,.18,.47),IRON)

func _rowlocks(kit:Dictionary):
	var j := Joiner.new()
	# The oarsman faces aft. Hands ride the handles, not the hull.
	j.box(Vector3(0,.27,0),Vector3(.54,.6,.36),TEAL)
	j.box(Vector3(0,.51,0),Vector3(.55,.14,.39),RED)
	j.box(Vector3(0,.77,0),Vector3(.43,.39,.42),'cf8b55')
	j.box(Vector3(0,.63,.13),Vector3(.45,.19,.2),OAK[0])
	j.box(Vector3(0,.97,0),Vector3(.78,.073,.68),'db9f44')
	j.box(Vector3(0,1.08,0),Vector3(.54,.18,.47),'ffc755')
	for s in [-1,1]:
		j.box(Vector3(s*.11,.79,.211),Vector3(.06,.056,.03),IRON)
	kit.rower = j.finish()
	for s in [-1,1]:
		j = Joiner.new()
		j.box(Vector3(s*.54,0,0),Vector3(2.36,.075,.075),OAK[4])
		j.box(Vector3(-s*.5,0,0),Vector3(.14,.15,.15),'d89057')
		j.box(Vector3(s*1.72,0,0),Vector3(.57,.215,.077),OAK[3])
		j.box(Vector3(s*1.85,0,0),Vector3(.13,.22,.08),TEAL)
		for x in [0,.13,1.42]: j.box(Vector3(s*x,0,0),Vector3(.059,.099,.099),BRASS)
		kit[s] = j.finish()
	j = Joiner.new()
	j.box(Vector3.ZERO,Vector3(.17,.17,1),'29645a')
	kit.sleeve = j.finish()

# High stern gallery, black topsides, a raked beak and two working masts.
func _privateer(j:Joiner):
	var widths := [.16,.58,.96,1.31,1.59,1.78,1.93,2.02,2.08,2.1,2.1,2.09,2.08,2.04,2.0,1.92,1.85,1.8,1.75,1.7]
	for i in widths.size():
		var w:float = widths[i]
		var z := (i-9.5)*.6
		var lift := maxf(0,absf(z)-3.3)*.31
		j.box(Vector3(0,.48,z),Vector3(maxf(.21,w*2-.21),1.73,.61),OAK[0])
		j.box(Vector3(0,1.38,z),Vector3(2*w,.125,.596),OAK[2+i%2])
		for s in [-1,1]:
			for k in 6:
				var p := Vector3(s*(w-.24+k*.054),-.18+k*.34+lift*.65,z)
				var color:String = ['39252a','483134','60382a','24222a','38303a','8f2130'][k]
				j.box(p,Vector3(.29,.35,.61),color)
				if k==3 or k==5:
					j.box(p+Vector3(s*.15,.14,0),Vector3(.051,.051,.61),BRASS if k==5 else OAK[3])
			var rail := Vector3(s*w,1.85+lift*.67,z)
			j.box(rail,Vector3(.17,.62,.155),OAK[0])
			j.box(rail+Vector3.UP*.32,Vector3(.22,.1,.615),OAK[3])
			if i%2==1 and i in range(5,16):
				# Cinquefoil shield bosses, hung below the rail.
				var boss := rail+Vector3(.22*s,-.52,0)
				for a in 4:
					j.box(boss,Vector3(.13,.73,.3),IRON,Basis(Vector3.RIGHT,a*PI*.25))
				j.box(boss+Vector3(.08*s,0,0),Vector3(.075,.39,.39),RED,Basis(Vector3.RIGHT,PI*.25))
				j.box(boss+Vector3(.14*s,0,0),Vector3(.11,.2,.2),BRASS)
	j.box(Vector3(0,1.39,-5.9),Vector3(.36,3.05,.39),OAK[0])
	j.line(Vector3(0,2.26,-5.4),Vector3(0,3.3,-7.17),.23,OAK[2])
	j.box(Vector3(0,3.34,-7.16),Vector3(.28,.32,.31),BRASS)
	j.box(Vector3(0,1.12,5.98),Vector3(3.45,2.79,.23),OAK[0])
	j.box(Vector3(0,2.49,4.89),Vector3(3.6,1.78,2.16),'302532')
	for y in [2.0,3.18,3.51]: j.box(Vector3(0,y,4.9),Vector3(3.98,.16,2.46),BRASS if y==3.18 else OAK[2])
	for s in [-1,1]:
		for i in 4:
			var window := Vector3(s*1.83,2.73,4.12+i*.51)
			j.box(window,Vector3(.09,.57,.36),'fcb554')
			j.box(window,Vector3(.123,.056,.37),OAK[0])
			j.box(window,Vector3(.13,.58,.051),OAK[0])
			j.box(window+Vector3.UP*1.13,Vector3(.13,.62,.126),RED)
		j.box(Vector3(s*1.83,4.2,4.9),Vector3(.17,.12,2.26),BRASS)
		j.box(Vector3(s*1.76,4.57,5.86),Vector3(.23,.72,.25),'ffc751')
		for y in [4.27,4.97]: j.box(Vector3(s*1.76,y,5.86),Vector3(.34,.12,.37),IRON)
	for i in 7:
		var window := Vector3(.46*(i-3),2.72,6.0)
		j.box(window,Vector3(.32,.61,.122),'ffbb49')
		j.box(window,Vector3(.34,.067,.17),OAK[0])
	j.box(Vector3(0,4.16,5.87),Vector3(3.66,.14,.145),BRASS)
	_boots(j,_station())
	_crew(j,Vector3(-1.13,1.45,-2.21),'813042')
	_crew(j,Vector3(1.14,1.45,-.57),'60345a')
	for i in 3: _barrel(j,Vector3(i*.59-.59,1.45,2.77))
	_black_sail(j)

func _black_sail(j:Joiner):
	var mast := Vector3(0,10.2,1.12)
	var fore := Vector3(0,7.02,-3.61)
	var turn := Basis(Vector3.UP,-1.03)
	for top in [mast,fore]:
		var foot := Vector3(0,1.43,top.z)
		j.line(foot,top+Vector3.UP*(2 if top==mast else .79),.28,OAK[0])
		for y in [.3,.71]: j.box(top+Vector3.UP*y,Vector3(.32,.13,.32),BRASS)
		for s in [-1,1]:
			var start := foot+Vector3(s*1.72,.65,.39)
			j.line(top,start,.066,ROPE)
			if top==mast:
				var end := start+Vector3.BACK*1.55
				j.line(top,end,.066,ROPE)
				for i in 13: j.line(start.lerp(top,i*.056),end.lerp(top,i*.056),.055,'876548')
	j.line(mast+Vector3.UP*1.18,fore+Vector3.UP*.73,.058,ROPE)
	j.line(fore+turn*Vector3(-2.28,0,0),Vector3(0,3.33,-7.18),.069,ROPE)
	j.line(mast,Vector3(0,4.16,5.87),.069,ROPE)
	j.box(mast,Vector3(8.45,.21,.21),OAK[2],turn)
	j.box(fore,Vector3(4.71,.17,.17),OAK[2],turn)
	for s in [-1,1]:
		var tip := mast+turn*Vector3(4.12*s,0,0)
		j.box(tip,Vector3(.2,.28,.28),BRASS,turn)
		j.line(tip,mast+Vector3.UP*.86,.058,ROPE)
		j.line(fore+turn*Vector3(2.28*s,0,0),fore+Vector3.UP*.78,.046,ROPE)
	for i in 9:
		var t := i/8.0
		var pos := fore+turn*Vector3(0,-.26-3.1*t,-.15-.33*sin(t*PI))
		j.box(pos,Vector3(4.39-.85*t,.401,.26),['852436','a72d38','29212c'][i%3],turn)
	const MARK := [
		'...............','....#######....','...#########...',
		'...##..#..##...','...##..#..##...','....###.###....',
		'.....#.#.#.....','..#.........#..','..###.....###..',
		'.....#####.....','..###.....###..','..#.........#..','...............']
	# Merge each contiguous run of cloth into one strip. Both faces carry the mark.
	for row in MARK.size():
		var t := row/12.0
		var w := lerpf(7.88,6.61,t)/15
		var start := 0
		for col in range(1,16):
			if col<15 and MARK[row][col]==MARK[row][start]: continue
			var ink:String = LINEN if MARK[row][start]=='#' else ['20202e','262536'][row%2]
			var p := Vector3((start+col-15)*.5*w,-.29-row*.462,-.158-.76*sin(t*PI))
			j.box(mast+turn*p,Vector3((col-start)*w,.47,.269),ink,turn)
			start = col
	for i in 15:
		var h:float = [.21,.42,.13,.27,.53][i%5]
		j.box(mast+turn*Vector3((i-7)*.437,-6.01-h*.5,-.156),Vector3(.438,h,.182),'251f2a',turn)
