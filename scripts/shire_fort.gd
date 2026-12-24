extends RefCounted
## Compact castles only. Work outwards from the audience aisle at x=11;
## u is unsigned distance to either flank. z=9 crosses the entire bailey.
const B=Blocks.Id
const Stone=preload('res://scripts/stonework.gd')
enum { HALL, COURT, CHAPEL }
enum { MAP_ROOM, MESS, COOKHOUSE }
enum { DONJON, TWIN_GATE, DIAGONAL, TRIANGLE }

# district_seed already incorporates the world and signed cell. Keep the
# assignment independent of the town, the charter and the decoration pass.
static func layout(roll:int) -> Dictionary:
	var family:=(roll>>1)&3
	var stair:=1 if roll&8 else -1
	var watch:=(roll>>58)%3
	var wings:=[]
	for side:int in [-1,1]:
		var bits:=roll>>(8 if side<0 else 24)
		var guard:=side==stair
		var front:=family in [TWIN_GATE,TRIANGLE] or (family==DIAGONAL and guard)
		wings.append({
			'side':side, 'guard':guard, 'front':front,
			'watch':watch if guard else MESS, 'watch_door':8 if watch==MESS else 7,
			'width':9 if guard else (7 if family==DONJON else 7+bits%3),
			'depth':7+((bits>>3)&1), 'back':16+((bits>>4)&1),
			'height':9+((bits>>5)%5), 'pitch':(bits>>9)%3,
			'door':5+((bits>>11)&1), 'cut':1+((bits>>12)&1)})
	return {'wings':wings,'family':family,'stair':stair,'postern':not wings[1].front,
		'gate':(roll>>40)%3,'hall':(roll>>52)%3}

static func build(site,plan:Dictionary):
	var fort:=layout(plan.district_seed)
	for x in range(8,15):
		for z in range(4,17):
			site.put(x,0,z,B.GRAVEL if absi(x-11)<2 else B.COBBLESTONE)
		_merlons(site,x,16,6)
	_gate(site,plan.charter,fort.gate)
	_hall(site,plan.charter,fort.hall)
	for x in range(10,13):
		for z in [2,3]: site.put(x,0,z,B.GRAVEL)
	for wing in fort.wings:
		_flank(site,fort,wing)
	var lintel:=_secondary(fort)
	site.put(lintel.x,4,lintel.y,B.HEWN_OAK)

static func _secondary(fort:Dictionary) -> Vector2i:
	return Vector2i(17,4) if fort.postern else Vector2i(11-fort.wings[0].width,9)

# Three different depths and cross sections behind the free approach to
# the King. Leave the cross passage, two step sweeps and the Steward's
# lectern clear regardless of which charter was granted to the town.
static func _hall(site,kind:int,hall:int):
	var face:int=[8,13,10][hall]
	for x in range(8,15):
		var d:=absi(x-11)
		for z in range(8,17):
			var floor_id:=B.ASHLAR if z==9 or d==2 else B.COBBLESTONE
			if d<=1: floor_id=[B.PLANKS,B.BRICK,B.ASHLAR][kind]
			site.put(x,0,z,floor_id)
			if z<face:
				if hall==COURT and d==3 and z==8:
					for y in range(1,4): site.put(x,y,z,B.BRICK if y<3 else B.ASHLAR)
				continue
			var end:=z in [face,16]
			match hall:
				HALL:
					if d==3 and z not in [9,10]:
						for y in range(1,5):
							var id:=B.HEWN_OAK if end or z in [11,13,15] else B.TIMBER_FRAME
							if z in [12,14] and y in [2,3]: id=B.GLASS
							site.put(x,y,z,id)
					if end or z in [11,14]: site.put(x,5,z,B.HEWN_OAK)
					if end:
						for y in range(6,9-d): site.put(x,y,z,B.TIMBER_FRAME if d else B.HEWN_OAK)
					site.put(x,9-d,z,B.OAK_SHINGLES)
				COURT:
					if d==3 and end:
						for y in range(1,5): site.put(x,y,z,B.BRICK)
					site.put(x,5,z,B.ASHLAR)
					if end or d==3: _merlons(site,x,z,7,6)
				CHAPEL:
					if d==3:
						for y in range(1,7):
							var pane:=z in [11,12,14,15] and y in [3,4,5]
							site.put(x,y,z,B.GLASS if pane else B.ASHLAR)
					for y in range(10-d,12-d):
						site.put(x,y,z,B.GLASS if d==0 and z in [11,12,14,15] else B.STONE_BRICKS)
					if end or z==13:
						for y in range(8-d,10-d): site.put(x,y,z,B.ASHLAR)
					if z==16:
						for y in range(5,8-d): site.put(x,y,z,B.GLASS if d==1 else B.STONE_BRICKS)

