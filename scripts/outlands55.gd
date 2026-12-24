extends RefCounted

const V = preload("res://scripts/settlement_variety.gd")
const B = Blocks.Id

# Roll separate streams: site selection already consumes parity and modulo five.
# Terrain and streamed fittings replay the same decisions without storing an RNG.
static func pick(roll:int,lot:int,choice:int,count:int) -> int:
	return posmod(hash(Vector3i(roll,lot,choice)),count)

const Stone=preload('res://scripts/stonework.gd')

static func hamlet(site,village,roll:int,charter:=-1):
	var yard := pick(roll,0,0,4) # 0/1: north/south working green, 2/3: third house
	if charter>=0: yard=0
	for i in 3:
		var side := -1 if i==0 else 1
		var front := -1 if i==2 else 1
		var w := 2+pick(roll,i,1,2)
		var c := Vector2i(side*(6+pick(roll,i,2,4-w)),-front*(6+pick(roll,i,3,2)))
		if i==2 and charter==Stone.BELLS:
			c=Vector2i(-7,6)
			w=2
		var height := 3+pick(roll,i,8,2)
		# Keep the original northwest thatch eave over the crofter approach.
		if i==0 and height==4: c.y = -7
		var p := Vector3(c.x,0,c.y)
		if i==yard+1:
			if charter>=0:
				Stone.shop(site,village,7,charter)
				continue
			var shed := pick(roll,i,4,3)
			if site:
				if shed==0: V.pavilion(site,c,2,2,B.THATCH)
				for z in range(2,absi(c.y)+1): site.put(c.x,0,-front*z,B.GRAVEL)
			else:
				village.prop([535,631,616][shed],p)
				village.prop(539,p+Vector3(3,0,-2*front))
			continue
		var pitch := pick(roll,i,5,2 if i==0 else 3)
		if site:
			V.croft(site,c,w,V.WALLS[pick(roll,i,6,3)],pitch==0,pitch==1,
				i==0 or pick(roll,i,7,3)==0,height)
		else:
			var bed_side := -1 if pick(roll,i,9,2)==0 else 1
			var yaw := 0.0 if front>0 else PI
			var workshop := yard>=2 and i==yard-1
			var fitting:int = [535,536][pick(roll,i,14,2)] if workshop else 516
			var offset := w-1.12 if workshop else w-1.0
			village.prop(fitting,p+Vector3(bed_side*offset,0,0),yaw+PI*.5 if workshop else yaw)
			village.prop([521,522,517][pick(roll,i,10,3)],p+Vector3(-bed_side*(w-1),0,-front),yaw)
			if w==3: village.prop(522 if workshop else 535,p+Vector3(-bed_side*1.65,0,.84*front),yaw)
			village.prop(519,p+Vector3(-1.5,0,3*front))
			village.prop(1002+pick(roll,i,11,9),p+Vector3(1.5,0,3*front))
	if charter>=0: return Stone.yard(site,village,charter)
	var ditch := -8+pick(roll,0,12,3)
	for x in range(-10,-4):
		for z in range(3,10):
			if site: site.put(x,0,z,B.WATER if x==ditch else B.DIRT)
			elif x!=ditch: village.prop(1075 if x==-10 and z==8 else 1055+pick(roll,x,13,10),Vector3(x,0,z))

# Leave the resident indices, guild street, mill and cross streets intact.
static func town(site,village,plan:Dictionary):
	var roll:int = plan.variety
	var streets=preload('res://scripts/shire_streets.gd')
	if streets.applies(plan):
		var district=streets.new(plan)
		if site: district.build(site)
		Stone.shop(site,village,district.shop,plan.charter)
	else:
		if site:
			for i in V.HOMES.size():
				V.resident(site,V.HOMES[i],pick(roll,i,20,3),pick(roll,i,21,3),pick(roll,i,22,3))
		for side in [-1,1]:
			var west := Vector2i(-23,side*(6+pick(roll,side,23,4)))
			var north := Vector2i(side*(6+pick(roll,side,24,10)),-15)
			var trade := pick(roll,side,25,4)
			var stall := pick(roll,side,26,4)
			if site:
				for z in range(2,absi(west.y)+1): site.put(-22,0,side*z,B.GRAVEL)
				for x in range(2,absi(north.x)+1): site.put(side*x,0,-13,B.GRAVEL)
				if plan.has('charter') and side<0: Stone.shop(site,null,-23,plan.charter)
				elif trade==0: V.belfry(site,west)
				elif trade==1: V.pavilion(site,west,1,3,B.BRICK)
				if stall<2: V.pavilion(site,north,2+pick(roll,side,27,3),2,V.ROOFS[stall])
			else:
				if plan.has('charter') and side<0: Stone.shop(null,village,-23,plan.charter)
				else: village.prop([620,535,1025,610][trade],Vector3(west.x,0,west.y))
				village.prop([536,535,622,610][stall],Vector3(north.x,0,north.y),PI*.5)
			if not plan.keep: commons(site,village,roll,side)
		if plan.has('charter'): Stone.lanes(site,village,plan.charter)
	if plan.keep:
		if not plan.has('district_seed'): keep(site,village,roll,plan.get('charter',-1))
	elif site:
		for x in range(10,13):
			for z in range(2,17): site.put(x,0,z,B.GRAVEL)

