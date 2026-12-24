extends RefCounted
## A survey local to the square. Terrain and furnishings replay it separately;
## no mutable RNG or inference from a player's edited walls.
const V = preload('res://scripts/settlement_variety.gd')
const Stone = preload('res://scripts/stonework.gd')
const B = Blocks.Id
const SMITH = 2 # VillageHomes.ROOMS.blacksmith
var garden_lane:=-11
var well:Vector3
var markets:=[]
var lots := []
var shop := -23
var roll:int

static func applies(layout:Dictionary) -> bool:
	if not layout.has('district_seed') or not layout.get('town',false): return false
	return not layout.get('prototype',false) and not layout.get('city',false)

func pick(parcel:int,stream:int,n:int) -> int:
	return posmod(hash([roll,parcel,stream]),n)

func _init(layout:Dictionary):
	roll=layout.district_seed
	# Trade a northern frontage for a court. Displaced households move
	# across the road, into the green or the two narrow garden terraces.
	var court:=pick(0,0,4 if layout.keep else 5)
	var north:=[-15,-6,6,16]
	var south:=[-16]
	match court:
		1:
			shop=-6
			north=[-16-pick(0,1,3),6,16]
		2:
			shop=16
			north=[-17-pick(0,1,2),-6,7]
		3:
			shop=-17
			north=[-7,6,16]
		4:
			shop=6
			north=[-9-pick(0,1,3),15]
			south=[-17,6,16]
	if north.size()==3:
		if layout.keep or pick(0,2,2)==0: south=[-22,-14]
		else: south=[-16,6 if pick(0,3,2)==0 else 16]
	for x in north:
		var wide:=3
		if x<=-16 or absi(x)==7 or court==4: wide=4+pick(x,4,2)
		elif x==6: wide+=pick(x,4,2)
		# Leave room for the west delivery track and the mill leat.
		wide=mini(wide,mini(21+x,19-x))
		_lot(x,-1,wide,4+pick(x,5,6))
	if -22 in south: garden_lane=-18
	for x in south:
		# Keep a path past the gable to the children's green at x=-21.
		var wide:=3+pick(x,4,2) if x==-16 else 3
		var setback:=4+pick(x,5,2) if x==-22 else 5+pick(x,5,4 if x<0 else 5)
		_lot(x,1,wide,setback)
	# Keep the room indices stable for sleep and quests, not their compass
	# order. A smith on the garden side needs the fireback facing north.
	for i in range(lots.size()-1,0,-1):
		var j:=pick(i,14,i+1)
		var temp:Dictionary=lots[i]
		lots[i]=lots[j]
		lots[j]=temp
	for i in lots.size():
		lots[i].gallery=i!=SMITH and absi(lots[i].entry.y)>=7
	# One rear exchange beyond the charter workshop; a free town can
	# also grow an arcade, a bell court or a fountain across the south road.
	well=Vector3(-23,0,7) if shop==-23 else Vector3(-24,0,-10)
	if shop!=-23: _market(shop,-14)
	if not layout.keep:
		for x in [6,16]:
			if x not in south: _market(x,8+pick(x,11,5))

func _market(x:int,z:int):
	markets.append({c=Vector2i(x,z),kind=pick(x,12,4)})

func _lot(x:int,side:int,w:int,setback:int):
	var limit:=11 if x==-22 else (14 if x<0 and side>0 else 16)
	var max_depth:=mini(5,(limit-setback)>>1)
	var depth:=3+pick(x,6,max_depth-2)
	var c:=Vector2i(x,side*(setback+depth))
	lots.append({c=c,entry=Vector2i(x,side*setback),w=w,d=depth,h=4+pick(x,7,3),
		wall=V.WALLS[pick(x,8,3)],tile=V.ROOFS[pick(x,9,3)],pitch=pick(x,10,3)})

func dress(village):
	_exchange(null,village)
	for i in lots.size():
		var lot:Dictionary=lots[i]
		village.add_cottage(Vector3(lot.c.x,0,lot.c.y),i,i,lot.w,lot.d)
	# Keep the water carrier's stop and grain deliveries on the west track.
	village.prop(616,well,PI,true)
	village.prop(521,well+Vector3.BACK*1.6,0,true)
	village.prop(519,Vector3(-2.5,0,3),PI,true)
	if shop!=-23: village.prop(540,Vector3(-23,0,-6))
	var door:Vector3=village.doors[SMITH].point
	var f:=-signf(door.z)
	var yaw:=0.0 if f>0 else PI
	var side:=1 if int(door.x) in [-22,-14,6,7] else -1
	var hearth:=door+Vector3(2*side,0,1.4*f)
	village.prop(628,hearth,yaw,true)
	village.prop(532,hearth+Vector3.RIGHT*1.25*side,PI*.5)
	village.prop(630,door+Vector3(0,2.35,.76*f),yaw)
	village.lamp(hearth+Vector3(0,1.35,.75*f),3.4,5)
	village.light_street([Vector3(-24,0,2),Vector3(-10,0,2),Vector3(-2,0,-2),
		Vector3(10,0,-2),Vector3(19,0,-2),Vector3(25,0,2)])