# The wall, not just its trim, opens as a deep rectangular passage, a wide
# five-cell arch or a tall lancet. The half-block relief faces the square.
static func _gate(site,kind:int,form:int):
	var sill:=7 if form==2 else 6
	for dx in range(-3,4):
		var d:=absi(dx)
		var x:=11+dx
		var bottom:int=[[5,5,1,1],[6,5,4,1],[7,6,1,1]][form][d]
		for z in range(4,6 if form==0 else 5):
			# The counter stands at x=14 behind the eastern flag.
			if z==5 and d==3: continue
			for y in range(bottom,sill+1):
				site.put(x,y,z,B.ASHLAR if y in [1,bottom,sill] or d==2 else B.STONE_BRICKS)
		if d%2==0: site.put(x,sill,3,B.HEWN_OAK)
		for z in [3,4,5]:
			site.put(x,sill+1,z,B.ASHLAR)
			match kind:
				Stone.MALT:
					var peak:=sill+8-d
					for y in range(sill+2,peak):
						var beam:=d in [0,3] or y==sill+4
						var panel:=B.GLASS if y==sill+3 else B.TIMBER_FRAME
						site.put(x,y,z,B.HEWN_OAK if beam else panel)
					site.put(x,peak,z,B.OAK_SHINGLES)
					site.put(x,peak,2,B.OAK_SHINGLES)
				Stone.KILN:
					var top:=sill+(5 if d>=2 else 2)
					for y in range(sill+2,top+1):
						if y==sill+3 and d==2 and z!=4: continue
						site.put(x,y,z,B.BRICK if y!=top else B.ASHLAR)
					if (x+z)%2==0: site.put(x,top+1,z,B.BRICK)
				Stone.BELLS:
					if d>2: continue
					for y in range(sill+2,sill+7):
						if d==2 or y>=sill+5: site.put(x,y,z,B.ASHLAR if y%3 else B.STONE_BRICKS)
					for y in [sill+11-2*d,sill+12-2*d]: site.put(x,y,z,B.STONE_BRICKS)

static func dress(v,plan:Dictionary):
	var fort:=layout(plan.district_seed)
	var form:int=fort.gate
	var arch:=int([856,860,857][form])
	v.prop(arch,Vector3(11,0,3.54),PI).scale=Vector3(6.6 if form==1 else 4.7,4.75+form*.9,.94)
	if plan.charter==Stone.BELLS:
		Stone.detail(v,'Vesper',Vector3(11,10 if form==2 else 9,3.55))
	v.lamp(Vector3(11,3.85,3),2.8,6)
	# Give the minor entrance its own light under a timber lintel, above head height.
	var lintel:=_secondary(fort)
	var lantern:MeshInstance3D=v.prop(524,Vector3(lintel.x,3,lintel.y))
	lantern.position.y-=lantern.mesh.get_aabb().end.y
	v.lamp(lantern.position,1.8,4.25)
	# Live villages have a region reader; detached architecture previews do not.
	var world=v.get_parent().get('world') if v.get_parent() else null
	for u in [4,5]:
		for i in 4:
			var p:=Vector3(11+u*fort.stair,i,10+i)
			if world:
				var cell:=Vector3i((v.global_position+p).floor())
				var bed:=B.COBBLESTONE if i==0 else B.STONE_BRICKS
				if world.get_block_world(cell.x,cell.y-1,cell.z)!=bed: continue
				if world.get_block_world(cell.x,cell.y,cell.z+1)!=B.STONE_BRICKS: continue
				if world.get_block_world(cell.x,cell.y,cell.z)!=B.AIR: continue
			preload('res://scripts/house_kit.gd').half_step(v,p,PI)
	for w in fort.wings: _furnish(v,w)
	for side:int in [-1,1]:
		var x:=11+side*3
		match fort.hall:
			HALL:
				v.prop(524,Vector3(x,2.35,7.3))
				v.prop(934,Vector3(11+side*2,0,14),PI*.5)
			COURT:
				v.prop(530,Vector3(x,3,8))
				v.prop(630,Vector3(x,1.75,12.41),PI)
			CHAPEL:
				v.prop(869,Vector3(x,2.3,9.47),PI).scale=Vector3(1,3,1)
				v.prop(520,Vector3(11+side*2,0,14.94),PI)
				v.prop(528,Vector3(x,0,8))

