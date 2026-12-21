extends RefCounted
## Preload as DeepVault. All positions are region-local foot cells except the
## buried marker. Gate opening: three across X, three tall, arena toward +Z.
const B = Blocks.Id
const Sites = preload("res://scripts/realm_sites.gd")
const Traversal = preload("res://scripts/vault_traversal.gd")
const GEOMETRY_VERSION := 3
const DEPTH := 18
const STRIDE := 12
const SIDE := 5

static func plan(gen, rx:int, rz:int, geometry_version:int = GEOMETRY_VERSION) -> Dictionary:
	var roll:int = gen._hash2(gen._seed+5381,rx,rz)
	if roll%4==0 and (rx!=0 or rz!=0): return {}
	var site:Dictionary = Sites.plan(gen,rx,rz,geometry_version)
	if site.get('city',false): return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = roll
	for attempt in 36:
		var x := 37 if rng.randi_range(0,1)==0 else 218
		var z := rng.randi_range(21,145)
		# Keep the entire underground wing clear of the existing site, including
		# the eastern crypt and the outlying buildings of the prototype town.
		if not site.is_empty():
			var c:Vector3i = site.center
			if x+31>=c.x-46 and x-31<=c.x+68 and z+101>=c.z-78 and z-16<=c.z+65: continue
		var wx := rx*256+x
		var wz := rz*256+z
		var h:int = gen.surface_height(wx,wz)
		if h<92 or h>228: continue
		var suitable := true
		for dx in [-8,0,8]:
			for dz in [-8,0,8]:
				if absi(gen.surface_height(wx+dx,wz+dz)-h)>3: suitable = false
		if not suitable: continue
		# No exposed ceiling over a river cut or a cliff on the far side.
		for dz in range(14,102,7):
			for dx in range(-28,29,7):
				if gen.surface_height(wx+dx,wz+dz)<h-8:
					suitable = false
					break
			if not suitable: break
		if not suitable: continue
		var entry := Vector3i(x,h+1,z)
		var start := entry+Vector3i(0,-DEPTH,24)
		# Independent profile roll keeps legacy streams and the tutorial wing intact.
		var profile:int=gen._hash2(gen._seed+552,rx,rz)
		var frontier:=rx!=0 or rz!=0
		var regional:=geometry_version>=3 and (frontier or profile%4 in [1,2])
		var rows:=3+profile%3 if regional else SIDE
		var boss := start+Vector3i(0,0,(rows-1)*STRIDE+18)
		var p := {"entry":entry,"marker":entry+Vector3i(0,-3,-1),"marker_id":B.TIMBER_FRAME,
			"boss":boss,"loot":boss+Vector3i(0,0,6),"gate":boss-Vector3i(0,0,11),
			"grade":clampi(gen.surface_height(wx,wz-15)-h,-5,5),
			"tier":clampi(maxi(absi(rx),absi(rz))+1,1,5),"style":rng.randi_range(0,3),
			"spawns":[],"traps":[],"switches":[],"rooms":[start],"links":[]}
		if regional:
			p.tier=1+(profile>>8)%(5 if frontier else 2)
			p.rows=rows
			p.trim=(profile>>16)%15
		_maze(p,rng)
		# Never advance the original stream before encounter positions are fixed.
		if geometry_version>=2: Traversal.plan(p,rng,STRIDE)
		if geometry_version>=3: p.geometry_version=geometry_version
		return p
	return {}


