extends RefCounted

const B = Blocks.Id
# Exit at the guild street on the east: the square's east path leads into the crypt.
const EXITS = [
	[Vector2i(0,-59),Vector2i.UP], [Vector2i(28,-34),Vector2i.RIGHT],
	[Vector2i(-28,-34),Vector2i.LEFT], [Vector2i(-36,0),Vector2i.LEFT],
	[Vector2i(0,28),Vector2i.DOWN], [Vector2i(-25,19),Vector2i.LEFT],
]
const LENGTH = 12

static func ground(site,j:int) -> int:
	var y:int = site.hm[j]
	while y>0 and site.blocks[(j<<8)+y] in [B.AIR,B.LEAF,B.LOG]: y -= 1
	return y

static func shape(site,j:int,h:int,top:int) -> void:
	var old := ground(site,j)
	var base := j<<8
	if site.blocks[base+old]==B.WATER: return
	var plant:int = site.blocks[base+old+1]
	for y in range(h+1,site.hm[j]+2): site.blocks[base+y] = B.AIR
	for y in range(mini(old,h-2),h): site.blocks[base+y] = B.DIRT
	site.blocks[base+h] = top
	if top==B.GRASS and Blocks.is_plant(plant): site.blocks[base+h+1] = plant
	site.hm[j] = h

static func apply(site) -> void:
	var origin:int = site.center.x+256*site.center.z
	var level:int = site.center.y
	var shoulders := {}
	# Sample ahead of the roadbed. Leave a landing before changing direction.
	for exit in EXITS:
		var p:Vector2i = exit[0]
		var d:Vector2i = exit[1]
		var start := origin+p.x+256*p.y
		var step := d.x+256*d.y
		var side := d.y-256*d.x
		var target := ground(site,start+step)
		var h := level
		for i in range(1,LENGTH+1):
			if i in [5,9]: target = ground(site,start+step*(i+3))
			if i not in [1,4,8,12]: h += signi(target-h)
			for lane in [-2,2]: shoulders[start+i*step+lane*side] = h
			for lane in [-1,0,1]:
				var j:int = start+i*step+lane*side
				shape(site,j,h,B.GRAVEL)
	# Expand from actual leveled columns, not a bounding rectangle. Preserve
	# untouched soil outside the cut/fill envelope, including irregular corners.
	var seen:Dictionary = site.footprint.duplicate()
	var edge := seen.keys()
	for distance in range(1,9):
		var next := []
		var rise := floori(distance*.5)
		for col in edge:
			for offset in [-257,-256,-255,-1,1,255,256,257]:
				var j:int = col+offset
				if seen.has(j): continue
				seen[j] = true
				next.append(j)
				var old := ground(site,j)
				if site.blocks[(j<<8)+old]==B.GRAVEL: continue
				var h := clampi(old,level-rise,level+rise)
				if old!=h: shape(site,j,h,B.GRASS)
		edge = next
	for j in shoulders:
		if site.footprint.has(j): continue
		var old := ground(site,j)
		var h := clampi(old,shoulders[j]-1,shoulders[j]+1)
		if h!=old: shape(site,j,h,B.GRASS)

# Read the saved gravel profile, not a second estimate from seed noise. Missing
# or occupied cells break the flight rather than embedding a stair in an edit.
static func dress(village,world) -> void:
	if village.has_meta('graded_roads'): return
	village.set_meta('graded_roads',true)
	var center := Vector3i(village.position.floor())-Vector3i.UP
	for exit in EXITS:
		var p:Vector2i = exit[0]
		var d:Vector2i = exit[1]
		for lane in [-1,0,1]:
			var last := center.y
			for i in range(1,LENGTH+1):
				var at:Vector2i = p+d*i+Vector2i(d.y,-d.x)*lane
				var x := center.x+at.x
				var z := center.z+at.y
				var h := -1
				for y in [last,last+1,last-1]:
					if world.get_block_world(x,y,z)==B.GRAVEL and world.get_block_world(x,y+1,z)==B.AIR:
						h = y
						break
				if h<0: break
				if h==last: continue
				var low := at-d if h>last else at
				var uphill := d if h>last else -d
				var pos := Vector3(low.x,mini(h,last)-center.y,low.y)
				var stair = village.prop(802,pos,atan2(-uphill.x,-uphill.y))
				for tread in 4:
					var rise := (tread+1)*.25
					village.collider(stair,Vector3(0,rise*.5,.375-tread*.25),Vector3(1,rise,.25))
				last = h
