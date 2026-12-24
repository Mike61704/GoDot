extends 'res://tests/settlement_variety.gd'

# Read doorways out of the actual planked walls, not the planner's output.
func thresholds(s) -> Array:
	var result:=[]
	for x in range(-25,21):
		for f in [-1,1]:
			for k in range(4,11):
				var z:int=-k*f
				if block(s,x,0,z)!=B.PLANKS or block(s,x,1,z)!=B.AIR: continue
				if block(s,x,0,z+f)==B.PLANKS or block(s,x,0,z-3*f)!=B.PLANKS: continue
				if not Blocks.is_solid(block(s,x-1,1,z)) or not Blocks.is_solid(block(s,x+1,1,z)): continue
				if block(s,x,3,z)==B.AIR or block(s,x,0,z-5*f)!=B.PLANKS: continue
				result.append(Vector2i(x,z))
	return result

# Count the actual widths and depths independently of position or finish.
func footprints(s,entries:Array) -> Array:
	var sizes:=[]
	for e in entries:
		var radius:=0
		while block(s,e.x+radius+1,0,e.y)==B.PLANKS: radius+=1
		var depth:=0
		while block(s,e.x,0,e.y+depth*signi(e.y))==B.PLANKS: depth+=1
		check(radius in [3,4,5] and depth in [7,9,11],'House not enclosed at %s'%e)
		sizes.append(Vector2i(radius*2+1,depth))
	sizes.sort()
	return sizes

# Ignore roof shape, ground colour and house floors. Can the player walk
# on continuous paving from the crossroads to every front door and around
# at least one whole block back to Guild Street?
func reachable(paved:Dictionary,start:Vector2i) -> Dictionary:
	var seen:={start:true}
	var queue:=[start]
	while queue:
		var p:Vector2i=queue.pop_back()
		for step in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var q:Vector2i=p+step
			if not seen.has(q) and paved.has(q):
				seen[q]=true
				queue.append(q)
	return seen

func paving(s,entries:Array,shop:int,keep:bool) -> int:
	var paved:={}
	var backstreets:={}
	for x in range(-25,21):
		for z in range(-17,17):
			if keep and x>=2 and z>=2: continue
			if block(s,x,0,z) not in [B.GRAVEL,B.COBBLESTONE,B.ASHLAR,B.BRICK]: continue
			if block(s,x,1,z)!=B.AIR or block(s,x,2,z)!=B.AIR: continue
			paved[Vector2i(x,z)]=true
			# Cut the direct route; a return now requires a side street.
			if z<=-13 or (z<=-2 and absi(x)>1): backstreets[Vector2i(x,z)]=true
	var seen:=reachable(paved,Vector2i.ZERO)
	for p in entries:
		for k in range(2,absi(p.y)):
			check(seen.has(Vector2i(p.x,k*signi(p.y))),'Unpaved doorstep %s'%p)
	check(seen.has(Vector2i(shop,-4)),'No way to workshop')
	check(seen.has(Vector2i(-24,6 if shop==-23 else -8)),'Well has no paved approach')
	check(seen.has(Vector2i(-18,15)),'No garden lane past the terraces')
	var rear:=reachable(backstreets,Vector2i(0,-17))
	var loop:=false
	for p in rear:
		if p.y==-2 and absi(p.x)>=8: loop=true
	check(loop,'No rear lane to Guild Street')
	return hash(seen.keys())

# Stream the same rooms as gameplay. Static boxes must stay outside body
# paths even when the smithy, wells and booths change sides.
func fittings(s,ward):
	var village:=Homes.new()
	ward.dress(village)
	var paths:=[AABB(Vector3(ward.garden_lane-.32,.05,0),Vector3(.64,1.65,15))]
	for lot in ward.lots:
		var e:Vector2i=lot.entry
		paths.append(AABB(Vector3(e.x-.32,.05,minf(0,e.y)-.04),Vector3(.64,1.65,absi(e.y)+.08)))
	for p in preload('res://scripts/living_world.gd').POSTS:
		paths.append(AABB(Vector3(p.x-.31,.05,p.y-.31),Vector3(.62,1.65,.62)))
	for body in village.find_children('*','CollisionShape3D',true,false):
		var parent=body.get_parent().get_parent()
		if parent.mesh==Homes.Gear.model(500): continue
		var box:AABB=parent.transform*body.transform*AABB(-body.shape.size*.5,body.shape.size)
		for route in paths: check(not route.intersects(box),'Blocked approach %s at %s'%[route,box])
		for x in range(ceili(box.position.x-.49),floori(box.end.x+.49)+1):
			for z in range(ceili(box.position.z-.49),floori(box.end.z+.49)+1):
				for y in range(1,ceili(box.end.y-.01)+1):
					check(block(s,x,y,z)==B.AIR,'Furniture intersects %s at %s'%[Vector3i(x,y,z),parent.position])
	village.free()