# Provision the stair watch according to its role; the far wing hosts the mess.
# A full tile just inside each door is left open for a returning patrol.
static func _furnish(v,w:Dictionary):
	var side:int=w.side
	if w.front:
		var arms:=Vector3(11+side*(4+w.width)*.5,4.27,3.39)
		v.prop(526,arms,PI).scale=Vector3(1.6,1.8,1)
		v.prop(521,Vector3(11+5*side,0,5))
		v.prop(522,Vector3(11+(w.width-1)*side,0,5))
		if w.width==9: v.prop(1158,Vector3(11+6.5*side,0,5))
		v.prop(524,Vector3(11+w.door*side,2.3,4.74))
	var center:float=11+side*(7.5 if w.guard else (4+w.width)*.5)
	v.prop([1156,934,906][w.watch],Vector3(center,0,w.back-1.2),PI)
	v.prop(916 if w.watch==COOKHOUSE else 932,Vector3(center+.38*side,0,w.back-2.25))
	v.prop(524,Vector3(center,2.15,w.back-.72))
	v.lamp(Vector3(center,2.25,w.back-1.3),1.8,4.5)
	if w.guard: v.prop(530,Vector3(11+8*side,4,12))


static func _merlons(site,x:int,z:int,h:int,start:=1):
	for y in range(start,h+1):
		if y==h and (x+z)%2: continue
		site.put(x,y,z,B.ASHLAR if y in [1,h-1,h] else B.STONE_BRICKS)

static func _flank(site,fort:Dictionary,w:Dictionary):
	var outer:int=11+w.side*w.width
	var east:bool=w.side>0
	for u in range(4,w.width+1):
		var x:int=11+w.side*u
		for z in range(4,w.back+1):
			site.put(x,0,z,B.ASHLAR if z==9 else B.COBBLESTONE)
	# A recessed sally port off the west street, or a second street gate
	# beside the counter. The mill leat on the east is never an exit.
	var sally:bool=not east and not fort.postern
	var rear:=10 if w.watch==COOKHOUSE else 11
	for z in range(w.depth+1,rear):
		_merlons(site,outer,z,5,4 if sally and z in [9,10] else 1)
	if sally:
		for x in range(2,outer+1):
			for z in [9,10]: site.put(x,0,z,B.ASHLAR)
	if w.front:
		_room(site,w,4,4,w.depth,w.depth,w.door,w.height,w.pitch)
	else:
		# Turn the curtain back in steps instead of filling an empty corner
		# with a fourth tower. Keep solid backing for the gate sign at x=6.
		var turn:int=w.width if east else maxi(6,w.width-w.cut)
		for u in range(4,turn+1):
			var passage:=east and u==6
			_merlons(site,11+w.side*u,4,6,4 if passage else 1)
		if east:
			for z in range(2,10): site.put(17,0,z,B.ASHLAR)
		for u in range(turn,w.width):
			for z in [5+u-turn,6+u-turn]: _merlons(site,11+w.side*u,z,5)
		for z in range(5+w.width-turn,w.depth+1): _merlons(site,outer,z,5)
	if w.guard:
		_room(site,w,6,rear,w.back,rear,w.watch_door,4,0)
		if w.watch==COOKHOUSE:
			for y in range(4,9): site.put(11+w.side*8,y,w.back,B.ASHLAR if y==8 else B.BRICK)
		for u in [4,5]:
			var x:int=11+w.side*u
			for z in range(11,w.back+1):
				for y in range(1,mini(4,z-10)+1): site.put(x,y,z,B.STONE_BRICKS)
			_merlons(site,x,w.back,6,5)
	else:
		var hall:bool=fort.family==TWIN_GATE
		_room(site,w,4,11,w.back,11,w.door,5 if hall else w.height+2,1 if hall else w.pitch)

