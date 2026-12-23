extends RefCounted
## Terrain only: mounting an older region must not add props, clues or collision.
const B = Blocks.Id
enum { BREACH, SLALOM }

static func plan(p:Dictionary,rng:RandomNumberGenerator,stride:int) -> void:
	p.geometry_version = 2
	var candidates := []
	for a:Vector3i in p.rooms:
		for d in [Vector3i.RIGHT,Vector3i.BACK]:
			var b:Vector3i = a+d*stride
			if p.rooms.has(b) and not p.links.has([a,b]) and not p.links.has([b,a]):
				candidates.append([a,b])
	# Open loops through previously solid walls. Keep every original edge as
	# a level alternative, including the pressure plates and both seal routes.
	p.shortcuts = []
	for i in mini(candidates.size(),rng.randi_range(5,8)):
		var edge:Array = candidates.pop_at(rng.randi_range(0,candidates.size()-1))
		edge.append(BREACH if i%2==0 else SLALOM)
		p.shortcuts.append(edge)
	p.passages = []
	for link in p.links:
		var mid:Vector3i = (link[0]+link[1])/2
		# Pressure plates stay on broad, straight lanes with room to sidestep.
		p.passages.append(0 if p.traps.has(mid) else rng.randi_range(-1,2))
	p.chambers = []
	for room in p.rooms: p.chambers.append(rng.randi_range(0,3))

static func expand_rooms(p:Dictionary,air:Dictionary) -> void:
	# Preserve the four original corners for the wall webs and decay. Extend
	# opposing apses into long halls, transepts or a four-armed sanctuary.
	for i in p.get("chambers",[]).size():
		if i==0: continue
		var room:Vector3i = p.rooms[i]
		for d in [Vector3i.LEFT,Vector3i.RIGHT,Vector3i.BACK,Vector3i.FORWARD]:
			var axis := 1 if d.x else 2
			if not (p.chambers[i]&axis): continue
			for n in [3,4,5]:
				for w in range(-1,2):
					var v:Vector3i = room+d*n+Vector3i(d.z,0,d.x)*w
					air[v] = maxi(air.get(v,0),8-absi(w)-n/2)

static func passage(air:Dictionary,a:Vector3i,d:Vector3i,stride:int,kind:int) -> void:
	var side := Vector3i(d.z,0,d.x)
	for n in stride:
		var distance := absi(n-stride/2)
		var lo := -1
		var hi := 1
		var height := 3 if distance==0 else 4
		if kind==2 and distance<=2:
			# Barrel-vaulted gallery with a constriction at each end.
			lo = -2
			hi = 2
			height = 6
		elif absi(kind)==1 and distance<=2:
			# Turn behind a solid buttress, then return to the original axis.
			lo = 2 if distance<2 else 0
			hi = 3
		for w in range(lo,hi+1):
			var v := a+d*n+side*w*(-1 if kind==-1 else 1)
			if not air.has(v): air[v] = height-absi(w) if kind==2 and height==6 else height

static func open_crossings(p:Dictionary,air:Dictionary) -> void:
	for edge in p.get("shortcuts",[]):
		var mid:Vector3i = (edge[0]+edge[1])/2
		var d:Vector3i = (edge[1]-edge[0]).sign()
		var side := Vector3i(d.z,0,d.x)
		for n in range(-4,5):
			for w in range(-1,2):
				var v := mid+d*n+side*w
				air[v] = maxi(air.get(v,0),5)

static func _index(v:Vector3i) -> int:
	return v.y+(v.x<<8)+(v.z<<16)

static func intact(region:Dictionary,edge:Array) -> bool:
	var mid:Vector3i = (edge[0]+edge[1])/2
	var d:Vector3i = (edge[1]-edge[0]).sign()
	var blocks:PackedByteArray = region.blocks
	if edge[2]==SLALOM: return blocks[_index(mid)-1]==B.LIMEWASH
	return blocks[_index(mid)-1]==B.AIR and blocks[_index(mid-d)]==B.LIMEWASH and blocks[_index(mid+d*2)]==B.LIMEWASH

static func finish_crossings(p:Dictionary,blocks:PackedByteArray) -> void:
	for edge in p.get("shortcuts",[]):
		var mid:Vector3i = (edge[0]+edge[1])/2
		var d:Vector3i = (edge[1]-edge[0]).sign()
		var side := Vector3i(d.z,0,d.x)
		if edge[2]==SLALOM:
			# Opposed stone screens break sight lines. A pale paving stripe
			# turns into each one-wide doorway, visible from either end.
			for s in [-1,1]:
				for n in range(1,4):
					blocks[_index(mid+(d*n+side)*s)-1] = B.LIMEWASH
				for w in [0,1]:
					var wall := _index(mid+(d*2-side*w)*s)
					for y in 5: blocks[wall+y] = B.HEWN_OAK if y==3 else B.ASHLAR
			for w in range(-1,2): blocks[_index(mid+side*w)-1] = B.LIMEWASH
			continue
		# One-block climb onto either broken deck. White lips mark takeoff
		# and landing; the same pale stone marks the escape shelf below.
		for w in range(-1,2):
			for n in [-2,-1,2,3]:
				blocks[_index(mid+d*n+side*w)] = B.LIMEWASH if n in [-1,2] else B.PLANKS
			for n in [0,1]:
				var base := _index(mid+d*n+side*w)
				blocks[base-2] = B.STONE_BRICKS
				blocks[base-1] = B.LIMEWASH if w==1 else B.AIR
