extends RefCounted
## Worker-only grading of fresh terraces. Each parcel includes the eaves and
## three-wide walk. The old highway, guild street and city walls stay intact.
const B = Blocks.Id
const Grade = preload('res://scripts/town_grade.gd')
const SOIL = [B.GRASS,B.DIRT,B.STONE,B.SAND,B.SANDSTONE]
const RUIN = 'Derelict'

# Titles and residents describe permanent addresses, not the Nth surviving slot.
# Start at the edge of the last level block; grow outwards until the first
# gorge, river, reserved building or road. Never pave an unreachable island.
static func plan(town:Dictionary) -> Array:
	if not town.get('town',false) or not town.get('keep',false): return []
	if not town.has('center') or town.center.y>232: return []
	var rows := []
	var city:bool = town.get('city',false)
	var rim := 54 if city else 6
	var street := 0 if city else -34
	# The road can bend immediately beyond a city's causeway. Leave a
	# three-cell buffer past the central lane, including the rear eaves.
	var start := 6 if city else 29
	var east := [[2,'Larkspur Hall',''],[1,'Gilt Quill','Scrivener'],[0,'Old Dyehouse',RUIN]]
	var south := [[1,'Linden House',''],[2,'Silk Court','Mercer'],[0,'Potter’s Rest','']]
	var west := [[0,'Wren Cottage',''],[0,'Ashpit Row',RUIN],[1,'Webster House','Weaver']]
	var yard := [[0,'Tallow End','Chandler'],[0,'Moss Bank','Dyer'],[1,'Hearthstone','']]
	if city:
		east.append([2,'Rose Lantern','Goldsmith'])
		south.append([1,'Bookbinder’s','Binder'])
		west.append([0,'Ropewalk','Ropemaker'])
		yard.append([0,'Shuttered Mill',RUIN])
	for row in [[1,1,east],[1,-1,south],[-1,1,west],[-1,-1,yard]]:
		var cursor := start
		var plots := []
		for spec in row[2]:
			var r:int = spec[0]+3
			var half := r+1
			var x:int = (cursor+half)*row[0]
			var front:int = row[1]
			var z:int = street-rim*front
			plots.append({x=x,z=z,r=r,front=front,style=posmod(town.get('style',0)+x+z,3),size=spec[0],title=spec[1],tenant=spec[2],
				c=Vector3(x,0,z-front*r),door=Vector3(x,0,z)})
			cursor += half*2+1
		rows.append(plots)
	return rows

static func grade(rd:Dictionary,town:Dictionary,join_streets:=true) -> void:
	var spans:={}
	for row in plan(town):
		for lot in row:
			if not _grade_plot(rd,town.center,lot): break
			var side:=signi(lot.x)
			spans[side]=maxi(spans.get(side,0),absi(lot.x)+lot.r+1)
	if not join_streets:
		rd.old_spans=spans
	elif not town.get('city',false) and not spans.is_empty():
		join(rd,town.center,spans)

# The three-wide walks stop two cells short of the guild street centreline.
# Finish the shared five-wide strip only after both rows have accepted lots.
# Royal cities have different street axes; surveyed highways own their grade.
static func join(rd:Dictionary,center:Vector3i,spans:Dictionary,original:Dictionary={},reserved:Dictionary={}) -> void:
	var road:={}
	for route in rd.get('king_roads',[]):
		for p:Vector3 in route:
			var index:=(floori(p.x)&255)+256*(floori(p.z)&255)
			for dx in range(-1,2):
				for dz in range(-1,2): road[index+dx+256*dz]=true
	var site:={hm=rd.heightmap,blocks=rd.blocks}
	for side:int in spans:
		for dx in range(29,spans[side]+1):
			for lane in range(-2,3):
				var j:=center.x+dx*side+256*(center.z-34+lane)
				if road.has(j) or reserved.has(j): continue
				if not original.is_empty():
					var at:=j<<8
					if site.hm[j]!=original.heightmap[j] or site.blocks.slice(at,at+256)!=original.blocks.slice(at,at+256): continue
				var h:=Grade.ground(site,j)
				# A tuft can survive under a canopy; ground stops at the tuft.
				if Blocks.is_plant(site.blocks[(j<<8)+h]): h-=1
				var id:int=site.blocks[(j<<8)+h]
				if absi(h-center.y)>10 or (id!=B.GRAVEL and id not in SOIL): continue
				if not original.is_empty() or rd.has('old_spans'): rd.terrace_changed=true
				Grade.shape(site,j,center.y,B.ASHLAR if absi(lane)==2 else B.GRAVEL)