const Streets=preload('res://scripts/shire_streets.gd')
var smith_banks:={}
var galleries:=0
var forms:Array
var walks:Array
var lanes:Array
var shops:Array

func reservation(ward,kind:int):
	var blank:=fixture()
	ward.build(blank)
	Streets.Stone.shop(blank,null,ward.shop,kind)
	for x in range(2,21):
		for z in range(2,18):
			check(block(blank,x,0,z)==B.AIR and blank.hm[CENTER.x+x+256*(CENTER.z+z)]==CENTER.y,'Castle encroachment')

func sample(layout:Dictionary,cell:Vector2i,value:int,group:int):
	var at:=cell*256+Vector2i(layout.center.x,layout.center.z)
	layout.center=CENTER
	var s=fixture()
	s.build(layout,s.blocks,s.hm)
	var entries:=thresholds(s)
	check(entries.size()==5,'Lost homes %s'%[entries])
	for entry in entries:
		for step in range(absi(entry.y)+5): clear(s,entry.x,signi(entry.y)*step)
	for x0 in range(-25,39): clear(s,x0,0)
	for z0 in range(-51,18): clear(s,0,z0)
	for z0 in range(-7,0): clear(s,-23,z0)
	# TownLife rotates three play circuits. Keep all their home and hiding
	# points open behind both the long house and the double garden terrace.
	for x0 in range(-19,-11):
		for z0 in range(15,20): clear(s,x0,z0)
	for z0 in range(12,17): clear(s,-21,z0)
	for p in preload('res://scripts/living_world.gd').POSTS: clear(s,p.x,p.y)
	for x0 in range(-10,-2):
		for z0 in range(4,14): check(block(s,x0,0,z0)==(B.WATER if x0%4==0 else B.DIRT),'Farm lost')
	for step in 10:
		for dz in [-1,0,1]: check(block(s,39+step,-step,dz)==B.COBBLESTONE,'Stair lost')
	if value==51708: print('SHIRE_SITE ',cell,' ',at,' keep=',group,' charter=',layout.charter,' ',entries)
	walks[group][entries]=true
	forms[group][footprints(s,entries)]=true
	var ward:=Streets.new(layout)
	fittings(s,ward)
	for lot in ward.lots:
		var rear:int=lot.c.y+lot.d*signi(lot.c.y)
		for edge in [-lot.w,lot.w]:
			check(block(s,lot.c.x+edge,-1,rear)==B.COBBLESTONE,'Unsupported house: %s'%lot.c)
	if layout.keep: reservation(ward,layout.charter)
	shops[group][ward.shop]=true
	var smith:Vector2i=ward.lots[Homes.ROOMS.blacksmith].entry
	smith_banks[Vector2i(signi(smith.x),signi(smith.y))]=true
	for p in entries:
		if block(s,p.x,4,p.y-2*signi(p.y))!=B.AIR: galleries+=1
	lanes[group][paving(s,entries,ward.shop,layout.keep)]=true

func run():
	for layout in [{town=true},{town=true,prototype=true,district_seed=0},{town=true,city=true,district_seed=7},{town=false,district_seed=3}]:
		check(not Streets.applies(layout),'Opted in outside the shires')
	for value in [51708,1337,83492]:
		var gen:=WorldGen.new()
		gen._setup(value)
		var count:=[0,0]
		forms=[{},{}]
		walks=[{},{}]
		lanes=[{},{}]
		shops=[{},{}]
		for r in range(1,66):
			for x in range(-r,r+1):
				for z in range(-r,r+1):
					if maxi(absi(x),absi(z))!=r: continue
					var layout:=Sites.plan(gen,x,z)
					if not layout.get('town',false) or layout.get('city',false) or not layout.has('district_seed'): continue
					var group:=int(layout.keep)
					if count[group]>=8: continue
					sample(layout,Vector2i(x,z),value,group)
					count[group]+=1
			if count==[8,8]: break
		for i in 2:
			print('SHIRE_WALKS ',value,' keep=',i,' ',walks[i].size(),'/',count[i],
				' footprints=',forms[i].size(),' lanes=',lanes[i].size(),' workshop x=',shops[i].keys())
			check(forms[i].size()>=4,'Same resident footprints')
			check(lanes[i].size()>=7 and shops[i].size()>=2,'Repeated lane or workshop')
			check(count[i]==8 and walks[i].size()>=7,'Same front doors from the public road')
	check(smith_banks.size()>=3,'Always the same smithy corner')
	check(galleries>=20,'No covered walks across the squares')
	if not errors: print('SHIRE_STREETS_OK galleries=',galleries,' smithy banks=',smith_banks.size())
	quit(int(errors>0))