static func _maze(p:Dictionary,rng:RandomNumberGenerator) -> void:
	var start:Vector3i = p.rooms[0]
	var stack := [start]
	var leaves := []
	while not stack.is_empty():
		var a:Vector3i = stack.back()
		var choices := []
		for dir in [Vector3i.LEFT,Vector3i.RIGHT,Vector3i.BACK,Vector3i.FORWARD]:
			var b:Vector3i = a+dir*STRIDE
			if absi(b.x-start.x)<=2*STRIDE and b.z>=start.z and b.z<start.z+p.get('rows',SIDE)*STRIDE and not p.rooms.has(b):
				if p.has('trim') and absi(b.x-start.x)==2*STRIDE and b.z in [start.z,p.boss.z-18]:
					var bit:=int(b.x>start.x)+2*int(b.z>start.z)
					if p.trim & (1<<bit): continue
				choices.append(b)
		if choices.is_empty():
			if a==p.rooms.back(): leaves.append(a)
			stack.pop_back()
			continue
		var next:Vector3i = choices[rng.randi_range(0,choices.size()-1)]
		p.links.append([a,next])
		p.rooms.append(next)
		stack.append(next)
	# Prefer dead ends; even a single serpentine path gets two seal rooms.
	for room in leaves+p.rooms.slice(7):
		if not p.switches.has(room): p.switches.append(room)
		if p.switches.size()==2: break
	for i in range(2,p.rooms.size(),[4,3,3,2,2][p.tier-1] if p.has("rows") else 3):
		p.spawns.append(p.rooms[i]+Vector3i.RIGHT*2)
	for i in range(2,p.links.size(),8-p.tier if p.has("rows") else 5):
		var edge:Array = p.links[i]
		p.traps.append((edge[0]+edge[1])/2)


static func build(p:Dictionary,blocks:PackedByteArray,hm:PackedByteArray) -> void:
	if p.is_empty(): return
	var site := Sites.new()
	site.center = p.entry+Vector3i.DOWN
	site.blocks = blocks
	site.hm = hm
	_ruin(site,p.style)
	for n in range(10,16):
		var level := signi(p.grade)*mini(n-9,absi(p.grade))
		for x in range(-3,4):
			site.level(x,-n,B.GRAVEL)
			for y in range(-5,6):
				site.put(x,y,-n,B.AIR if y>level else B.GRAVEL)
	var air := {}
	for i in p.rooms.size():
		var room:Vector3i = p.rooms[i]
		var radius := 4 if p.switches.has(room) or i%4==0 else 3
		for x in range(-radius,radius+1):
			for z in range(-radius,radius+1):
				var edge := maxi(absi(x),absi(z))
				if edge==radius and absi(x)+absi(z)>=2*radius-i%2: continue
				if radius==4 and absi(x)==3 and absi(z)==3: continue
				air[room+Vector3i(x,0,z)] = 4+radius-edge
	Traversal.expand_rooms(p,air)
	for i in p.links.size():
		var link:Array = p.links[i]
		var a:Vector3i = link[0]
		Traversal.passage(air,a,(link[1]-a)/STRIDE,STRIDE,p.passages[i] if p.has("passages") else 0)
	Traversal.open_crossings(p,air)
	for z in range(-17,10):
		for x in range(-9,10):
			var v:Vector3i = p.boss+Vector3i(x,0,z)
			if z < -9:
				if absi(x)<=1: air[v] = 3 if z==-11 else 4
			elif absi(x)+absi(z)<=14 and not (absi(x)==6 and absi(z) in [3,6]):
				air[v] = mini(8,13-maxi(absi(x),absi(z)))
	# Line even the sides touching natural caves, then hollow the union. This
	# keeps every junction open while sealing possible paths around the gate.
	var shell := {}
	for v:Vector3i in air:
		for d in [Vector3i.LEFT,Vector3i.RIGHT,Vector3i.BACK,Vector3i.FORWARD]:
			var neighbour:Vector3i = v+d
			shell[neighbour] = maxi(shell.get(neighbour,0),air[v])
	for v:Vector3i in shell:
		var j := v.x+(v.z<<8)
		var base := (j<<8)+v.y
		var top:int = shell[v]
		var clearance:int = air.get(v,0)
		for y in range(-1,top+1):
			var stone := B.ASHLAR if y==0 or y==3 else B.STONE_BRICKS
			if y==-1:
				stone = B.COBBLESTONE if (v.x+v.z)%5==0 else B.SMOOTH_STONE
				if p.traps.has(v): stone = B.BRICK
				if p.switches.has(v) or v==p.gate: stone = B.OBSIDIAN
				if absi(v.distance_squared_to(p.boss)-25)<5: stone = B.OBSIDIAN
			blocks[base+y] = B.AIR if y>=0 and y<clearance else stone
		hm[j] = maxi(hm[j],v.y+top)
	Traversal.finish_crossings(p,blocks)
	for n in range(1,22):
		var level := -mini(DEPTH,n)
		for x in range(-2,3):
			for y in range(0,6):
				var id := B.STONE_BRICKS
				if absi(x)<2:
					if y==0: id = B.ASHLAR
					elif y<5 or n<=7: id = B.AIR
				site.put(x,level+y,n,id)
			if absi(x)<2 and n<=7:
				for y in range(level+6,1): site.put(x,y,n,B.AIR)
	var m:Vector3i = p.marker
	blocks[m.y+(m.x<<8)+(m.z<<16)] = p.marker_id


