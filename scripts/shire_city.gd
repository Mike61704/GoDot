extends RefCounted
## One survey shared by the terrain worker, furnishing pass and station registry.
## All addresses are relative to the original market cross; +Z is the palace.
const B = Blocks.Id
const Keep = preload('res://scripts/shire_city_keep.gd')
const Streets = preload('res://scripts/settlement_variety.gd')
const Terraces = preload('res://scripts/crown_terraces.gd')
const House = preload('res://scripts/crown_house.gd')
const SIDES = [-1,1]
const TRADES = ['Mercer','Scrivener','Binder','Weaver','Goldsmith','Dyer','Chandler','Ropemaker']
const SIGNS = ['Spindle','Quill','Folio','Shuttle','Gilt Rose','Madder','Wax Bee','Flax']
var rng := RandomNumberGenerator.new()
var roads := {}
var canals := []
var houses := []
var workshops := []
var fields: Array[Vector2i] = []
var courts: Array[Vector2i] = []
var walkers := []
var guild: int
var keep: Keep

func _init(district_seed:int):
	keep = Keep.new(district_seed)
	rng.seed = district_seed
	guild = SIDES[rng.randi_range(0,1)]
	for s:int in SIDES:
		_inner(s)
		for end:int in SIDES: _suburb(s,end)

# Divide the run between trunk road and rear walk. Every parcel gets at least
# its eaves, doorstep and a through lane. Extra frontage goes to random rows.
func _cuts(count:int,deep:=-1) -> Array[int]:
	var cuts:Array[int] = [1]
	for i in count: cuts.append(1+(i+1)*10)
	if deep>=0:
		# A hall and a guildhouse take the place of smaller plots, not
		# extra storeys assigned to the same cottage foundation.
		for i in range(deep+1,count+1): cuts[i]+=4
		for i in range((deep+1)%count+1,count+1): cuts[i]+=2
	while cuts.back()<48:
		var row := rng.randi_range(1,count)
		for i in range(row,count+1): cuts[i]+=1
	return cuts

func _cross(side:int,z:int,start:int,end:int):
	for x in range(start,end+1): roads[Vector2i(side*x,z)] = B.GRAVEL

func _inner(s:int):
	var cuts := _cuts(4)
	# Keep the back edge of the last display clear of cottage steps.
	if cuts[2]<23:
		cuts[2]=23
		cuts[3]=maxi(cuts[3],33)
	var garden := rng.randi_range(0,3)
	var court := rng.randi_range(0,2)
	for z in range(-48,0):
		roads[Vector2i(10*s,z)] = B.GRAVEL
		if z>=-22:
			for x in range(3,10): roads[Vector2i(x*s,z)] = B.COBBLESTONE
	for row in 4:
		var near := cuts[row]
		var far := cuts[row+1]
		var canal := keep.order==Keep.LOCKS and s==guild
		var lane := 20 if canal else rng.randi_range(19,21)
		var z := -((near+far)>>1)
		_cross(s,-near,3 if row>=2 else 10,31)
		# The mill race splits this district into two towpaths. Each cross
		# street joins both banks with a level, three-wide timber bridge.
		for i in range(near,far):
			if canal:
				roads[Vector2i(s*19,-i)] = B.GRAVEL
				roads[Vector2i(s*21,-i)] = B.GRAVEL
				if i>2 and i<47: canals.append(Vector2i(s*lane,-i))
				if i>=3 and (i<=near+1 or i==far-1): roads[Vector2i(s*lane,-i)] = B.PLANKS
			else: roads[Vector2i(s*lane,-i)] = B.GRAVEL
		# A roof projects one block on each side. Opposing townhouses
		# cannot both use the central lane for their eaves.
		var inside := row!=court and not canal and far-near>=12 and lane>=20 and row<2
		var outside := row!=garden and not canal and far-near>=12 and lane<=20 and not inside
		if row>=2: _home(Vector2i(6*s,z),-near)
		if row==court:
			courts.append(Vector2i(15*s,z))
			# A public passage through the middle of each open hall, not a
			# fourth copy of the house grid. Keep the block ends porous.
			for dz in range(-3,4):
				_cross(s,z+dz,11,18 if canal else lane)
				for i in range(12,19): roads[Vector2i(s*i,z+dz)] = B.ASHLAR
			for step in range(near,far): roads[Vector2i(15*s,-step)] = B.GRAVEL
		else:
			var x := 16 if lane==21 and not inside else 15
			_home(Vector2i(s*x,z),-near,4 if inside else 3)
		if row==garden: fields.append(Vector2i(25*s,z))
		else:
			var x := 24 if lane==19 and not outside else 25
			_home(Vector2i(s*x,z),-near,4 if outside else 3)
	_cross(s,-48,3,31)
	walkers.append(Vector3(10*s,0,-cuts[1]))
	walkers.append(Vector3(31*s,0,-cuts[3]))

