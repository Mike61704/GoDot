extends RefCounted
## Local fauna only. No collision nodes, drops, world writes or global random stream.
const SEA := WorldGen.SEA_LEVEL
const B = Blocks.Id
const SPECIES := ["Perch","Dace","Pike","RoseBream"]
const LENGTH := [1.0,.59,1.39,1.03]
const GROUP := [5,6,3,4]
const MAX_PLANTS := 128
const MAX_SCHOOLS := 7
const MAX_FISH := MAX_SCHOOLS*7
const SLOTS := [Vector3.ZERO, Vector3(-.75,.3,.74), Vector3(.8,-.2,.67),
	Vector3(-.18,-.36,1.5), Vector3(.94,.44,1.84), Vector3(-1.11,.12,1.78), Vector3(.36,.3,2.42)]
const Art = preload("res://scripts/sea_reef_art.gd")
var art := Art.new()
var flora := Art.new(art.material)
var last_view := Vector3.INF
var container:Node3D
var schools := {}
var beds := {}
var garden := {}
var cursor := 0
var tide := 0.0
var refresh := 0.0
var last_edit := -1
var center := Vector3.INF

func tick(live,p:Vector3,dt:float):
	var world:WorldRoot = live.world
	var eye := p + Vector3.UP*1.59
	refresh -= dt
	if last_edit != world._edit_counter or center.distance_squared_to(eye)>4 or refresh<=0:
		last_edit = world._edit_counter
		refresh = .45
		center = eye
		beds.clear()
		_find_schools(world,eye)
	var changed := _garden(world,eye)
	if schools.is_empty() and garden.is_empty():
		if container: container.hide()
		last_view = Vector3.INF
		return
	if not container:
		container = Node3D.new()
		container.name = "SeaReef"
		live.add_child(container)
	container.show()
	tide = fmod(tide+dt*1.6,TAU)
	if changed or last_view.distance_squared_to(eye)>.09:
		last_view = eye
		_draw_garden(eye)
	flora.material.set_shader_parameter("tide",tide)
	art.begin()
	for school in schools.values():
		_swim(world,school,eye,minf(dt,.06))
		if school.fish.is_empty(): schools.erase(school.home)
	art.finish()

# A column must be continuous open sea/river all the way to a natural bed.
# Read resident data only; heightmap alone cannot distinguish water from a wall.
func _bed(world:WorldRoot,x:int,z:int) -> int:
	var chunk := Vector2i(x>>4,z>>4)
	# Placeholder keys can outlive a mounted mesh without changing the edit stamp.
	var column:Variant = world._cols.get(chunk)
	if not column is Dictionary or not is_instance_valid(column.get("node")): return -1
	var mounted:Node = column.node
	if mounted.is_queued_for_deletion() or not mounted.is_inside_tree(): return -1
	var region:Variant = world.regions.get(Vector2i(x>>8,z>>8))
	if not region is Dictionary or not region.has("blocks") or not region.has("heightmap"): return -1
	var key := Vector2i(x,z)
	var stamp:int = world._col_stamp.get(chunk,0)
	if beds.has(key) and beds[key].y == stamp: return beds[key].x
	var index := (x&255)+((z&255)<<8)
	var hm:PackedByteArray = region.heightmap
	var data:PackedByteArray = region.blocks
	var biome:PackedByteArray = region.get("biomes",PackedByteArray())
	var offset := index<<8
	var bed := -1
	if index<hm.size() and hm[index]==SEA and data.size()>offset+SEA+1 and data[offset+SEA+1]==B.AIR:
		if biome.is_empty() or (index<biome.size() and biome[index] in [WorldGen.Biome.SEA,WorldGen.Biome.RIVER]):
			var y := SEA
			while y>0 and data[offset+y]==B.WATER: y-=1
			if y<SEA and data[offset+y] in [B.SAND,B.GRAVEL]: bed = y+1
	beds[key] = Vector2i(bed,stamp)
	return bed

