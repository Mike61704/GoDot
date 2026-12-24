extends SceneTree
const Sites = preload('res://scripts/realm_sites.gd')
const B = Blocks.Id

func _initialize():
	# Stress interlocking rows, not just the cities picked for the camera.
	if not _clear_roofs():
		quit(1)
		return
	var gen0 := WorldGen.new()
	gen0._setup(51708)
	var old := Sites.plan(gen0,-1,-3,Sites.STONEWORK)
	var data := PackedByteArray()
	var heights := PackedByteArray()
	data.resize(1<<24)
	heights.resize(1<<16)
	heights.fill(old.center.y)
	for i in heights.size(): data[(i<<8)+old.center.y] = B.GRASS
	Sites.new().build(old,data,heights)
	print('LEGACY ',hash(data),' ',hash(heights))
	# Fixed pre-Shires reference built on the same flat lawn.
	assert(hash(data)==2022403682 and hash(heights)==3541265337)
	# Compare only solids/air at the same datum on the same signed sites.
	var gates := {}
	var towers := {}
	var wings := {}
	var squares := {}
	var halls := {}
	for cell in [Vector2i(-1,-3),Vector2i(-5,-4),Vector2i(9,1),Vector2i(8,13),Vector2i(-17,3)]:
		var plan := Sites.plan(gen0,cell.x,cell.y)
		assert(plan.city)
		data.fill(0)
		heights.fill(plan.center.y)
		Sites.new().build(plan,data,heights)
		var survey:=preload('res://scripts/shire_city.gd').new(plan.district_seed)
		for p in survey.courts:
			if signi(p.x)==survey.guild:
				halls[_mass(data,plan.center,Vector3i(p.x-3,1,p.y-3),Vector3i(7,20,7))]=true
		gates[_mass(data,plan.center,Vector3i(-9,8,0),Vector3i(19,18,4))]=true
		towers[_mass(data,plan.center,Vector3i(-28,20,2),Vector3i(9,14,9))]=true
		squares[_mass(data,plan.center,Vector3i(-9,1,-22),Vector3i(19,13,20))]=true
		wings[_mass(data,plan.center,Vector3i(-22,1,18),Vector3i(45,1,23))]=true
	print('FORT gates=',gates.size(),' towers=',towers.size(),' wings=',wings.size(),' squares=',squares.size())
	if mini(gates.size(),mini(towers.size(),wings.size()))<3:
		print('FAIL repeated curtain or palace structure')
		quit(1)
		return
	if squares.size()<3:
		print('FAIL no distinct architecture along the market walk')
		quit(1)
		return
	if halls.size()<3:
		print('FAIL notice courts have only ',halls.size(),' footprint/skyline')
		quit(1)
		return
	var streets := {}
	var foundations := {}
	var roads := 0
	for seed_id in [51708,72039,1337]:
		var gen := WorldGen.new()
		gen._setup(seed_id)
		var cells := _cities(gen)
		assert(cells.size()==5)
		for cell in cells:
			var layout := Sites.plan(gen,cell.x,cell.y)
			var rd := WorldGen.generate_region(seed_id,cell.x,cell.y)
			var signature := _lanes(rd,layout.center)
			streets[signature] = true
			foundations[_foundations(rd,layout.center)] = true
			roads += _reach(rd,layout)
			print('CITY ',seed_id,' ',cell,' ',layout.center,' lanes=',signature,' roads=',rd.king_roads.size())
	print('NETWORKS east=',streets.size(),' foundations=',foundations.size(),' external roads=',roads)
	assert(streets.size()>=12 and foundations.size()==15 and roads>0)
	print('SHIRE_CITY_OK')
	quit()

func _cities(gen) -> Array[Vector2i]:
	var result:Array[Vector2i] = []
	for radius in range(1,32):
		for z in range(-radius,radius+1):
			for x in range(-radius,radius+1):
				if maxi(absi(x),absi(z))!=radius: continue
				if not Sites.plan(gen,x,z).get('city',false): continue
				result.append(Vector2i(x,z))
				if result.size()==5: return result
	return result

