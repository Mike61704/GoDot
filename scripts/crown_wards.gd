extends RefCounted
const Terraces = preload('res://scripts/crown_terraces.gd')
const House = preload('res://scripts/crown_house.gd')
const Infill = preload('res://scripts/crown_infill.gd')
const Life = preload('res://scripts/town_life.gd')
const B = Blocks.Id

# Public contract for the steward. Coordinates are first-air feet, not player
# capsule centers. Do not let a shop reorder or decorate the mounted records.
static func lots(live,town:String) -> Array:
	var v = live.homes.get(town)
	if not is_instance_valid(v) or v.is_queued_for_deletion(): return []
	if not loaded(live,v): return []
	var result:=[]
	for lot in v.get_meta('crown_wards',[]):
		if _accessible(live,v,lot): result.append(lot.duplicate())
	return result

# Recheck the same envelope as a fresh mount before offering a deed or
# accepting a stale quote. The walk from the street extends past the eaves.
static func _accessible(live,v,lot:Dictionary,owned:=false) -> bool:
	var door:Vector3=lot.door
	var bed:Vector3=lot.bed
	var f:=signi(roundi(door.z-bed.z))
	var yard:bool='/yard/' in lot.id
	if yard:
		if not _yard_clear(live,bed+Vector3.BACK*f,f,owned): return false
	else:
		var plan:Dictionary=v.get_meta('ward_plans')[lot.id]
		if not _intact(live,v.get_meta('ward_region'),v.position+plan.c,plan,owned): return false
	var floor_id:=B.GRASS if yard else B.PLANKS
	var p:=Vector3i(door.floor())
	for i in range(-2,absi(roundi(door.z-bed.z))+1):
		var z:=p.z-i*f
		var support:int=live.world.get_block_world(p.x,p.y-1,z)
		if i>=0 or yard:
			if support!=floor_id: return false
		elif support not in [B.COBBLESTONE,B.ASHLAR]: return false
		for h in 2:
			if live.world.get_block_world(p.x,p.y+h,z)!=B.AIR: return false
	for x in range(floori(bed.x),p.x):
		if live.world.get_block_world(x,p.y-1,floori(bed.z))!=floor_id: return false
		for h in 2:
			if live.world.get_block_world(x,p.y+h,floori(bed.z))!=B.AIR: return false
	var width:=Vector3(.32,0,.32)
	var box:=AABB(Vector3(door.x,door.y,bed.z)-width,Vector3(.64,1.8,.64))
	return not _occupied(live,box.expand(door+Vector3.BACK*f*2.32)) and not _occupied(live,box.expand(bed-width))

# Check records, not just nearby nodes; placed objects stream independently.
static func _occupied(live,box:AABB,bay:=AABB()) -> bool:
	var center:=box.get_center()
	for data in live.decor.records.values():
		if absf(data[1]-center.x)>18 or absf(data[3]-center.z)>18: continue
		var furniture:AABB=live.decor.box_for(data).grow(-.009)
		if box.intersects(furniture) and not bay.encloses(furniture): return true
	if live.world is WorldRoot:
		for torch in live.world._torch_cells:
			if box.has_point(Vector3(torch)+Vector3.ONE*.5): return true
	return false

# Vacancy is a condition of sale, not a condition of keeping the house.
# Only a matching deed can exempt the owner’s furnishings on remount.
# Still validate every structural block and keep the listing checks strict.
static func _intact(live,rd:Dictionary,c:Vector3,lot:Dictionary,owned:=false) -> bool:
	var j:int = (floori(c.x)&255)+256*(floori(c.z)&255)
	var ground:=floori(c.y)-1
	var data:PackedByteArray=rd.blocks
	if data[(j<<8)+ground]!=B.PLANKS: return false
	var r:int=lot.r
	var roof:=4*(r-2)+r+2
	var size:=2*r+3
	var bounds:=AABB(c-Vector3(size*.5,0,size*.5),Vector3(size,roof,size))
	# Leave a storage bay behind the sleeping area for a player's chest.
	var bay:=AABB()
	if r>=4:
		bay=AABB(c+Vector3(-1.6,0,-lot.front*(r-1.42))-Vector3(0,0,.89),Vector3(2.47,2.96,1.78))
	if not owned and _occupied(live,bounds,bay): return false
	for x in range(-r-1,r+2):
		for z in range(-r-1,r+2):
			var index:int=j+x+256*z*lot.front
			var outside:=absi(x)>r or absi(z)>r
			var h:int=rd.heightmap[index]-ground
			if outside:
				if h!=0: return false
				continue
			if h>4*(r-2): return false
			var at:=(index<<8)+ground
			for y in range(4*(r-2)+1):
				if data[at+y]!=Terraces.block(lot,x,y,z): return false
	return true