# Fixed depth lanes. Rounding to the player's nearest lane would teleport
# a whole shoal seven blocks in the middle of a dive. Retain visible fish
# when ranking nearby homes; let more distant shoals turn over first.
func _lanes(world:WorldRoot,eye:Vector3,x:int,z:int,choices:Array):
	var roll := WorldGen._hash2(world._cfg_seed+518,x,z)
	if roll%5==0: return
	var a := Vector2i(x*5+1+(roll>>4)%3,z*5+1+(roll>>7)%3)
	var bed := _bed(world,a.x,a.y)
	if bed<0 or bed>=SEA: return
	var h := maxf(bed+.84,SEA-.4-(roll>>11)%37*.1)
	var layer := 0
	while h>=bed+.84 and h>eye.y-11:
		var home := Vector3(a.x+.5,h,a.y+.5)
		var d := home.distance_squared_to(eye)
		if d<115:
			if schools.has(home):
				d -= 6
				for f in schools[home].fish:
					if f.q.distance_squared_to(eye)<20:
						d = -7
						break
			choices.append([d,home,roll+layer*9355727])
		h -= 7
		layer += 1

func _find_schools(world:WorldRoot,eye:Vector3):
	var choices := []
	if eye.y<=SEA+9 and eye.y>=SEA-48:
		var cell := Vector2i(floori(eye.x/5),floori(eye.z/5))
		for x in range(cell.x-2,cell.x+3):
			for z in range(cell.y-2,cell.y+3):
				_lanes(world,eye,x,z,choices)
	choices.sort_custom(func(a,b): return a[0]<b[0])
	var next := {}
	for choice in choices:
		var q:Vector3 = choice[1]
		var school:Dictionary = schools[q] if schools.has(q) else _spawn(world,q,choice[2])
		# A survivor of a terrain edit must not snap back to its spawn slot.
		if school.fish.size()<2 and not schools.has(q): continue
		next[q] = school
		if next.size()>=MAX_SCHOOLS: break
	schools = next

# Sweep an envelope that encloses every heading and the full tail beat.
func _clear(world:WorldRoot,a:Vector3,b:Vector3,size:float) -> bool:
	var r := size*.56
	var lower := a.min(b)
	var upper := a.max(b)
	if upper.y+size*.34>SEA+.78: return false
	for x in range(floori(lower.x-r),floori(upper.x+r)+1):
		for z in range(floori(lower.z-r),floori(upper.z+r)+1):
			var bed := _bed(world,x,z)
			if bed<0 or lower.y-size*.34<bed: return false
	return true