static func commons(site,village,roll:int,side:int):
	var c := Vector2i(11+5*side,8+pick(roll,side,28,5))
	var use := pick(roll,side,29,5)
	if site:
		for z in range(2,c.y): site.put(c.x,0,z,B.GRAVEL)
		if use<2:
			site.house(c.x,c.y,use,false)
			V.resident(site,c,pick(roll,side,30,3),pick(roll,side,31,3),pick(roll,side,32,3))
		elif use==2: V.belfry(site,c)
		elif use==3: V.pavilion(site,c,3,3,B.THATCH)
		else:
			for x in range(-2,3):
				for z in range(-3,4): site.put(c.x+x,0,c.y+z,B.COBBLESTONE)
	else:
		var p := Vector3(c.x,0,c.y)
		if use<2: village.add_cottage(p,pick(roll,side,33,5))
		else:
			village.prop([616,610,620][use-2],p)
			for dz in [-2,2]: village.prop(521,p+Vector3(1,0,dz))

# Hollow the four solid corner bastions into inward-facing guardrooms.
# Coordinates count from each outer corner toward the courtyard.
static func keep(site,village,roll:int,charter:=-1):
	for i in 4:
		var dx := 1 if i<2 else -1
		var dz := 1 if i%2==0 else -1
		var corner := Vector2i(11-8*dx,10-6*dz)
		var door := 1+pick(roll,i,40,2)
		var cap := pick(roll,i,41,3)
		var h := 8+pick(roll,i,42,6)
		if village:
			var p := Vector3(corner.x+dx,0,corner.y+dz*(3-door))
			village.prop([521,522,517][pick(roll,i,43,3)],p)
			continue
		for u in 4:
			for v in 4:
				var x := corner.x+dx*u
				var z := corner.y+dz*v
				var inside := u in [1,2] and v in [1,2]
				site.put(x,0,z,B.PLANKS if inside else B.ASHLAR)
				for y in range(1,maxi(h,11)+1):
					var id := B.ASHLAR if y>=h-2 or y==4 else B.STONE_BRICKS
					if y>h or (inside and y<4) or (u==3 and v==door and y<3): id = B.AIR
					elif y==h and (inside or (u+v)%2): id = B.AIR
					elif y in [2,6] and ((u==0 and v==door) or (v==0 and u==1)): id = B.GLASS
					site.put(x,y,z,id)
		if cap==0: continue
		for tier in 3:
			for u in range(tier-1,5-tier):
				for v in range(tier-1,5-tier):
					site.put(corner.x+dx*u,h+tier,corner.y+dz*v,V.ROOFS[cap])
	if site:
		for x in range(10,13):
			for z in range(2,16): site.put(x,0,z,B.GRAVEL)
		if charter<0 and pick(roll,0,44,2)==0: V.pavilion(site,Vector2i(11,13),2,2,B.OAK_SHINGLES)
	elif charter<0:
		village.prop(616,Vector3(11,0,13))

# Four independent precincts flank a continuous three-wide processional way.
static func ruin(site,roll:int):
	V.ruins_ground(site,roll)
	for i in 4:
		var side := 1 if i<2 else -1
		var back := 1 if i%2==0 else -1
		var c := Vector2i(side*(7+pick(roll,i,50,4)),back*(6+pick(roll,i,51,3)))
		var w := 3+pick(roll,i,52,3)
		var d := 2+pick(roll,i,53,2)
		var use := pick(roll,i,54,5)
		var h := 5+pick(roll,i,55,5)
		for u in range(-w,w+1):
			for v in range(-d,d+1):
				var x := c.x+u
				var z := c.y+v*back
				if absi(x)>14 and absi(z)>10: continue
				site.put(x,0,z,B.PLANKS if use==0 else B.COBBLESTONE)
				if absi(u)<w and absi(v)<d: continue
				if absi(u)<=1 and v==-d: continue
				match use:
					0: # Burnt hall and surviving hearth
						V.broken_wall(site,x,z,3,roll,B.TIMBER_FRAME)
						if u==1 and v==d:
							for y in range(1,h): site.put(x,y,z,B.BRICK)
					1: # Fort with one high corner
						V.broken_wall(site,x,z,h+u*side+v,roll,B.STONE_BRICKS)
					2: # Cloister arcade
						if absi(v)==d and (u+w)%2==0:
							V.broken_wall(site,x,z,h,roll,B.ASHLAR)
					3: # Chapel with a tall divided east window
						if v==d:
							for y in range(1,h+1):
								if absi(u)!=1 or y<=2 or y==h: site.put(x,y,z,B.ASHLAR)
						else: V.broken_wall(site,x,z,4+v,roll,B.BRICK)
					4: # Roofless court, breached on both axes
						if u!=0 and v!=0: V.broken_wall(site,x,z,4,roll,B.COBBLESTONE)
	for side in [-1,1]:
		if side<0 or pick(roll,side,56,2)==0:
			V.arch(site,side*(16+pick(roll,side,57,2)),3,4+pick(roll,side,58,5),B.ASHLAR)