static func _yard_clear(live,center:Vector3,front:int,owned:=false) -> bool:
	return Infill.vacant(live,center,front) and (owned or not _occupied(live,AABB(center-Vector3(3.5,0,3.5),Vector3(7,8,7))))

static func mount(live,key:String,v,site:Dictionary):
	var rows := Terraces.plan(site)
	if rows.is_empty(): return
	var cell := Vector2i(floori(v.position.x)>>8,floori(v.position.z)>>8)
	var rd = live.world.regions.get(cell)
	if not rd is Dictionary or rd.get('blocks',[]).size()!=16777216 or rd.get('heightmap',[]).size()!=65536: return
	v.set_meta('ward_region',rd)
	# Own the extension separately from original keep/guild fittings. Keep
	# one village-local coordinate system and one interaction and lamp tick.
	var ward:=preload('res://scripts/village_homes.gd').new()
	ward.name='CrownWards'
	ward.doors=v.doors
	ward.lamps=v.lamps
	v.add_child(ward)
	# Keep the mounted mattress separate from the public deed and safe feet.
	var beds := {}
	v.set_meta('ward_beds',beds)
	var listed := []
	var plans := {}
	var locals := {}
	for row in rows:
		for lot in row:
			var c:Vector3 = v.position+lot.c
			var id:String = 'ward/%d/%d'%[lot.x,lot.z]
			var feet:=c+Vector3(-lot.r+3,0,-lot.front)
			var owned:bool=lot.tenant=='' and live.estates.feet(live,'estate/'+key+id)==feet
			if not _intact(live,rd,c,lot,owned): continue
			var bed:=House.dress(ward,lot)
			if lot.tenant==Terraces.RUIN:
				v.set_meta('crown_ruins',true)
			elif lot.tenant=='':
				beds[key+id]=bed
				plans[key+id]=lot
				listed.append({id=key+id,title=lot.title,size=lot.size,
					door=v.position+lot.door,bed=feet})
			else:
				var street:Vector3=lot.door+Vector3.BACK*lot.front*2
				locals[id]={title=lot.tenant,route=[street,lot.c,street,street+Vector3.RIGHT*3]}
	v.set_meta('crown_wards',listed)
	v.set_meta('ward_plans',plans)
	v.set_meta('crown_locals',locals)
	_mount_yards(live,key,v,Infill.yards(site))

static func _mount_yards(live,key:String,v,yards:Array):
	var pending:=[]
	var listed:Array=v.get_meta('crown_wards')
	for yard in yards:
		var c:=Vector3(yard[0],0,yard[1])
		var front:=-signi(yard[1])
		var center:Vector3=v.position+c
		if not Infill.player_clear(live,center,front):
			pending.append(yard)
			continue
		var id:=key+'yard/%d/%d'%[yard[0],yard[1]]
		var feet:=center-Vector3.BACK*front
		var owned:bool=live.estates.feet(live,'estate/'+id)==feet
		if not _yard_clear(live,center,front,owned): continue
		v.get_meta('ward_beds')[id]=Infill.dress(v.get_node('CrownWards'),c,front,yard[2])
		listed.append({id=id,title=yard[2],size=0,
			door=center+Vector3.BACK*2*front,bed=feet})
	v.set_meta('pending_yards',pending)

static func populate(live,key:String,p:Vector3):
	var v = live.homes[key]
	var pending:Array=v.get_meta('pending_yards',[])
	if not pending.is_empty(): _mount_yards(live,key,v,pending)
	var locals:Dictionary = v.get_meta('crown_locals',{})
	for id in locals:
		var row:Dictionary = locals[id]
		var post:Vector3 = v.position+row.route[0]
		if post.distance_squared_to(p)>8100 or live.actors.has(key+id): continue
		if live.floor_at(floori(post.x),floori(post.y),floori(post.z),false)!=floori(post.y): continue
		if live.clear_body(post,.3): Life.recruit(live,key,v.position,id,'villager',row.title,row.route,3)

static func unload(live,key:String):
	for id in live.homes[key].get_meta('crown_locals',{}):
		if live.actors.has(key+id): live.remove_actor(key+id)

static func loaded(live,v) -> bool:
	if not v.has_meta('ward_region'): return true
	var cell:=Vector2i(floori(v.position.x)>>8,floori(v.position.z)>>8)
	return is_same(live.world.regions.get(cell),v.get_meta('ward_region'))
