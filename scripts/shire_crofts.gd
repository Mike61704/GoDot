extends RefCounted
## Same parcel recipe for the terrain worker and the streamed facade pass.
## The two axial roads and the crofter's walk at x=-3 are public easements.
const B=Blocks.Id
const V=preload('res://scripts/settlement_variety.gd')
const Stone=preload('res://scripts/stonework.gd')

static func pick(roll:int,parcel:int,part:int,n:int) -> int:
	return WorldGen._hash2(roll,parcel,part)%n

static func hamlet(site,village,plan:Dictionary):
	var roll:int=plan.district_seed
	var side:=shop_side(roll)
	if site: _lanes(site,roll,side)
	Stone.shop(site,village,side*7,plan.charter)
	# The east lane always ends at an open threshold. A west cottage can
	# instead pull back to create an apron or hug the edge of the square.
	var w:=2+pick(roll,1,0,2)
	var x:=7 if side<0 else -10+w+pick(roll,1,1,8-2*w)
	var north:=Vector2i(x,-7+pick(roll,1,2,2 if side<0 else 3))
	_cottage(site,village,roll,1,north,w,0)
	var green:=pick(roll,0,1,5)
	if green<3: Stone.yard(site,village,green)
	for bank in [-1,1]:
		if green<3 and (bank>0)==(green==Stone.BELLS): continue
		var i:int=3+bank
		w=2+pick(roll,i,0,2)
		var edge:=4 if bank<0 else 3
		x=bank*(edge+w+pick(roll,i,1,11-edge-2*w))
		var center:=Vector2i(x,6+pick(roll,i,2,2))
		if green==4 and bank==side:
			_arcade(site,village,center,w,plan.charter)
		else: _cottage(site,village,roll,i,center,w,0)

# Roads meet the four graded exits squarely. Inside, a lane can swing into
# the green, broaden into a trading court or run through a covered gate.
static func _lanes(site,roll:int,side:int):
	var hub:=pick(roll,8,0,4)
	for d in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
		var edge:=Vector2i(-d.y,d.x)
		var length:=11 if d.x else 10
		var bend:=pick(roll,d.x,d.y+30,3)-1
		var start:=3+pick(roll,d.x,d.y+32,3)
		for k in range(2,length):
			var center:=bend if k>=start and k<length-1 else 0
			for j in range(-2,3):
				var at:Vector2i=d*k+edge*j
				var tile:=B.GRAVEL if absi(j-center)<=1 else B.GRASS
				if hub==1 and k<=4 and absi(j)<=2: tile=B.COBBLESTONE
				if hub==2 and k<=6 and d.x==side: tile=B.ASHLAR
				if hub==3 and k<=6 and not d.x: tile=B.PLANKS if absi(j)==1 else B.GRAVEL
				site.put(at.x,0,at.y,tile)
	if hub==3 or hub==1:
		var bank:=-1 if hub==3 else 1
		for z in range(5,10):
			# Keep both possible south arcade spurs (z=6 and z=7) between bents.
			var bent:=z==8 or z==(5 if bank>0 else 6)
			for x in range(-2,3):
				if absi(x)==2 and bent:
					for y in range(1,5): site.put(x,y,z*bank,B.HEWN_OAK)
				site.put(x,6-absi(x),z*bank,B.OAK_SHINGLES)
				if bent: site.put(x,4,z*bank,B.TIMBER_FRAME)

static func shop_side(roll:int) -> int:
	return 1 if pick(roll,0,0,2) else -1

static func fringe(site,village,plan:Dictionary):
	var roll:int=plan.district_seed
	# The west gate opens onto a small market, a cloth loft or a brewhouse.
	var w:=2+pick(roll,5,0,2)
	# Keep the roof inside the graded strip x=-36..-28, west of Hazel Lodge.
	var c:=Vector2i(-35+w+pick(roll,5,1,7-2*w),6+pick(roll,5,2,5))
	if pick(roll,5,3,3)==0: _arcade(site,village,c,w,plan.charter)
	else: _cottage(site,village,roll,5,c,w,0)
	# Leave a full eaves gap at the south guard tower and preserve the
	# children's loop. Pave from z=19, never through the resident quarter.
	for i in [6,7]:
		w=2+pick(roll,i,0,2)
		var shift:=pick(roll,i,1,4-w)
		var x:int=-24+w+shift if i==6 else -12+shift
		c=Vector2i(x,24+pick(roll,i,2,2))
		_cottage(site,village,roll,i,c,w,19)

static func _cottage(site,village,roll:int,i:int,c:Vector2i,w:int,road:int):
	var front:=-signi(c.y)
	var pitch:=pick(roll,i,4,3)
	var height:=3+pick(roll,i,5,2)
	var offset:=pick(roll,i,6,2)*2-1
	if site:
		var wall:int=V.WALLS[pick(roll,i,7,V.WALLS.size())]
		var tile:int=V.ROOFS[pick(roll,i,8,V.ROOFS.size())]
		V.croft(site,c,w,wall,pitch==0,pitch==1,pick(roll,i,9,3)!=0,height,road,tile,offset)
		if i>=5:
			for dx in range(-w,w+1):
				if dx: site.put(c.x+dx,1,c.y-3,[B.FLOWER_YELLOW,B.FLOWER_ORANGE,B.FLOWER_RED][pick(roll,i,10+dx,3)])
		return
	var p:=Vector3(c.x,0,c.y)
	var yaw:=0.0 if front>0 else PI
	var bed:=offset*(w-1.06)
	village.prop(516,p+Vector3(bed,0,0),yaw)
	village.prop([521,522,517][pick(roll,i,14,3)],p+Vector3(-bed,0,-front),yaw)
	if w==3: village.prop(535,p+Vector3(-offset*1.55,0,front*.85),yaw)
	if i<5: village.prop(519,p+Vector3(1.5*offset,0,3*front),yaw)

static func _arcade(site,village,c:Vector2i,w:int,kind:int):
	if site:
		V.pavilion(site,c,w,2,V.ROOFS[kind])
		for z in range(2,c.y-2): site.put(c.x,0,z,B.COBBLESTONE)
		if absi(c.x)<=11:
			for x in range(2,absi(c.x)-w): site.put(x*signi(c.x),0,c.y,B.GRAVEL)
		return
	var p:=Vector3(c.x,0,c.y)
	for side in [-1,1]:
		village.prop([536,538,519][kind],p+Vector3(side*(w-1),0,1),PI*.5)
		village.prop([540,522,528][kind],p+Vector3(side*(w-1),0,-1))