func _spawn(world:WorldRoot,home:Vector3,roll:int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = roll
	var t := rng.randf_range(0,TAU)
	var heading := Basis(Vector3.UP,t)
	var fish := []
	var k := (roll>>22)%SPECIES.size()
	for i in rng.randi_range(GROUP[k],GROUP[k]+1):
		var q:Vector3 = home+heading*SLOTS[i]
		var size:float = rng.randf_range(.8,1.12)*LENGTH[k]
		if _clear(world,q,q,size):
			fish.append({"q":q,"size":size,"slot":SLOTS[i],"yaw":t,"turn":0.0,"beat":rng.randf_range(0,TAU)})
	return {"home":home,"fish":fish,"angle":t,"formation":heading,"kind":SPECIES[k]}

func _swim(world:WorldRoot,school:Dictionary,eye:Vector3,dt:float):
	school.angle += dt*.57
	var course := Basis(Vector3.UP,school.angle)
	# Follow the current as a group, steering back to staggered slots rather
	# than chasing the leader's position or orbiting each other.
	var anchor:Vector3 = school.home+course.x*1.6
	for i in range(school.fish.size()-1,-1,-1):
		var f:Dictionary = school.fish[i]
		var q:Vector3 = f.q
		var goal:Vector3 = anchor+school.formation*(f.slot-Vector3.BACK)
		goal.y += .32*sin(school.angle*2+f.slot.z)
		var away := q-eye
		var flee := 1.0-smoothstep(1.35,3.05,away.length())
		var current := -course.z*.91+(goal-q).limit_length(1.8)
		var dir := current.lerp(away.normalized()*3.65,flee)
		var target := atan2(-dir.x,-dir.z)
		if f.turn>0:
			f.turn -= dt
			f.yaw += 6.0*dt
		else:
			f.yaw = rotate_toward(f.yaw,target,(3.6+4*flee)*dt)
		var basis := Basis(Vector3.UP,f.yaw)
		var step := (-basis.z*dir.slide(Vector3.UP).length()+Vector3.UP*clampf(dir.y,-.48,.48))*dt
		if _clear(world,q,q+step,f.size):
			q += step
		else:
			# Level off at the surface and bed. A bank or wall instead
			# induces a committed turn, not a fresh path search each frame.
			step.y = 0
			if _clear(world,q,q+step,f.size):
				q += step
			elif not _clear(world,q,q,f.size):
				school.fish.remove_at(i)
				continue
			elif f.turn<=0:
				f.turn = .51
		f.q = q
		f.beat += (9.0/f.size+flee*13)*dt
		if q.distance_squared_to(eye)<.85: continue
		var pose := Transform3D(basis.scaled(Vector3.ONE*f.size),q)
		art.draw(container,school.kind,pose,f.beat,MAX_FISH)

# Scan a different stripe each tick. A coprime stride visits the whole
# 21x21 window without a fixed sweep line following a moving player.
func _garden(world:WorldRoot,eye:Vector3) -> bool:
	var changed := false
	for cell in garden.keys():
		var plot:Dictionary = garden[cell]
		if plot.pose.origin.distance_squared_to(eye)>100 or _bed(world,cell.x,cell.y)!=plot.pose.origin.y:
			garden.erase(cell)
			changed = true
	if eye.y>SEA+10 or eye.y<SEA-48: return changed
	var center_xz := Vector2i(floori(eye.x),floori(eye.z))
	for i in 18:
		cursor = (cursor+137)%441
		var a := center_xz+Vector2i(cursor%21-10,floori(cursor/21.0)-10)
		if garden.has(a): continue
		var roll := WorldGen._hash2(world._cfg_seed+175,a.x,a.y)
		var patch := WorldGen._hash2(world._cfg_seed,a.x>>2,a.y>>2)
		if roll%100>12+patch%49: continue
		var bed := _bed(world,a.x,a.y)
		if bed<0: continue
		var at := Vector3(a.x+.5,bed,a.y+.5)
		var kind := "RibbonGrass"
		var height := .42+(roll>>10)%65*.01
		match (roll>>17)%9:
			0,1:
				kind = "Kelp"
				height = 1.44+(roll>>21)%216*.01
			2,3:
				kind = "SeaFan"
				height = .53+(roll>>21)%71*.01
			4:
				kind = "WaterViolet"
				height = .8+(roll>>21)%84*.01
		height = minf(height,SEA+.7-bed)
		var yaw := (roll>>28)%629*.01
		var width := .71+(roll>>37)%28*.01
		var jitter := (1.0-width)*.5
		at.x += jitter*sin(yaw)
		at.z += jitter*cos(yaw)
		if at.distance_squared_to(eye)>100: continue
		var pose := Transform3D(Basis(Vector3.UP,yaw),at)
		pose.basis = pose.basis.scaled(Vector3(width,height,width))
		garden[a] = {"pose":pose,"height":height,"kind":kind,"phase":(roll>>43)%629*.01}
		changed = true
	return changed

# Only upload static transforms when the survey or sightline changes. Limit
# the visible set, not the survey: a full bed must never starve nearer roots.
func _draw_garden(eye:Vector3):
	flora.begin()
	var plots := garden.values()
	if plots.size()>MAX_PLANTS:
		plots.sort_custom(func(a,b): return a.pose.origin.distance_squared_to(eye)<b.pose.origin.distance_squared_to(eye))
	var n := 0
	for plant in plots:
		var pos:Vector3 = plant.pose.origin
		var dxz := Vector2(pos.x-eye.x,pos.z-eye.z)
		if dxz.length_squared()<.74 and eye.y<pos.y+plant.height+.45: continue
		flora.draw(container,plant.kind,plant.pose,plant.phase,MAX_PLANTS,true)
		n+=1
		if n==MAX_PLANTS: break
	flora.finish()