static func _ruin(site,style:int) -> void:
	for x in range(-8,9):
		for z in range(-9,10):
			if absi(x)+absi(z)>13: continue
			site.level(x,z,B.COBBLESTONE if absi(x)<3 else B.GRAVEL)
	# Broken arch with a blackened keystone.
	for x in range(-3,4):
		for y in range(1,7-absi(x)/2):
			if y<5 and absi(x)<3 and absi(x)+y<6: continue
			site.put(x,y,0,B.OBSIDIAN if x==0 else B.ASHLAR)
	# The retaining curbs keep the throat visible when approached from behind.
	for s in [-1,1]:
		for z in range(1,8):
			for y in range(1,3 if z%3==1 else 2): site.put(s*2,y,z,B.STONE_BRICKS)
		for z in [-6,-3,4]:
			var x:int = s*(5+posmod(z+s,2))
			for y in range(1,3+posmod(x+z,3)): site.put(x,y,z,B.COBBLESTONE)
			site.put(x-s,1,z,B.STONE_BRICKS)
	match style:
		0: # Drowned king: hollow eye sockets and broken teeth above the stair.
			for x in range(-5,6):
				var a := absi(x)
				for y in range(4,12-maxi(0,a-2)):
					if a>=4 and y<6: continue
					if a<2 and y==4: continue
					var hollow := (a in [2,3] and y in [7,8]) or (a==0 and y in [6,7])
					site.put(x,y,0,B.OBSIDIAN if hollow else B.ASHLAR)
					if not hollow: site.put(x,y,-1,B.LIMEWASH)
					if y==9 and a>0: site.put(x,y,-2,B.ASHLAR)
				if a in [1,3]: site.put(x,4,-1,B.ASHLAR)
		1: # Split belfry with one surviving spire and empty lancets.
			for s in [-1,1]:
				var top := 11 if s<0 else 6
				for dx in range(-2,3):
					for z in range(-2,3):
						var ring := maxi(absi(dx),absi(z))
						var x:int = s*5+dx
						if ring==2:
							for y in range(1,top+1):
								if (dx==0 or z==0) and y%5 in [2,3,4]: continue
								site.put(x,y,z,B.ASHLAR if y%5==0 else B.STONE_BRICKS)
						if s<0:
							for y in range(top+1,top+7-ring*2): site.put(x,y,z,B.OAK_SHINGLES)
		2: # Terraced burial mound, cut by a recessed processional tunnel.
			for x in range(-8,9):
				for z in range(-4,9):
					var ring := maxi(absi(x),absi(z-3))
					if absi(x)+absi(z)>13 or (absi(x)<3 and z<=7): continue
					var top := 9-ring
					for y in range(1,top+1): site.put(x,y,z,B.GRASS if y==top else B.STONE_BRICKS)
			for x in range(-2,3):
				for z in range(1,8):
					site.put(x,5,z,B.ASHLAR)
					site.put(x,6,z,B.GRASS)
		3: # Ribs curling over the approach, some snapped at the haunch.
			for z in [-6,-3,1,4,7]:
				for s in [-1,1]:
					var tip := 9 if posmod(z+s,4)!=0 else 5
					for y in range(1,tip):
						var x:int = s*(5-maxi(0,y-4))
						site.put(x,y,z,B.SMOOTH_STONE)
						if y>3: site.put(x+s,y,z,B.ASHLAR)