func _lanes(rd:Dictionary,c:Vector3i) -> int:
	var mask := PackedByteArray()
	for x in range(11,30):
		for z in range(-48,-1):
			mask.append(int(WorldGen.block_at(rd,c.x+x,c.y,c.z+z)==B.GRAVEL))
	return hash(mask)

# Planked foundations, not palette permutations or changes of roof mesh.
func _foundations(rd:Dictionary,c:Vector3i) -> int:
	var widths := {}
	var mask := PackedByteArray()
	for z in range(-47,48):
		var width := 0
		for x in range(-49,50):
			var plank := (absi(x)>=33 or z<0) and WorldGen.block_at(rd,c.x+x,c.y,c.z+z)==B.PLANKS
			mask.append(int(plank))
			if plank: width+=1
			else:
				if width>0: widths[width]=true
				width=0
	assert(widths.has_all([7,9,11]),'Repeated house footprints '+str(widths))
	return hash(mask)

func _reach(rd:Dictionary,layout:Dictionary) -> int:
	var c:Vector3i=layout.center
	var todo:Array[Vector2i]=[Vector2i.ZERO]
	var seen:={Vector2i.ZERO:true}
	var city=preload('res://scripts/city55.gd')
	while not todo.is_empty():
		var pos:Vector2i=todo.pop_back()
		for dir:Vector2i in city.EXITS:
			var p:=pos+dir
			if seen.has(p) or maxi(absi(p.x),absi(p.y))>50: continue
			var index:=(c.z+p.y)*65536+(c.x+p.x)*256+c.y
			if not Blocks.is_solid(rd.blocks[index]): continue
			if Blocks.is_solid(rd.blocks[index+1]) or Blocks.is_solid(rd.blocks[index+2]): continue
			seen[p]=true
			todo.append(p)
	for dir:Vector2i in city.EXITS:
		for offset in [-1,0,1]: assert(seen.has(dir*50+Vector2i(dir.y,-dir.x)*offset))
	for branch:PackedVector3Array in rd.king_roads:
		var first:=Vector3i(branch[0].floor())-Vector3i(rd.rx*256,1,rd.rz*256)-c
		assert(first.y==0 and seen.has(Vector2i(first.x,first.z)))
	var survey:=preload('res://scripts/shire_city.gd').new(layout.district_seed)
	for p:Vector2i in survey.houses: assert(seen.has(p))
	for lot in survey.workshops: assert(seen.has(Vector2i(lot.c.x,lot.c.z)))
	for p in survey.courts: assert(seen.has(p+Vector2i.DOWN))
	for p in survey.fields: assert(seen.has(p+Vector2i.DOWN*4))
	return rd.king_roads.size()

func _mass(data:PackedByteArray,c:Vector3i,start:Vector3i,size:Vector3i) -> int:
	var occupied := PackedByteArray()
	for x in size.x:
		for z in size.z:
			for y in size.y:
				var p := c+start+Vector3i(x,y,z)
				occupied.append(int(Blocks.is_solid(data[(p.z<<16)+(p.x<<8)+p.y])))
	return hash(occupied)

func _clear_roofs() -> bool:
	for i in 128:
		var survey:=preload('res://scripts/shire_city.gd').new((i*51873343) ^ ((i%3)<<52))
		var roofs := [Rect2i(-50,-33,7,7),Rect2i(44,15,7,7)]
		var lots := []
		for p:Vector2i in survey.houses: lots.append(Rect2i(p-Vector2i(4,4),Vector2i(9,9)))
		for hall in survey.workshops:
			var radius:Vector2i=Vector2i.ONE*(hall.r+1)
			lots.append(Rect2i(Vector2i(hall.c.x,hall.c.z)-radius,radius*2+Vector2i.ONE))
		for lot in lots:
			for roof in roofs:
				if roof.intersects(lot):
					print('FAIL eaves overlap ',roof,' ',lot,' roll=',i)
					return false
			roofs.append(lot)
	return true
