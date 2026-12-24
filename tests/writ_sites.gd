extends SceneTree
## Test real generated fittings (not the furniture catalogue), including older layouts.
const Live=preload('res://scripts/living_world.gd')
const Places=preload('res://tests/settlement_variety.gd')
const Sites=preload('res://scripts/realm_sites.gd')

func _initialize(): run.call_deferred()

func run():
	var gen:=WorldGen.new()
	gen._setup(1337)
	var cells:={}
	for i in 10000:
		var cell:=Vector2i(i%100-50,floori(i/100.0)-50)
		if cell==Vector2i.ZERO: continue
		var plan:=Sites.plan(gen,cell.x,cell.y)
		if not plan.get('town',false) and not plan.get('hamlet',false): continue
		var kind:='hamlet' if plan.get('hamlet',false) else ('city' if plan.get('city',false) else ('keep' if plan.keep else 'town'))
		cells[kind]=cell
		if cells.size()==4: break
	assert(cells.size()==4)
	for kind in ['hamlet','city','town','keep','legacy']:
		var cell:Vector2i=cells['keep' if kind=='legacy' else kind]
		var w=Places.RegionWorld.new()
		root.add_child(w)
		w.add_child(w.player)
		w.add_child(w._inventory)
		var site:=Sites.plan(gen,cell.x,cell.y)
		if kind=='legacy':
			var old=Places.fixture()
			site.erase('variety')
			site.erase('expansion')
			old.build(site,old.blocks,old.hm)
			w.regions[cell]={blocks=old.blocks,heightmap=old.hm}
		else: w.regions[cell]=WorldGen.generate_region(1337,cell.x,cell.y)
		var before:=hash(w.regions[cell].blocks)
		var base:=Vector3(site.center)+Vector3(256*cell.x+.5,1,256*cell.y+.5)
		w.player.position=base+Vector3.UP*.85
		var live=Live.new()
		w.add_child(live)
		live.set_physics_process(false)
		live.populate(base)
		await physics_frame
		await physics_frame
		var key:=str(cell)+'/'
		var posts:Array=live.writs.boards(live,key)
		assert(not posts.is_empty(),kind+' missing notices')
		for post in posts:
			var at:Vector3=post.global_position+post.global_basis.z*1.9
			var src:Dictionary=live.writs.nearby(live,at)
			assert(src.get('node')==post,kind+' blocked board '+str(at))
			assert(live.writs.nearby(live,at-post.global_basis.z*3.8).is_empty())
			assert(live.writs.offer(live,src).town==key)
			var bowl:Dictionary={town=key,id='site/bowl',origin=live.writs.coords(post.global_position),stage=0,kind='bowl'}
			assert(live.writs.Bowl.prepare(live,bowl),kind+' missing witnesses')
			assert(live.writs.valid(bowl))
			for field in ['brood','cache','lost','kin','signal','wake','sting','vigil']:
				var q:Dictionary={town=key,id='site/'+field,origin=live.writs.coords(post.global_position),stage=0}
				assert(live.writs.field.prepare(live,q,field),kind+' missing '+field)
				assert(live.writs.field.valid(q,field))
				print('FIELD_SITE ',kind,' ',field,' ',q.target)
		if site.keep:
			var king:Dictionary=live.actors.get(key+('city/king0' if kind=='city' else 'court/king'),{})
			assert(not king.is_empty(),kind+' has no audience')
			var approach:Vector3=king.node.position+Vector3(0,-1 if kind=='city' else 0,-2)
			assert(live.unobstructed(approach+Vector3.UP*.55,king.node.position+Vector3.UP*1.35),kind+' blocked audience')
			assert(live.actors.values().any(func(a): return a.get('title')=='Knight'))
		assert(hash(w.regions[cell].blocks)==before)
		print('WRIT_SITE ',kind,' ',cell,' boards=',posts.size())
		w.free()
	print('WRIT_SITES_OK')
	quit()
