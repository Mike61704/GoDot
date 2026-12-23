extends RefCounted
## New surveys connect destinations on both sides. Saved terrain can predate
## the network, however. Mark unmatched *loaded* borders with courier posts,
## never cut a path through old player builds or put props in the riding lane.
const B = Blocks.Id
const Carpentry = preload('res://scripts/wood_witch_cottage.gd')
var active := {}
var next_scan := 0.0

static func _loaded(rd) -> bool:
	return rd is Dictionary and rd.get('blocks',[]).size()==16777216 and rd.get('heightmap',[]).size()==65536

static func _continues(rd,end:Vector3) -> bool:
	for arm in rd.get('king_roads',[]):
		if arm.is_empty(): continue
		var delta:Vector3=arm[-1]-end
		if absf(delta.y)<=1 and absf(delta.x)+absf(delta.z)==1: return true
	return false

func tick(live,p:Vector3) -> void:
	if live.clock<next_scan: return
	next_scan=live.clock+.6
	var wanted:={}
	var regions:Dictionary=live.world.regions
	for cell:Vector2i in regions:
		var rd=regions[cell]
		if not _loaded(rd): continue
		for arm in rd.get('king_roads',[]):
			if arm.size()<2: continue
			var end:Vector3=arm[-1]
			if p.distance_squared_to(end)>3600: continue
			var pt:=Vector2i(floori(end.x),floori(end.z))-cell*256
			var out:=Vector2i(int(pt.x==255)-int(pt.x==0),int(pt.y==255)-int(pt.y==0))
			if out.length_squared()!=1: continue
			var other=regions.get(cell+out)
			if not _loaded(other) or _continues(other,end): continue
			var base:=_shoulder(live,rd,cell,pt,out,int(end.y))
			if not base.is_finite(): continue
			wanted[base]=true
			if active.has(base) or p.distance_to(base)<2.5: continue
			var post:=_post()
			post.position=base
			post.rotation.y=atan2(end.x-base.x,end.z-base.z)
			live.add_child(post)
			active[base]=post
	for key in active.keys():
		if not wanted.has(key):
			active[key].queue_free()
			active.erase(key)

func _shoulder(live,rd,cell:Vector2i,pt:Vector2i,out:Vector2i,alt:int) -> Vector3:
	for back in [3,5,7]:
		for side in [4,-4,5,-5]:
			var q:=pt-out*int(back)+Vector2i(out.y,-out.x)*int(side)
			if not Rect2i(2,2,252,252).has_point(q): continue
			var h:int=rd.heightmap[q.x+256*q.y]
			if abs(h+1-alt)>2 or h>251: continue
			var pos:=Vector3(cell.x*256+q.x+.5,h+1,cell.y*256+q.y+.5)
			if _fits(live,rd,q,h,pos): return pos
	return Vector3.INF

func _fits(live,rd,q:Vector2i,h:int,pos:Vector3) -> bool:
	# The rotated thatch corner sweeps a radius of 1.63. Reserve the outer
	# ring for headroom without demanding a larger level foundation.
	for x in range(q.x-2,q.x+3):
		for z in range(q.y-2,q.y+3):
			var j:=((x+256*z)<<8)+h
			if absi(x-q.x)<=1 and absi(z-q.y)<=1 and rd.blocks[j] not in [B.GRASS,B.DIRT,B.SAND,B.STONE]: return false
			for y in range(1,5):
				if rd.blocks[j+y] not in [B.AIR,B.GRASS_TUFT]: return false
	var bounds:=AABB(pos-Vector3(1.65,.1,1.65),Vector3(3.3,3.6,3.3))
	for rec in live.decor.records.values():
		if absf(rec[1]-pos.x)<12 and absf(rec[3]-pos.z)<12 and bounds.intersects(live.decor.box_for(rec)): return false
	if live.world is WorldRoot:
		for torch in live.world._torch_cells:
			if bounds.intersects(AABB(Vector3(torch),Vector3.ONE)): return false
	return true

func _post() -> StaticBody3D:
	var post:=Carpentry.new()
	post.name='CouriersRest'
	post.set_collision_layer_value(19,true)
	post.box(Vector3(0,.08,0),Vector3(2,.16,1.65),'planks')
	for x in [-.88,.88]: post.box(Vector3(x,1.19,-.55),Vector3(.16,2.38,.16),'hewn_oak')
	post.box(Vector3(0,2.28,-.55),Vector3(2.45,.22,.22),'hewn_oak')
	for i in 5:
		post.box(Vector3(0,2.63-i*.09,-.84+i*.33),Vector3(2.48,.22,.43),'thatch',false)
	post.prop('oak_barrel',Vector3(-.55,.66,.08),Vector3(.8,1,.8))
	post.prop('shipping_crate',Vector3(.41,.55,-.08),Vector3(.92,.78,.8))
	post.prop('grain_sack',Vector3(.52,1.23,-.12),Vector3(.53,.58,.55),false)
	post.prop('flax_bundle',Vector3(.57,.34,.57),Vector3(.62,.36,.44),false)
	post.prop('brass_lantern',Vector3(-.57,1.43,.09),Vector3(.31,.54,.31),false)
	return post