# The high galleries project one block over the street or the cross passage.
# Stone towers have a corbelled parapet; timber hoards and brick hoods have
# their own roof returns. The lowest bracket must clear the shop board.
static func _gallery(site,x:int,z:int,h:int,pitch:int,inset:int):
	if inset==0: site.put(x,h-1,z,B.HEWN_OAK if pitch==1 else B.ASHLAR)
	match pitch:
		0: _merlons(site,x,z,h+2,h)
		1:
			for y in range(h,h+inset+1): site.put(x,y,z,B.TIMBER_FRAME if inset else B.HEWN_OAK)
			site.put(x,h+inset+1,z,B.OAK_SHINGLES)
		2:
			site.put(x,h,z,B.BRICK)
			if inset==0: site.put(x,h+1,z,B.ASHLAR)

# A hollow shell around usable quarters. Doorways face the cross passage,
# not the river or market. Masonry courses carry either a walk or a truss.
static func _room(site,w:Dictionary,inner:int,first:int,last:int,entry:int,door:int,h:int,pitch:int):
	for u in range(inner,w.width+1):
		var x:int=11+w.side*u
		if h>=9: _gallery(site,x,first-1,h,pitch,mini(u-inner,w.width-u))
		for z in range(first,last+1):
			var edge:bool=u in [inner,w.width] or z in [first,last]
			var opening:bool=z==entry and (u==door or (inner==6 and w.watch==COOKHOUSE and u==8))
			var window:bool=(z in [first,last] and z!=entry and u==6 and u>inner) or (u==w.width and z==(first+last)/2)
			site.put(x,0,z,B.ASHLAR if edge else B.PLANKS)
			if edge:
				for y in range(4 if opening else 1,h+1):
					var id:=B.ASHLAR if y in [1,4,h] or (u in [inner,w.width] and z in [first,last]) else B.STONE_BRICKS
					if inner==6 and y<4:
						if w.watch==MESS: id=B.HEWN_OAK if z in [first,last] or y==1 else B.TIMBER_FRAME
						if w.watch==COOKHOUSE and (y==1 or z==last): id=B.BRICK
					if pitch==1 and h>=9 and y>=h-2:
						id=B.HEWN_OAK if y==h or u in [inner,w.width] else B.TIMBER_FRAME
					if pitch==2 and h>=9 and y in [5,h-2]: id=B.BRICK
					if window and y in [2,3,7,8] and y<h and (z!=4 or y>=7): id=B.GLASS
					site.put(x,y,z,id)
			else:
				for y in range(4,h,4): site.put(x,y,z,B.PLANKS)
				site.put(x,h,z,B.PLANKS)
			if pitch==0:
				var parapet:bool=z!=first # above the projecting gallery
				if h==4: parapet=u==w.width or z in [first,last] # beside the stair
				if edge and parapet:
					_merlons(site,x,z,h+2,h+1)
			else:
				var rise:int=mini(u-inner,w.width-u)
				if pitch==2: rise=2*mini(rise,mini(z-first,last-z))
				for y in range(h+1,h+rise+1):
					site.put(x,y,z,B.TIMBER_FRAME if pitch==1 else B.BRICK)
				site.put(x,h+rise+1,z,B.OAK_SHINGLES if pitch==1 else B.BRICK)