func _suburb(s:int,end:int):
	var count := rng.randi_range(3,4)
	var hall := rng.randi_range(0,count-1) if s!=end else -1
	var cuts := _cuts(count,hall)
	# The two seven-wide Crown infill lawns and their access strips are
	# reservations, not empty land that the new plan can build over.
	var limit := 42 if s==end else 48
	for row in cuts.size()-1:
		var near := cuts[row]*end
		var far := cuts[row+1]*end
		var r := 3
		if hall>=0 and row==hall: r = 5
		elif hall>=0 and row==(hall+1)%count: r = 4
		var x := rng.randi_range(35+r,limit-r)
		var mid := (near+far)>>1
		_home(Vector2i(s*x,mid),near,r)
		_cross(s,near,31,x+r+1 if row%2 and s!=end else limit)
		var bend := rng.randi_range(33,x-r-1)
		for i in range(near,far,end): roads[Vector2i(s*bend,i)] = B.GRAVEL
	_cross(s,48*end,31,49)
	if end>0: walkers.append(Vector3(33*s,0,cuts[2]))

func _home(c:Vector2i,street:int,r:=3):
	var f := -signi(c.y)
	if r==3:
		houses.append(c)
	else:
		var trade := posmod(rng.seed+workshops.size(),TRADES.size())
		var center := Vector3(c.x,0,c.y)
		workshops.append({x=c.x,c=center,r=r,size=r-3,front=f,door=center+Vector3.BACK*r*f,
			style=rng.randi_range(0,2),title=SIGNS[trade],tenant=TRADES[trade]})
	for z in range(c.y+f*(r+1),street,f):
		roads[Vector2i(c.x,z)] = B.GRAVEL

func build(site):
	for p:Vector2i in canals:
		site.put(p.x,-1,p.y,B.WATER)
		site.put(p.x,0,p.y,B.WATER)
	for p:Vector2i in roads: site.put(p.x,0,p.y,roads[p])
	for p:Vector2i in houses:
		site.house(p.x,p.y,0,false,true)
		site.put(p.x,3,p.y-3*signi(p.y),B.AIR)
		var edge := p.y-4*signi(p.y)
		for dx in [-3,-2,2,3]:
			if not roads.has(Vector2i(p.x+dx,edge)):
				site.put(p.x+dx,1,edge,B.FLOWER_RED+posmod(p.x+dx+p.y+keep.order,5))
	# Same stairs, tread colliders, work furniture and doors as the terraces,
	# but permanent trades, never registered as vacant houses for sale.
	for lot in workshops:
		for x in range(-lot.r,lot.r+1):
			for z in range(-lot.r,lot.r+1):
				for y in 4*(lot.size+1)+1:
					var id := Terraces.block(lot,x,y,z)
					if id!=B.AIR: site.put(lot.x+x,y,int(lot.c.z)+z*lot.front,id)
	for s:int in SIDES: _market(site,s)
	for p in courts:
		if signi(p.x)==guild:
			_exchange(site,p)
		elif keep.order==Keep.WOOL: Streets.pavilion(site,p,3,4,B.BRICK)
		elif keep.order==Keep.LOCKS: Streets.pavilion(site,p,3,3,B.OAK_SHINGLES)
		else: Streets.pavilion(site,p,3,2,B.THATCH)
	for p in fields:
		for x in range(-3,4):
			for z in range(-3,4): site.put(p.x+x,0,p.y+z,B.WATER if x==0 else B.DIRT)

# A raised granary with a working undercroft, a through cloth exchange,
# or a lantern steeple. Keep the board readable from the south crosswalk.
func _exchange(site,c:Vector2i):
	if keep.order==Keep.BELLS:
		Streets.belfry(site,c)
		for d in range(3):
			for x in range(-d,d+1):
				for z in range(-d,d+1):
					for y in [17-2*d,18-2*d]: site.put(c.x+x,y,c.y+z,B.STONE_BRICKS)
		return
	var mill := keep.order==Keep.LOCKS
	var width := 2 if mill else 3
	var height := 11 if mill else 6
	for x in range(-width,width+1):
		for z in range(-2,3):
			var edge := absi(x)==width or absi(z)==2
			var pier := absi(x)==width and absi(z)==2
			for y in range(1,height+1):
				var wall := B.TIMBER_FRAME if y%3==0 else B.LIMEWASH
				if y==4 or pier: wall=B.HEWN_OAK if y>1 else B.ASHLAR
				elif not edge or y<5: continue
				elif y in [5,8] and (absi(x)==1 or z==0): wall=B.GLASS
				site.put(c.x+x,y,c.y+z,wall)
	Streets.roof(site,c,width,2,height,B.OAK_SHINGLES if mill else B.BRICK,false,mill)

func staff(posts:Dictionary):
	posts.villager = walkers
	posts.farmer = []
	for p in fields: posts.farmer.append(Vector3(p.x,0,p.y+4))