static func dress(parent:Node3D,p:Dictionary,region:Dictionary = {}) -> void:
	if p.is_empty(): return
	var stairs := StaticBody3D.new()
	parent.add_child(stairs)
	var e := Vector3(p.entry)+Vector3(.5,0,.5)
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color("55515a")
	for n in range(1,DEPTH+1):
		_tread(stairs,e+Vector3(0,-n+.25,n-.25),stone)
	for n in absi(p.grade):
		var s := signi(p.grade)
		_tread(stairs,e+Vector3(0,s*n+minf(s,0)+.25,-9.5-n+.25*s),stone)
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("382932")
	var warm := _glow(Color("ff8039"))
	var cold := _glow(Color("51e9df"))
	for side in [-1,1]:
		_lamp(parent,e+Vector3(side*2.35,1.9,-.76),metal,warm,0,Vector3(0,0,.36))
		for z in [-3,3]:
			_lamp(parent,Vector3(p.boss)+Vector3(.5+side*5.15,2.1,.5+z),metal,cold if z>0 else warm,0,Vector3(side*.45,0,0))
	for n in [5,12,18]:
		_lamp(parent,e+Vector3(1.2,2-n,n),metal,warm,0,Vector3(.4,0,0))
	for i in p.rooms.size():
		var r:Vector3i = p.rooms[i]
		var seal:bool = p.switches.has(r)
		if not seal and i%2==1: continue
		var offset := 2.25 if seal or i%4==0 else 1.95
		_lamp(parent,Vector3(r)+Vector3(.5+offset,1.95,.5+offset),metal,cold if seal else warm,4.1 if seal or i%4==0 else 3.1)
	for side in [-1,1]:
		_lamp(parent,Vector3(p.gate)+Vector3(.5+side*1.22,2.05,-.6),metal,cold,0,Vector3(side*.4,0,0))
	# Suspended above the swing of a raised bridge, never in the jump arc.
	for i in p.get("shortcuts",[]).size():
		var edge:Array = p.shortcuts[i]
		var mid:Vector3i = (edge[0]+edge[1])/2
		if not region.is_empty() and not Traversal.intact(region,edge): continue
		var lamp := _lamp(parent,Vector3(mid)+Vector3(.5,4.58,.5),metal,warm,.42)
		lamp.name = "Crossing%d"%i
		lamp.omni_range = 6.5
	var warning := _glow(Color("c62b14"))
	for trap in p.traps:
		var base := Vector3(trap)+Vector3(.5,.012,.5)
		_box(parent,base,Vector3(.92,.025,.92),metal)
		for n in [-1,0,1]: _box(parent,base+Vector3(n*.24,.02,0),Vector3(.07,.025,.65),warning)
	for seal in p.switches:
		var base := Vector3(seal)+Vector3(.5,0,.5)
		_box(parent,base+Vector3.UP*.12,Vector3(.95,.24,.95),stone)
		_box(parent,base+Vector3.UP*.49,Vector3(.54,.52,.54),metal)
		_box(parent,base+Vector3.UP*.8,Vector3(.71,.1,.71),cold)
		_box(parent,base+Vector3.UP*.92,Vector3(.8,.14,.8),stone)
	preload("res://scripts/vault_decay.gd").dress(parent,p)


static func _tread(body:StaticBody3D,pos:Vector3,mat:Material) -> void:
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3,.5,.5)
	collision.shape = shape
	collision.position = pos
	body.add_child(collision)
	_box(body,pos,shape.size,mat)


static func _glow(color:Color) -> StandardMaterial3D:
	var glass := StandardMaterial3D.new()
	glass.emission_enabled = true
	glass.emission = color
	glass.emission_energy_multiplier = 2.3
	glass.albedo_color = color
	return glass


static func _lamp(parent:Node3D,pos:Vector3,metal:Material,glass:StandardMaterial3D,chain:=0.0,bracket:=Vector3.ZERO) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = glass.emission
	light.light_energy = 2.2
	light.omni_range = 7.5
	light.omni_attenuation = .65
	light.distance_fade_enabled = true
	light.distance_fade_begin = 24
	light.distance_fade_length = 8
	parent.add_child(light)
	if chain>0:
		_box(light,Vector3.UP*chain*.5,Vector3(.065,chain,.065),metal)
	else:
		_box(light,Vector3.UP*.38+bracket*.5,bracket.abs()+Vector3.ONE*.09,metal)
	_box(light,Vector3.ZERO,Vector3(.22,.44,.22),glass)
	for y in [-.25,.25]:
		_box(light,Vector3(0,y,0),Vector3(.35,.09,.35),metal)
	_box(light,Vector3(0,.37,0),Vector3(.13,.18,.13),metal)
	return light


static func _box(parent:Node3D,pos:Vector3,size:Vector3,mat:Material) -> void:
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	instance.mesh = mesh
	instance.position = pos
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
