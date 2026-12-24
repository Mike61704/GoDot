extends SceneTree
const Live=preload('res://scripts/living_world.gd')
const Places=preload('res://tests/settlement_variety.gd')
const Sites=preload('res://scripts/realm_sites.gd')
const Path=preload('res://scripts/hollow_path.gd')
const S=preload('res://scripts/writ_sites.gd')

func _initialize(): run.call_deferred()

func signed_clues() -> bool:
	var service=preload('res://scripts/writs.gd').new()
	var top:=[-21.5,93,-17.5]
	var bottom:=[-21.5,50,-17.5]
	var job:Dictionary={route=[top,bottom],trail=[top,bottom],kind='collier',stage=2,cursor=0}
	var errors:=0
	for type in ['hollow','lost','vault','brood']:
		job.field=type
		if type=='brood': job.stage=0
		var clue:String=service.field.clue(job)
		if 'X -22' not in clue or 'Z -18' not in clue:
			print('WRIT_SIGNED_MISMATCH ',type,' ',clue)
			errors+=1
	return errors==0

func run():
	if not signed_clues():
		quit(1)
		return
	var levels:={}
	for seed_value in [1337,42,271828,2026,861,1]:
		var w=Places.RegionWorld.new()
		root.add_child(w)
		w.add_child(w.player)
		w.add_child(w._inventory)
		var gen:=WorldGen.new()
		gen._setup(seed_value)
		var site:=Sites.plan(gen,0,0)
		var base:=Vector3(site.center)+Vector3(.5,1,.5)
		var rd:=WorldGen.generate_region(seed_value,0,0)
		w.regions[Vector2i.ZERO]=rd
		w.player.position=base+Vector3.UP*.85
		var live=Live.new()
		w.add_child(live)
		live.set_physics_process(false)
		live.gen=gen
		live.populate(base)
		await physics_frame
		var before:=hash(rd.blocks)
		var q:Dictionary={id='royal/toll',origin=S.pack(base),stage=0}
		var start:=Time.get_ticks_usec()
		var route:=Path.assign(live,q)
		print('HOLLOW_SITE seed=',seed_value,' pair=',route,' length=',q.trail.size(),' us=',Time.get_ticks_usec()-start)
		assert(not route.is_empty())
		assert(hash(rd.blocks)==before and route==Path.assign(live,q))
		# A different pair sharing the old bell would strand a recovered pack.
		var at:=S.pos(route[0])
		var other:=[route[0],S.pack(S.pos(route[1])-Vector3.UP*4)]
		live.state.bell_links={str(at):other}
		var reroute:=Path.assign(live,q)
		if reroute.is_empty() or S.pos(reroute[0]).distance_to(at)<5:
			print('HOLLOW_BELL_CONFLICT ',other,' vs ',reroute)
			quit(1)
			return
		live.state.bell_links={str(at):route.duplicate(true)}
		assert(route==Path.assign(live,q))
		if seed_value==1337:
			# A settlement-only legacy cell has no underground payload. Never
			# invent a descent there or leave the week's board empty.
			var home:=Vector2i(1,0)
			var empty:=PackedByteArray()
			empty.resize(rd.blocks.size())
			w.regions[home]={blocks=empty,heightmap=rd.heightmap.duplicate(),sites53=false}
			var post:=Node3D.new()
			w.add_child(post)
			post.position=base+Vector3.RIGHT*256
			var source:={royal=false,node=post,town=str(home)+'/'}
			for i in live.writs.LOCAL.size():
				w._day=1+i*7
				if live.writs.local_kind(1337,home,w._day)=='collier': break
			var local:Dictionary=live.writs.offer(live,source)
			if local.is_empty() or not live.writs.valid(local) or local.has('field'):
				print('HOLLOW_EMPTY_WEEK ',w._day,' ',local.get('kind'))
				quit(1)
				return
			assert(local.kind!=live.writs.local_kind(1337,home,w._day+7))
			assert(local.kind!=live.writs.local_kind(1337,home,w._day-7))
			var alternate:={id='royal/toll',kind='toll',origin=S.pack(post.position),stage=0}
			var nearby:=Path.assign(live,alternate)
			if nearby.is_empty() or S.region(S.pos(nearby[0]))!=Vector2i.ZERO:
				print('HOLLOW_NO_ALTERNATE')
				quit(1)
				return
			assert(hash(rd.blocks)==before)
		levels[route[1][1]]=true
		w.free()
	assert(levels.size()>1)
	print('HOLLOW_SITES_OK')
	quit()
