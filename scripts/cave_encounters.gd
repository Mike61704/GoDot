extends RefCounted
## Local, transient patrols. Death uses LivingWorld's existing dead/<key> day stamp.
const B = Blocks.Id
const KINDS = ['silex_mite','chimejaw']
const DIRECTIONS = [Vector3i.RIGHT,Vector3i.LEFT,Vector3i.BACK,Vector3i.FORWARD]
var next_check := 0.0
var ready := 0.0
var lights := {}
var watching := false
var nearby: Array[Vector4] = []

func _added(node:Node):
	if node is OmniLight3D or node is SpotLight3D: lights[node]=true

func _removed(node:Node):
	if node is Light3D: lights.erase(node)

# Index once on first descent. Refresh only light positions on spawn attempts,
# not per frame or per candidate: carried, flickering and hidden lamps can change.
func _sample(live,p:Vector3):
	if not watching:
		var tree:SceneTree=live.get_tree()
		tree.node_added.connect(_added)
		tree.node_removed.connect(_removed)
		for node in tree.root.find_children('*','Light3D',true,false): _added(node)
		watching=true
	nearby.clear()
	for lamp in lights:
		if not lamp.is_visible_in_tree() or lamp.light_energy<=0 or lamp.light_negative: continue
		var r:float=maxf(5,lamp.omni_range if lamp is OmniLight3D else lamp.spot_range)+.75
		var at:Vector3=lamp.global_position
		if at.distance_squared_to(p)<(r+14)*(r+14): nearby.append(Vector4(at.x,at.y,at.z,r*r))

func _lit(q:Vector3)->bool:
	for l in nearby:
		if (q+Vector3.UP*.85).distance_squared_to(Vector3(l.x,l.y,l.z))<=l.w: return true
	return false

func _region(live,c:Vector3i)->Dictionary:
	var rd:Variant=live.world.regions.get(Vector2i(c.x>>8,c.z>>8))
	if not rd is Dictionary or not rd.has('blocks') or not rd.has('heightmap'): return {}
	if rd.heightmap.size()!=65536 or rd.blocks.size()!=65536*WorldGen.REGION_HEIGHT: return {}
	return rd

func _buried(live,c:Vector3i)->bool:
	var rd:=_region(live,c)
	if rd.is_empty() or c.y<1 or c.y+4>rd.heightmap[(c.x&255)+(c.z&255)*256]: return false
	var cell:=Vector2i(c.x>>8,c.z>>8)
	var plan:Dictionary=live.vaults.plans.get(cell,{})
	if rd.get('sites53',false) and not live.vaults.plans.has(cell): return false
	if not plan.is_empty():
		var offset:=Vector3i(c.x&255,c.y,c.z&255)-Vector3i(plan.entry)
		# Include the descent, side passages and the entire arena behind the gate.
		if c.y>=plan.boss.y-2 and absi(offset.x)<=33 and offset.z>=-18 and (c.z&255)<=plan.boss.z+10: return false
	# Heightmap also includes tree crowns and buildings. Require real overburden.
	var roof:=0
	for y in range(c.y+2,int(rd.heightmap[(c.x&255)+(c.z&255)*256])+1):
		if WorldGen.block_at(rd,c.x&255,y,c.z&255) in [B.STONE,B.DIRT,B.GRAVEL,B.SANDSTONE]:
			roof+=1
			if roof>=2: return true
	return false

func _open(live,c:Vector3i)->bool:
	var w=live.world
	return w.get_block_world(c.x,c.y,c.z)==B.AIR and w.get_block_world(c.x,c.y+1,c.z)==B.AIR and Blocks.is_solid(w.get_block_world(c.x,c.y-1,c.z))

func tick(live,p:Vector3):
	if live.clock<next_check: return
	next_check=live.clock+1.5
	var present:={}
	for a in live.actors.values():
		if not a.key.begins_with('cave/'): continue
		var at:Vector3=a.node.position
		if at.distance_squared_to(p)>32*32 or _region(live,Vector3i(at.floor())).is_empty():
			live.remove_actor(a.key)
		else: present[a.kind]=true
	if live.clock<ready or present.size()>=2 or live.actors.size()>=80: return
	var start:=Vector3i(floori(p.x),roundi(p.y),floori(p.z))
	if not _buried(live,start) or not _open(live,start): return
	var roll:=WorldGen._hash2(live.gen._seed+live.world._day,start.x,start.z)
	var kind:=''
	var key:=''
	for i in 2:
		var species:String=KINDS[(roll+i)%2]
		if present.has(species): continue
		key='cave/%d/%d/%s' % [start.x>>5,start.z>>5,species]
		if live.state.get('dead/'+key,-1)!=live.world._day:
			kind=species
			break
	if kind.is_empty(): return
	_sample(live,p)
	if _lit(p): return
	# Flood only connected dry, walkable feet cells. Never sample a pocket
	# through a wall. Include the high side's headroom when stepping.
	var queue:Array[Vector3i]=[start]
	var seen:={start:true}
	var choices:Array[Vector3]=[]
	var cursor:=0
	while cursor<queue.size() and cursor<240:
		var c:=queue[cursor]
		cursor+=1
		var q:=Vector3(c)+Vector3(.5,0,.5)
		if q.distance_squared_to(p)>=49 and not _lit(q) and _buried(live,c) and live.clear_body(q,.46):
			choices.append(q)
		for dir in DIRECTIONS:
			var n:Vector3i=c+dir
			if seen.has(n) or n.distance_squared_to(start)>100 or _region(live,n).is_empty(): continue
			for dy in [0,1,-1]:
				var step:Vector3i=n+Vector3i.UP*dy
				if step.y<1 or absi(step.y-start.y)>2 or not _open(live,step): continue
				var low:=c if dy>0 else step
				if dy!=0 and live.world.get_block_world(low.x,low.y+2,low.z)!=B.AIR: continue
				if not seen.has(step):
					seen[step]=true
					queue.append(step)
				break
	if choices.is_empty(): return
	for j in choices.size():
		var q:=choices[(roll+j)%choices.size()]
		if _occupied(live,q): continue
		live.add_actor(key,'enemy',kind,q)
		ready=live.clock+14
		return

func _occupied(live,q:Vector3)->bool:
	if live.old_mines.cart and Vector3i(q.floor())==live.old_mines.cart_cell: return true
	for a in live.actors.values():
		if a.node.position.distance_squared_to(q)<9: return true
	return false
