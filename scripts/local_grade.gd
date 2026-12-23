extends RefCounted

const B = Blocks.Id
const Grade = preload('res://scripts/town_grade.gd')
const Guild = preload('res://scripts/guild_street.gd')
const LIMIT = 24
# Borderlands levels the crofts through x=±11, z=±10. The town's east
# square road is the mill crossing into the crypt, not an exit.
const HAMLET = [Vector2i(0,-10), Vector2i(0,10), Vector2i(-11,0), Vector2i(11,0)]
const TOWN = [Vector2i(0,-51), Vector2i(0,17), Vector2i(-25,0),
	Vector2i(-28,Guild.ROAD), Vector2i(28,Guild.ROAD)]

static func exits(layout:Dictionary) -> Array:
	if not layout.get('expansion',false) or layout.get('prototype',false) or layout.get('city',false): return []
	if layout.get('hamlet',false): return HAMLET
	return TOWN if layout.get('town',false) else []

static func direction(p:Vector2i) -> Vector2i:
	return Vector2i(signi(p.x),0) if p.x else Vector2i(0,signi(p.y))

# Under tree crowns the heightmap can point above a tuft or flower.
static func ground(site,j:int) -> int:
	var y := Grade.ground(site,j)
	return y-1 if Blocks.is_plant(site.blocks[(j<<8)+y]) else y

static func soil(site,j:int) -> bool:
	if site.footprint.has(j): return false
	var h := ground(site,j)
	return site.blocks[(j<<8)+h] in [B.GRASS,B.DIRT,B.STONE,B.SAND,B.GRAVEL,B.SANDSTONE]

static func apply(site,layout:Dictionary) -> void:
	var origin:int = site.center.x+256*site.center.z
	for p:Vector2i in exits(layout):
		var d := direction(p)
		var start := origin+p.x+256*p.y
		var step := d.x+256*d.y
		var side := d.y-256*d.x
		var level:int = site.center.y
		if site.blocks[(start<<8)+level]!=B.GRAVEL: continue
		# Survey before cutting. Stop the whole width before water or a building.
		var heights := [level]
		for i in range(1,LIMIT+1):
			var j := start+i*step
			if not soil(site,j) or not soil(site,j-side) or not soil(site,j+side): break
			heights.append(ground(site,j))
		var h := level
		var previous := 0
		for i in range(1,heights.size()):
			var j := start+i*step
			# Land before reversing so two opposing stairs never share a low cell.
			var target:int = heights[mini(i+2,heights.size()-1)]
			var rise := signi(target-h)
			if i==1 or i==heights.size()-1 or rise==-previous: rise = 0
			h += rise
			previous = rise
			for col:int in [j-side,j,j+side]:
				Grade.shape(site,col,h,B.GRAVEL)
				site.blocks[(col<<8)+h-1] = B.COBBLESTONE
			for col:int in [j-2*side,j+2*side]:
				if not soil(site,col): continue
				var old := ground(site,col)
				var shoulder := clampi(old,h-1,h+1)
				if old!=shoulder: Grade.shape(site,col,shoulder,B.GRASS)
			if i>=12 and not rise and h==heights[i] and h==heights[mini(i+1,heights.size()-1)]: break

# Only fit a stair between two intact road cells. The cobble bed distinguishes
# a constructed road from natural gravel when replaying a streamed region.
static func road_height(world,x:int,z:int,last:int) -> int:
	for h:int in [last,last+1,last-1]:
		if world.get_block_world(x,h,z)!=B.GRAVEL or world.get_block_world(x,h-1,z)!=B.COBBLESTONE: continue
		for dy in [1,2,3]:
			if world.get_block_world(x,h+dy,z)!=B.AIR: return -1
		return h
	return -1

# The east crossing descends nine cells to the crypt. Mount on the lower
# cobble, facing back towards town; leave mined or filled steps alone.
static func crypt_stairs(village,world) -> void:
	if village.has_meta('crypt_stairs'): return
	village.set_meta('crypt_stairs',true)
	var base := Vector3i(village.position.floor())
	for i in range(1,10):
		for lane in [-1,0,1]:
			var step := Vector3i(39+i,-i,lane)
			var p := base+step
			if world.get_block_world(p.x,p.y-1,p.z)!=B.COBBLESTONE: continue
			if world.get_block_world(p.x-1,p.y,p.z)!=B.COBBLESTONE: continue
			if world.get_block_world(p.x,p.y,p.z)!=B.AIR: continue
			preload('res://scripts/house_kit.gd').half_step(village,Vector3(step),PI/2)

static func dress(village,world,layout:Dictionary) -> void:
	if layout.get('town',false) and not layout.get('city',false): crypt_stairs(village,world)
	var roads := exits(layout)
	if roads.is_empty() or village.has_meta('local_grade'): return
	village.set_meta('local_grade',true)
	var c := Vector3i(village.position.floor())-Vector3i.UP
	for p:Vector2i in roads:
		var d := direction(p)
		for lane in [-1,0,1]:
			var at := p+Vector2i(d.y,-d.x)*int(lane)
			var last := c.y
			for i in range(1,LIMIT+1):
				at += d
				var h := road_height(world,c.x+at.x,c.z+at.y,last)
				if h<0 or (i==1 and h!=last): break
				if h==last: continue
				var low := at-d if h>last else at
				var up := d if h>last else -d
				var pos := Vector3(low.x,mini(h,last)-c.y,low.y)
				var stair = village.prop(802,pos,atan2(-up.x,-up.y))
				for tread in 4:
					var rise := (tread+1)*.25
					village.collider(stair,Vector3(0,rise*.5,.375-tread*.25),Vector3(1,rise,.25))
				last = h