func dress(v,roll:int):
	for p:Vector2i in houses:
		v.add_cottage(Vector3(p.x,0,p.y),posmod(hash(Vector3i(p.x,roll,p.y)),4))
	var trades := []
	for lot in workshops:
		House.dress(v,lot)
		var street:Vector3 = lot.door+Vector3.BACK*2*lot.front
		trades.append({id='city/trade/%d/%d'%[lot.x,lot.c.z],title=lot.tenant,
			route=[street,lot.c,street,street+Vector3.RIGHT*2]})
	v.set_meta('city_trades',trades)
	for p in courts:
		var at := Vector3(p.x,0,p.y)
		if signi(p.x)==guild:
			v.prop(619,at,0,true)
			match keep.order:
				Keep.BELLS: Keep.Stone.detail(v,'Vesper',at+Vector3.UP*6.5).scale = Vector3.ONE*.78
				Keep.LOCKS:
					var sails := Keep.Stone.detail(v,'Sails',at+Vector3(0,9,3.78))
					sails.rotation.z=.52
					for s in SIDES: v.prop(540,at+Vector3(1.4*s,0,-1.4),0,true)
				Keep.WOOL:
					for s in SIDES:
						v.prop(960,at+Vector3(2*s,0,-1),0,true)
						Keep.Stone.detail(v,'Sheaf',at+Vector3(2*s,2.96,2.54)).scale=Vector3.ONE*.54
			v.lamp(at+Vector3(0,2.5,1),3,5)
		else:
			var craft:Array = [[971,950],[535,534],[980,987]][keep.order]
			v.prop(craft[0],at+Vector3.RIGHT*1.5,0,true)
			v.prop(craft[1],at+Vector3.LEFT*1.5,0,true)
			v.prop([960,961,988][keep.order],at+Vector3.FORWARD,0,true)
			v.prop(524,at+Vector3(0,2.6,0))
			v.lamp(at+Vector3.UP*2.8,2,5)
	for s:int in SIDES: _trim(v,s)
	for p in fields:
		for x in [-3,-2,-1,1,2,3]:
			for z in range(-3,4): v.prop(1055+posmod(roll+x,10),Vector3(p.x+x,0,p.y+z))

# Counter anchors and hours are shared with CityMarket. The structures frame
# the stalls without entering a shop sign, stocking route or the cart lane.
func _market(site,s:int):
	var x := 9*s
	match keep.order:
		Keep.LOCKS:
			for z in range(-22,-2):
				var bay := posmod(z+22,6)
				var bottom := 1 if bay==0 else (5 if bay in [1,5] else 6)
				for y in range(bottom,8):
					site.put(x,y,z,B.ASHLAR if y in [1,4,6] else B.STONE_BRICKS)
				for i in range(5,9): site.put(s*i,6,z,B.ASHLAR if i==5 else B.SMOOTH_STONE)
				if bay==0:
					for i in [6,7,8]: site.put(s*i,5,z,B.HEWN_OAK)
					for y in range(1,6): site.put(s*5,y,z,B.ASHLAR if y in [1,5] else B.STONE_BRICKS)
		Keep.WOOL:
			for z in [-21,-12,-4]:
				for y in range(1,9): site.put(x,y,z,B.HEWN_OAK if y>1 else B.BRICK)
				for i in [6,7,8]: site.put(i*s,7,z,B.HEWN_OAK)
				site.put(8*s,6,z,B.HEWN_OAK)
		Keep.BELLS:
			# Four pollarded lindens in curbed flower beds.
			for z in [-15,-4]:
				for i in [-1,0,1]:
					site.put(x,0,z+i,B.GRASS)
					if i!=0: site.put(x,1,z+i,B.FLOWER_YELLOW)
				for y in range(1,6): site.put(x,y,z,B.LOG)
				for y in range(4,9):
					var radius := 2 if y in [5,6] else 1
					for i in range(-radius,radius+1):
						for j in range(-radius,radius+1):
							if absi(i)+absi(j)>radius+1 or (y<=5 and i==0 and j==0): continue
							site.put(x+i,y,z+j,B.LEAF)

func _trim(v,s:int):
	match keep.order:
		Keep.LOCKS:
			for z in [-22,-16,-10,-4]:
				v.prop(524,Vector3(4.38*s,2.8,z),-s*PI/2)
				v.lamp(Vector3(4*s,3.3,z),3,5)
		Keep.WOOL:
			for z in [-21,-12,-4]:
				var flag := Keep.Stone.detail(v,'Sheaf',Vector3(6*s,5.11,z-.54))
				flag.rotation.y=PI
				flag.scale=Vector3.ONE*.87
				v.prop(735,Vector3(7.3*s,4.2,z))
				v.lamp(Vector3(7*s,5.1,z),3,6)
		Keep.BELLS:
			for z in [-15,-4]: v.prop(1003,Vector3(8.4*s,0,z+.7))
