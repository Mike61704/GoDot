extends RefCounted

const B = Blocks.Id
const Keep = preload("res://scripts/royal_keep.gd")

# The southern cottage eave occupies the outermost west column.
static func west(c:Vector2i) -> int:
	return -2 if c.y>0 else -3

static func front(c:Vector2i) -> int:
	return -1 if c.y>0 else 1

static func build(site,c:Vector2i) -> void:
	for dx in range(west(c),4):
		for dz in range(-3,4):
			var x := c.x+dx
			var z := c.y+dz*front(c)
			# Leave the cottage flower beside the recessed jamb.
			var flower := c.y>0 and dx==-2 and dz==3
			if not flower: site.level(x,z,B.COBBLESTONE)
			var end := absi(dz)==3
			var side := dx==west(c) or dx==3
			if side or end:
				for y in range(2 if flower else 1,9):
					if dz==3 and dx==0 and y<=3: continue
					if (dx==0 or dz==0) and y in [3,4]: continue
					if y==8 and (dx+dz)%2!=0 and not (side and end): continue
					var trim := (side and end) or y in [1,6,7,8]
					site.put(x,y,z,B.ASHLAR if trim else B.STONE_BRICKS)
				continue
			# Full landing across the back; leave the upper flight open to the sky.
			if dz==-2: site.put(x,3,z,B.ASHLAR)
			if dz==2 or dx<=0: site.put(x,6,z,B.PLANKS)
			if absi(dz)<2 and dx!=0:
				var support := 1-dz if dx<0 else 4+dz
				if support>0: site.put(x,support,z,B.STONE_BRICKS)

static func dress(village,c:Vector2i) -> void:
	var p := Vector3(c.x,0,c.y)
	var dir := front(c)
	var width := -west(c)-1
	Keep._flight(village,p+Vector3(-(width+1)*.5,0,0),-dir,width,3)
	Keep._flight(village,p+Vector3(1.5,3,0),dir,2,3)
	var yaw := PI if dir<0 else 0.0
	village.prop(856,p+Vector3(0,0,3.36*dir),yaw).scale = Vector3(1.75,3.4,1)
	village.prop(609,p+Vector3(0,3.55,3.58*dir),yaw).scale = Vector3.ONE*1.25
	for x in [-1.45,1.45]:
		village.prop(526,p+Vector3(x,2,3.58*dir),yaw).scale = Vector3(1.15,1.9,1)
	village.prop(735,p+Vector3(0,3.16,0))
	village.lamp(p+Vector3(0,4,0),2.6,5)