func _exchange(site,village):
	for market in markets:
		var c:Vector2i=market.c
		var p:=Vector3(c.x,0,c.y)
		if site:
			for x in range(-3,4):
				for z in range(-3,4):
					var rim:=maxi(absi(x),absi(z))==3
					site.put(c.x+x,0,c.y+z,B.ASHLAR if rim else B.COBBLESTONE)
			match market.kind:
				0: V.belfry(site,c)
				1: V.pavilion(site,c,3,2,B.THATCH)
				2: V.pavilion(site,c,2,3 if c.y>0 else 2,B.BRICK)
		else:
			match market.kind:
				0:
					Stone.detail(village,'Vesper',p+Vector3.UP*7.04)
					village.prop(519,p+Vector3.BACK*1.7,PI,true)
				1:
					village.prop(535,p+Vector3.LEFT*1.6,0,true)
					village.prop(610,p+Vector3.RIGHT*1.4,PI,true)
				2:
					village.prop(622,p,PI*.5,true)
					village.prop(539,p+Vector3.LEFT*1.62,0,true)
				3:
					village.prop(620,p,0,true)
					for dx in [-2.4,2.4]: village.prop(519,p+Vector3.RIGHT*dx,PI*.5,true)

func _pave(site):
	# Return through a cut between parcels, never over the beds. Follow the
	# back of the longest house on each bank back to the guild road.
	for side in [-1,1]:
		var rear:=13
		var fronts:=[]
		if signi(shop)==side:
			fronts.append(Vector2i(absi(shop)-2,absi(shop)+2))
			if shop!=-23: rear=17
		for lot in lots:
			if lot.c.y>0 or signi(lot.c.x)!=side: continue
			rear=maxi(rear,-lot.c.y+lot.d+1)
			fronts.append(Vector2i(absi(lot.c.x)-lot.w,absi(lot.c.x)+lot.w))
		fronts.sort()
		for i in range(1,fronts.size()):
			var first:int=fronts[i-1].y+1
			var last:int=fronts[i].x-1
			var lane:=(first+last)>>1
			for z in range(2,rear+1):
				for x in range(maxi(first,lane-1),mini(last,lane+1)+1):
					site.put(x*side,0,-z,B.GRAVEL if x==lane else B.COBBLESTONE)
		for x in range(2,mini(20,fronts.back().y+1)+1): site.put(side*x,0,-rear,B.GRAVEL)
	for lot in lots:
		var e:Vector2i=lot.entry
		var span:=pick(e.x,13,3)
		if lot==lots[SMITH] or lot.gallery: span=2
		for k in range(2,absi(e.y)):
			var width:int=lot.w if span==2 or (span==1 and k<=3) else span
			for x in range(-width,width+1):
				site.put(e.x+x,0,k*signi(e.y),B.GRAVEL if not x else B.COBBLESTONE)
	# Turn the garden lane into a small green. Two of the play circuit's
	# corners sit just beyond the original grading at z=17.
	for x in range(-20,-10):
		for z in range(15,20):
			var rim:=z in [15,19] or x in [-20,-11]
			site.level(x,z,B.GRAVEL if rim else B.GRASS)
	for z in range(2,16): site.put(garden_lane,0,z,B.GRAVEL)
	for x in range(-25,-21):
		for k in range(2,absi(well.z)+3):
			var edge:=x in [-25,-22] or k==absi(well.z)+2
			site.put(x,0,k*signi(well.z),B.ASHLAR if edge else B.COBBLESTONE)
	for x in range(maxi(-25,shop-4),shop+5):
		for z in range(-10,-1):
			var trim:=absi(x-shop)==4 or z==-10 or z==-2
			site.put(x,0,z,B.ASHLAR if trim else B.COBBLESTONE)
	for market in markets:
		if market.c.y<0: continue
		for x in range(market.c.x-2,market.c.x+3):
			for z in range(2,market.c.y): site.put(x,0,z,B.GRAVEL)
		for x in range(2,21): site.put(x,0,market.c.y,B.GRAVEL)

# Reverse-pitch lean-to over a deep forecourt. Its solid timber piers
# leave an open aisle and stop short of the innkeeper and farm posts.
func _gallery(site,lot:Dictionary):
	var p:Vector2i=lot.entry
	var w:int=lot.w
	var f:=-signi(p.y)
	for x in range(-w,w+1):
		for k in range(1,4):
			var z:=p.y+f*k
			if k==2 and absi(x)==w-1:
				for y in range(1,4): site.put(p.x+x,y,z,B.ASHLAR if y==1 else B.HEWN_OAK)
			site.put(p.x+x,4,z,B.HEWN_OAK if k==2 else lot.tile)
			if k<3: site.put(p.x+x,5,z,lot.tile)

func build(site):
	_pave(site)
	_exchange(site,null)
	for lot in lots:
		var c:Vector2i=lot.c
		var w:int=lot.w
		var d:int=lot.d
		for x in range(-w,w+1):
			for z in range(-d,d+1):
				var at:=c+Vector2i(x,z)
				site.put(at.x,0,at.y,B.PLANKS)
				if absi(x)<w and absi(z)<d: continue
				for y in range(1,lot.h+1):
					if at==lot.entry and y<=2: continue
					var id:int=lot.wall
					if y==lot.h or (absi(x)==w and absi(z)==d): id=B.HEWN_OAK
					elif y==1: id=B.COBBLESTONE
					elif (y==2 or y==5) and (z==0 or absi(x)==w-1): id=B.GLASS
					elif y==4: id=B.TIMBER_FRAME
					site.put(at.x,y,at.y,id)
		V.roof(site,c,w,d,lot.h,lot.tile,lot.pitch==1,lot.pitch==2)
		if lot.gallery: _gallery(site,lot)
		# Carry the flue up the rear wall, clear of the windows.
		var top:int=lot.h+(w+3 if lot.pitch==0 else 4)
		for y in range(1,top+1): site.put(c.x+1,y,c.y+d*signi(c.y),B.BRICK)