static func _grade_plot(rd:Dictionary,center:Vector3i,lot:Dictionary) -> bool:
	var level := center.y
	var site := {hm=rd.heightmap,blocks=rd.blocks}
	var cells := {}
	var blooms := []
	for dx in range(-lot.r-1,lot.r+2):
		for d in range(-3,2*lot.r+2):
			var j:int = center.x+lot.x+dx+256*(center.z+lot.z-d*lot.front)
			var old := Grade.ground(site,j)
			if Blocks.is_plant(site.blocks[(j<<8)+old]): old -= 1
			if absi(old-level)>10 or site.blocks[(j<<8)+old] not in SOIL: return false
			var blossom:int = site.blocks[(j<<8)+old+1]
			if blossom in range(B.FLOWER_RED,B.FLOWER_ORANGE+1): blooms.append(blossom)
			var floor_id := B.GRASS
			if d<0: floor_id = B.COBBLESTONE if lot.x<0 or d!=-2 else B.ASHLAR
			elif absi(dx)<=lot.r and d<=2*lot.r: floor_id = B.PLANKS
			cells[j] = [old,floor_id]
	for j:int in cells:
		var at:=j<<8
		for y in range(level+1,site.hm[j]+2): site.blocks[at+y] = B.AIR
		for y in range(mini(level-1,cells[j][0]),level): site.blocks[at+y] = B.COBBLESTONE
		site.blocks[at+level] = cells[j][1]
		site.hm[j] = level
		# Replant displaced wildflowers in the narrow gardens under the
		# eaves instead of silently deleting each street’s meadow.
		if cells[j][1]==B.GRASS and not blooms.is_empty():
			site.blocks[at+level+1] = blooms.pop_back()
	# Native walls and landings: resume, light, line of sight, placement,
	# projectile cover and the resident grid see what the player walks on.
	var r:int = lot.r
	for dx in range(-r,r+1):
		for dz in range(-r,r+1):
			var j:int = center.x+lot.x+dx+256*(center.z+lot.z+(dz-r)*lot.front)
			for y in range(1,4*(lot.size+1)+1):
				var id := block(lot,dx,y,dz)
				if id==B.AIR: continue
				site.blocks[(j<<8)+level+y] = id
				site.hm[j] = level+y
	return true

# House-local +Z faces the street. The stairwell has two lanes and remains
# open, including over the lower flight when another storey is stacked on it.
static func block(lot:Dictionary,x:int,y:int,z:int) -> int:
	var r:int = lot.r
	var a:=absi(x)
	var b:=absi(z)
	if a>r or b>r: return B.AIR
	if y==0: return B.PLANKS
	if y>4*(lot.size+1): return B.AIR
	if a<r and b<r:
		if lot.size>0 and x>=r-2:
			# Shift the upper run forward one cell. Otherwise the underside of
			# its first stringer lies in the lower capsule's +.55 step sweep.
			if lot.size==2 and z>=-1 and z<=2 and y>=4:
				return B.HEWN_OAK if y==6-z else B.AIR
			if z>=-2 and z<=1 and y<=4:
				return B.HEWN_OAK if y==1-z else B.AIR
		return B.PLANKS if y%4==0 and y<=4*lot.size else B.AIR
	if z==r and x==0 and y<=2: return B.AIR
	if lot.tenant==RUIN:
		if x==0 and z==r: return B.AIR
		if y>1+posmod(x*11+z*5,4): return B.AIR
		if (b==r and a==r-1) or (a==r and b==1): return B.AIR if y>1 else B.COBBLESTONE
	var rich:bool = lot.x>0
	if a==r and b==r: return B.ASHLAR if rich else B.HEWN_OAK
	if y%4==0: return B.HEWN_OAK
	if y%4==2 and ((b==r and a==r-1) or (a==r and b==1)):
		return B.GLASS
	if y%4==2 and rich and r>3 and b==r and x==0 and y>4: return B.GLASS
	if (a==1 and b==r) or (a==r and b==r-1): return B.HEWN_OAK
	if not rich: return B.COBBLESTONE if y==1 else B.LOG_WALL
	if y<4: return B.ASHLAR if y==1 else B.STONE_BRICKS
	return B.TIMBER_FRAME if y%4==3 or (lot.style==1 and a==2) else B.LIMEWASH
