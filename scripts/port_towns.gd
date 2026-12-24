extends RefCounted
## Survey the original coast once per region, independently of player edits.
## Mount against current streamed blocks and furniture; never generate or
## flatten a region, write to the terrain, or allocate town actor slots.
const SEA=WorldGen.SEA_LEVEL
const Quay=preload('res://scripts/port_quay.gd')
const Wards=preload('res://scripts/crown_wards.gd')
const Sound=preload('res://scripts/play_audio.gd')
const NAMES=['Saltwick','Gullhaven','Windward','Oyster Bay','Far Lantern','Greywater','Brineford','Tidewatch']
var active:={}
var surveyed:={}
var retry:=0.0
var waiting_for_columns:=false

# A saved deck is not voxel ground. While the player is pinned, wait
# only for missing columns under a plausible deck, never a refused build.
func resume_pending(live,feet:Vector3) -> bool:
	if absf(feet.y-(SEA+1.32))>.12: return false
	var cell:=Vector2i(floori(feet.x)>>8,floori(feet.z)>>8)
	if active.has(cell): return false
	if not surveyed.has(cell): surveyed[cell]=survey(live.gen,cell)
	var site:Dictionary=surveyed[cell]
	if site.is_empty(): return false
	var offset:=Vector2(feet.x,feet.z)-Vector2(site.base)-Vector2(.5,.5)
	var out:=Vector2(site.out)
	var depth:=offset.dot(out)
	if depth<.4 or depth>19.6 or absf(offset.cross(out))>(1.6 if depth<5.4 else 11.6): return false
	if not live.world._inv_loaded: return true
	waiting_for_columns=false
	retry=0
	tick(live,feet,0)
	# On first mount let the new static bodies enter physics before release.
	return waiting_for_columns or active.has(cell)

func tick(live,p:Vector3,dt:float) -> void:
	var world:WorldRoot=live.world
	for key in active.keys():
		var port:Dictionary=active[key]
		var v:Node3D=port.houses
		if p.distance_squared_to(port.base)>96*96 or not is_same(world.regions.get(key),port.region):
			v.queue_free()
			active.erase(key)
		else: v.tick(dt,world._time,v.global_position+v.to_local(p))
	retry-=dt
	if retry>0 or absf(p.y-SEA)>36 or not world._inv_loaded: return
	retry=.48
	var cell:=Vector2i(floori(p.x)>>8,floori(p.z)>>8)
	if active.has(cell): return
	var rd:Dictionary=world.regions.get(cell,{})
	if not rd.has('heightmap') or not rd.has('blocks'): return
	if not surveyed.has(cell): surveyed[cell]=survey(live.gen,cell)
	var site:Dictionary=surveyed[cell]
	if site.is_empty(): return
	var base:=Vector3(site.base.x+.5,SEA+1,site.base.y+.5)
	if p.distance_squared_to(base)>80*80 or not _clear(world,rd,site): return
	var out:=Vector3(site.out.x,0,site.out.y)
	var side:=Vector3(-out.z,0,out.x)
	var frame:=Transform3D(Basis(side,Vector3.UP,-out),base)
	# Use the exact walking slabs for moored hulls, not the wider
	# furniture exclusion volume around the railing and signs.
	if live.rowboat.hull:
		var deck_frame:=frame.translated(Vector3.UP*.32)
		for deck:AABB in [Quay.WALKWAY,Quay.MARKET]:
			if live.rowboat.overlaps_deck(deck_frame*deck): return
	for box:AABB in [frame*AABB(Vector3(-1.6,-.1,-5.5),Vector3(3.2,4,5)),frame*AABB(Vector3(-11.5,-.1,-19.5),Vector3(23,9,14))]:
		if Wards._occupied(live,box): return
		for ship in live.sea_fleet.ships:
			if ship.bounds(ship.kind,ship.heading,ship.position,0).intersects(box): return
	var key:='port/'+str(cell)
	var port:={base=base,region=rd,key=key,out=out,heading=side,berth=base+out*24.3,
		title=NAMES[posmod(key.hash()+live.gen._seed,NAMES.size())],vendors=[]}
	Quay.build(live,port)
	var v:Node3D=port.houses
	if not _player_clear(v,world.player):
		v.free()
		return
	active[cell]=port
	live.add_child(v)

