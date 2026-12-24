extends RefCounted
## Survey the resident voxel payload, not a reconstruction from its seed. Two
## breadth-first sweeps per pocket find long winding passages with a level floor.
const S=preload('res://scripts/writ_sites.gd')
const B=Blocks.Id
const DELTAS=[1,256,-1,-256]
const MAX_STEPS=84
const MIN_STEPS=34

static func point(a) -> bool:
	if not a is Array or a.size()!=3: return false
	for n in a:
		if not (n is float or n is int) or not is_finite(n) or absf(n)>8000000: return false
	return a[1]>=2 and a[1]<WorldGen.REGION_HEIGHT-2 and a[1]==floorf(a[1])

static func pair(route) -> bool:
	if not route is Array or route.size()!=2 or not point(route[0]) or not point(route[1]): return false
	var top:=S.pos(route[0])
	var bottom:=S.pos(route[1])
	var gap:Vector3=(top-bottom).abs()
	return top.y>=bottom.y+18 and gap.x+gap.z<=12 and S.region(top)==S.region(bottom)

static func compatible(live,top:Vector3,bottom:Vector3) -> bool:
	var saved=live.state.get('bell_links')
	if not saved is Dictionary: return true
	for route in saved.values():
		if not pair(route): continue
		var a:=S.pos(route[0])
		var b:=S.pos(route[1])
		if top==a and bottom==b: continue
		if top.distance_squared_to(a)<25 or bottom.distance_squared_to(b)<25: return false
	return true

static func floor_cell(data:PackedByteArray,i:int,y:int) -> bool:
	var k:=(i<<8)+y
	return data[k]==B.AIR and data[k+1]==B.AIR and data[k+2]==B.AIR and data[k-1]==B.STONE

static func sweep(data:PackedByteArray,start:int,y:int,exclude:Rect2i,seen:Dictionary) -> Array:
	var queue:=[start]
	var parent:={start:-1}
	var cursor:=0
	while cursor<queue.size() and cursor<900:
		var i:int=queue[cursor]
		cursor+=1
		seen[i]=true
		for d:int in DELTAS:
			var j:=i+d
			if parent.has(j): continue
			var x:=j&255
			var z:=j>>8
			if x<4 or x>251 or z<4 or z>251 or exclude.has_point(Vector2i(x,z)): continue
			if not floor_cell(data,j,y): continue
			parent[j]=i
			queue.append(j)
	var route:=[]
	var tail:int=queue.back()
	while tail!=-1:
		route.append(tail)
		tail=parent[tail]
	return route

static func above(live,q:Dictionary,p:Vector3) -> Vector3:
	# Keep the pair within a few columns so both ends can have collision.
	for radius in [0,2,4,6,8,10,12]:
		for side in [Vector3.RIGHT,Vector3.LEFT,Vector3.BACK,Vector3.FORWARD]:
			var at:Vector3=p+side*radius
			if S.region(at)!=S.region(p): continue
			at.y=live.ground(floori(at.x),floori(at.z))
			if at.y<p.y+18 or at.distance_to(S.pos(q.origin))<40: continue
			if not compatible(live,at,p): continue
			if not S.available(live,at,q.id,true) or not S.diggable(live,at): continue
			var open:=true
			for offset in [Vector3.RIGHT,Vector3.LEFT,Vector3.BACK,Vector3.FORWARD]:
				if not S.free_space(live,at+offset):
					open=false
					break
			if open: return at
	return Vector3.INF

static func assign(live,q:Dictionary) -> Array:
	var cell:=S.region(S.pos(q.origin))
	var route:=survey(live,q,cell)
	# A village rescue must stay local. A royal writ may use an adjoining
	# surveyed region if there is no intact passage under the castle.
	if route.is_empty() and q.get('kind') in ['toll','witness']:
		for side in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var neighbour:Vector2i=cell+side
			if not live.vaults.plans.has(neighbour): continue
			route=survey(live,q,neighbour)
			if not route.is_empty(): break
	return route

static func survey(live,q:Dictionary,cell:Vector2i) -> Array:
	var rd=live.world.regions.get(cell)
	if not rd is Dictionary or not rd.has('blocks') or rd.blocks.size()!=65536*WorldGen.REGION_HEIGHT: return []
	if not rd.has('heightmap') or rd.heightmap.size()!=65536: return []
	if rd.get('sites53',false) and not live.vaults.plans.has(cell): return []
	var base:=Vector3(cell.x*256+.5,0,cell.y*256+.5)
	var plan:Dictionary=live.vaults.plans.get(cell,{})
	var exclude:=Rect2i()
	if not plan.is_empty(): exclude=Rect2i(plan.entry.x-36,plan.entry.z-20,73,plan.boss.z-plan.entry.z+33)
	var data:PackedByteArray=rd.blocks
	var roll:=hash([live.gen._seed,q.id,cell])
	var best:=[]
	var trail:=[]
	var occupied:=[]
	# Do not send the prisoner down a passage the player already used.
	var used:=[]
	if q.get('kind')=='witness' and live.state.get('bell_links') is Dictionary:
		for link in live.state.bell_links.values():
			if pair(link): used.append(S.pos(link[1]))
	for job in live.state.get('writs',{}).values():
		if job is Dictionary and job.get('field')=='hollow' and job.get('id')!=q.id and pair(job.get('route')):
			var bell:=S.pos(job.route[1])
			if S.region(bell)==cell: occupied.append(bell.y)
	for level in 12:
		var y:=18+4*posmod(roll+level*5,12)
		if occupied.any(func(other): return absf(other-y)<10): continue
		var seen:={}
		for sample in 4096:
			var n:=posmod(roll+sample*683,4096)
			var i:=((n&63)*4+2)+(((n>>6)*4+2)<<8)
			if seen.has(i) or not floor_cell(data,i,y) or exclude.has_point(Vector2i(i&255,i>>8)): continue
			var half:=sweep(data,i,y,exclude,seen)
			if half.size()<MIN_STEPS/2: continue
			var path:=sweep(data,half.front(),y,exclude,seen)
			if path.size()<MIN_STEPS or path.size()<=trail.size(): continue
			if path.size()>MAX_STEPS: path.resize(MAX_STEPS)
			var steps:=[]
			for j:int in path:
				var p:=base+Vector3(j&255,y,j>>8)
				if rd.heightmap[j]<y+10 or not S.free_space(live,p,.31): break
				steps.append(S.pack(p))
			if steps.size()<MIN_STEPS or steps.size()<=trail.size(): continue
			if used.any(func(bell): return steps.any(func(step): return S.pos(step).distance_squared_to(bell)<64)): continue
			for end in 2:
				if end: steps.reverse()
				var mouth:=S.pos(steps.front())
				if not S.available(live,mouth,q.id,true): continue
				var surface:=above(live,q,mouth)
				if surface==Vector3.INF: continue
				trail=steps
				best=[S.pack(surface),steps.front().duplicate()]
				break
			if trail.size()>=55: break
		if trail.size()>=55: break
	q.trail=trail
	return best
