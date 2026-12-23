extends RefCounted
## One finite set of drifts at most per region. All coordinates local, at feet.
## Probe the same four-high cave strata as WorldGen, never edited block data.
const B = Blocks.Id

static func _cave(gen, q:Vector3i) -> bool:
	var a:float = gen._caves.get_noise_3d(q.x,q.y,q.z)
	if absf(a) > .13: return false
	var b:float = gen._passage.get_noise_3d(q.x,q.y,q.z)
	return a*a+b*b < .016

static func plan(gen, rx:int, rz:int, town:Dictionary, vault:Dictionary) -> Dictionary:
	var roll:int = gen._hash2(gen._seed+51173,rx,rz)
	if roll%3 == 0 and (rx != 0 or rz != 0): return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = roll
	var origin := Vector3i(rx*256,0,rz*256)
	for attempt in 384:
		var mouth := Vector3i(rng.randi_range(20,235),2+4*rng.randi_range(9,17),rng.randi_range(20,235))
		var p := origin+mouth
		if not _cave(gen,p) or _cave(gen,p-Vector3i.UP*4): continue
		var axis:Vector3i = [Vector3i.RIGHT,Vector3i.BACK,Vector3i.LEFT,Vector3i.FORWARD][rng.randi_range(0,3)]
		if not _cave(gen,p-axis) or _cave(gen,p-axis-Vector3i.UP*4): continue
		if _cave(gen,p+axis*6): continue
		var side := Vector3i(axis.z,0,-axis.x)
		var length := rng.randi_range(27,38)
		var end := mouth+axis*length
		var bounds := Rect2i(mouth.x,mouth.z,1,1).expand(Vector2i(end.x,end.z)).grow(18)
		if not Rect2i(1,1,254,254).encloses(bounds): continue
		if not town.is_empty():
			var c:Vector3i = town.center
			if bounds.intersects(Rect2i(c.x-70,c.z-80,145,150)): continue
		if not vault.is_empty():
			var c:Vector3i = vault.entry
			if bounds.intersects(Rect2i(c.x-33,c.z-18,67,124)): continue
		var fork := rng.randi_range(8,12)
		var turn := rng.randi_range(0,1)*2-1
		var runs := [[mouth+axis,axis,length],
			[mouth+axis*fork+side*turn*2,side*turn,rng.randi_range(9,15)],
			[mouth+axis*(length-7)-side*turn*2,-side*turn,rng.randi_range(8,14)]]
		# Leave a thick roof even under rivers. Reject the whole layout at cliffs.
		var safe:bool = gen.surface_height(p.x,p.z)>=p.y+12
		for run in runs:
			for j in run[2]:
				var q:Vector3i = origin+run[0]+run[1]*j
				if gen.surface_height(q.x,q.z)<q.y+12:
					safe = false
					break
		if safe:
			var siding:Array = runs[1+roll%2]
			return {"mouth":mouth,"runs":runs,"junctions":[fork,length-7],"roll":roll,
				"cart":siding[0]+siding[1]*(siding[2]-2),"direction":siding[1]}
	return {}

static func frame(mine:Dictionary, run:Array, j:int) -> bool:
	if j%5 != 1 or run[0]+run[1]*j==mine.cart: return false
	if run[1] == mine.runs[0][1]:
		for fork in mine.junctions:
			if absi(j+1-fork)<=1: return false
	return true

static func build(mine:Dictionary, blocks:PackedByteArray) -> void:
	for run in mine.get("runs",[]):
		var side := Vector3i(run[1].z,0,-run[1].x)
		for j in run[2]:
			var beam := frame(mine,run,j)
			for offset in range(-1,2):
				var q:Vector3i = run[0]+run[1]*j+side*offset
				var i := q.y+(q.x<<8)+(q.z<<16)
				if offset==0 or blocks[i-1]==B.AIR: blocks[i-1] = B.PLANKS
				for h in 3:
					blocks[i+h] = B.LOG if beam and offset!=0 else B.AIR
				blocks[i+3] = B.HEWN_OAK if beam else B.AIR