func _player_clear(v:Node3D,player) -> bool:
	var pos:Vector3=v.transform.affine_inverse()*player.position
	if absf(pos.x)>12 or pos.z>0 or pos.z< -20: return true
	var capsule:CapsuleShape3D=player.get_node('CollisionShape3D').shape
	var axis:=Vector3.UP*(capsule.height*.5-capsule.radius)
	for shape:CollisionShape3D in v.find_children('*','CollisionShape3D',true,false):
		var t:=shape.transform
		var parent:=shape.get_parent()
		while parent!=v:
			t=parent.transform*t
			parent=parent.get_parent()
		var size:Vector3=shape.shape.size
		var box:=t*AABB(-size*.5,size)
		if pos.distance_to(pos.clamp(box.position-axis,box.end+axis))<capsule.radius-.001: return false
	return true

func _clear(world,rd:Dictionary,site:Dictionary) -> bool:
	if rd.heightmap.size()!=65536 or rd.blocks.size()!=16777216: return false
	var side:=Vector2i(-site.out.y,site.out.x)
	for z in range(1,20):
		var width:=1 if z<6 else 11
		for x in range(-width,width+1):
			var q:Vector2i=site.base+site.out*z+side*x
			var col:Dictionary=world._cols.get(Vector2i(q.x>>4,q.y>>4),{})
			if not is_instance_valid(col.get('mi')):
				waiting_for_columns=true
				return false
			var i:=(q.x&255)+((q.y&255)<<8)
			if rd.heightmap[i]!=SEA: return false
			var id:int=rd.blocks[(i<<8)+SEA]
			if id!=Blocks.Id.WATER and (z>=6 or id!=Blocks.Id.SAND): return false
	return true

func deck(at:Vector3) -> float:
	for port in active.values():
		var local:Vector3=port.houses.to_local(at)
		if absf(local.y)>.6 or local.z>-.85 or local.z< -19.15: continue
		if absf(local.x)<(1.1 if local.z> -5.85 else 11.1): return port.houses.global_position.y
	return INF

func _reachable(live,node) -> bool:
	if not is_instance_valid(node) or not node.is_visible_in_tree() or node.get_parent().is_queued_for_deletion(): return false
	var player=live.world.player
	if (player.global_position-Vector3.UP*.85).distance_to(node.global_position)>3.3: return false
	return live.unobstructed(player.camera().global_position,node.global_position+Vector3.UP*1.18)

func hint(live,use:bool) -> String:
	if active.is_empty() or live.get_tree().paused: return ''
	var player=live.world.player
	var action:='Interact' if player.touch_mode else OS.get_keycode_string(Bindings.key('interact'))
	var cam:Camera3D=player.camera()
	for port in active.values():
		var v=port.houses
		for seller in port.vendors:
			var node:Node3D=seller.node
			if not _reachable(live,node): continue
			if -cam.global_basis.z.dot(cam.global_position.direction_to(node.global_position+Vector3.UP*1.18))<.87: continue
			if use:
				var panel=live.Market.new()
				panel.name='PierMarket'
				live.add_child(panel)
				panel.show_shop(live,{kind=seller.kind,key=seller.key,road_check=_reachable.bind(live,node)})
				live._shop_voice(panel,seller.kind,seller.key,node)
			return action+('   Trade with merchant' if seller.kind=='merchant' else '   Trade for provisions')
		var door:Dictionary=v.nearby(v.global_position+v.to_local(player.position-Vector3.UP*.85))
		if not door.is_empty():
			if use:
				door.manual=not door.manual
				Sound.emit(live.field,'village.door' if door.manual else 'village.door_close',door.node.global_position,.5)
			return action+('   Close' if door.manual else '   Open')+' oak door'
	return ''

func survey(gen,cell:Vector2i)->Dictionary:
	for i in range(48,209,8):
		for j in range(48,209,8):
			var q:=cell*256+Vector2i(i,j)
			if gen.landscape(q.x,q.y).y!=WorldGen.Biome.COAST:continue
			for dir:Vector2i in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
				var p:=q
				for k in 14:
					var at:=p+dir
					if gen.landscape(at.x,at.y).x<SEA: break
					p=at
				if gen.landscape(p.x,p.y).x!=SEA:continue
				if fits(gen,p,dir):return {base=p,out=dir}
	return {}
func fits(gen,p:Vector2i,dir:Vector2i)->bool:
	var side:=Vector2i(-dir.y,dir.x)
	for z in [23,20,26,6,15]:
		var width:=39 if z>=20 else 11
		for x in range(-width,width+1,2):
			var q:Vector2i=p+dir*z+side*x
			var h=gen.landscape(q.x,q.y)
			if h.y!=WorldGen.Biome.SEA or (z>=20 and h.x>SEA-2):return false
	return true
