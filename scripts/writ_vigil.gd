extends RefCounted
## Never write terrain for a job. Only acknowledge the player's own ordinary
## garden and torch placements; both remain part of the world afterwards.
const S=preload('res://scripts/writ_sites.gd')
const P=preload('res://scripts/writ_props.gd')
const B=Blocks.Id

static func clear_plot(live,p:Vector3,tree:bool) -> bool:
	var c:=Vector3i(p.floor())
	if not S.diggable(live,p): return false
	# Preserve a clean ray to the soil from the south, even in tall grass.
	if live.world.get_block_world(c.x,c.y,c.z+1)!=B.AIR: return false
	var torches=live.world.get('_torch_cells')
	if torches is Dictionary and torches.has(c): return false
	if not tree: return true
	if live.world.get_block_world(c.x,c.y-1,c.z) not in [B.GRASS,B.DIRT]: return false
	for off:Vector3i in WorldGen.tree_shape(WorldGen._hash2(live.gen._seed,c.x,c.z)):
		var at:=c+off
		if live.world.get_block_world(at.x,at.y,at.z)!=B.AIR: return false
		if torches is Dictionary and torches.has(at): return false
	return true

static func prepare(live,q:Dictionary) -> Array:
	var path:=[]
	var center:=S.pos(q.origin)
	for i in 2:
		for j in 24:
			var at:=S.meadow(live,q,center,32 if not i else 14,70 if not i else 30,80+i*30+j)
			if at==Vector3.INF or not clear_plot(live,at,i==0): continue
			path.append(S.pack(at))
			center=at
			break
		if path.size()<=i: return []
	return path

static func done(live,q:Dictionary) -> bool:
	var c:=Vector3i(S.pos(q.target).floor())
	if q.stage==1: return live.world._torch_cells.has(c)
	if live.world.get_block_world(c.x,c.y,c.z)==B.SAPLING: return true
	# The shortest grown trunk is three blocks. A loose log is not a tree.
	for dy in 3:
		if live.world.get_block_world(c.x,c.y+dy,c.z)!=B.LOG: return false
	return true

static func face(p:Vector3,at:Vector3) -> Vector3:
	# A grown tree is solid. Reach its near face, never through the trunk.
	var d:=(p-at)*Vector3(1,0,1)
	return at+Vector3.UP*.7+d*(.54/maxf(.54,maxf(absf(d.x),absf(d.z))))

static func repair(live,q:Dictionary) -> Array:
	var p:=S.pos(q.target)
	if done(live,q) or clear_plot(live,p,q.stage==0): return []
	for i in 16:
		var at:=S.meadow(live,q,p,5,28,201+i)
		if at==Vector3.INF or not clear_plot(live,at,q.stage==0): continue
		if at.distance_to(S.pos(q.route[1-int(q.stage)]))<8: continue
		var route:Array=q.route.duplicate(true)
		route[int(q.stage)]=S.pack(at)
		return route
	return []

static func dress(root:Node3D,tree:bool):
	for s in [-1,1]:
		var peg:=Vector3(.47*s,0,-.38)
		P.block(root,peg+Vector3.UP*.39,Vector3(.061,.78,.062),P.OAK)
		P.block(root,peg+Vector3.UP*.72,Vector3(.083,.20,.085),'fff4d8')
		P.block(root,peg+Vector3.UP*.66,Vector3(.09,.072,.094),'508555' if tree else P.BRASS)
		for i in 3:
			P.block(root,peg+Vector3(s*(.08+.08*i),.72-.035*i,.03*i),Vector3(.088,.118,.025),'fff4d8')
		for z in [-.41,0,.41]:
			P.block(root,Vector3(.43*s,.034,z),Vector3(.1,.056,.12),'dbceab')

static func hint(field,live,q:Dictionary,use:bool,bind:String) -> String:
	if not done(live,q): return 'Place a '+('sapling' if q.stage==0 else 'torch')+' between the white stakes • Use'
	var tree:bool=q.stage==0
	if use:
		var next:=S.pos(q.route[1] if tree else q.origin)
		field.advance(live,q,next,'Name recorded • Set a torch at the next stakes' if tree else 'Vigil kept • Take the ribbon to the board')
	return bind+('   Name the tree' if tree else '   Light the vigil • dedicate the flame')
