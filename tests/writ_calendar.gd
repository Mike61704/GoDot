extends 'res://tests/writ_ledger.gd'
## Exercise the real board resolver over a full rotation; don't just compare
## the array indices. Keep an old notice active over the wrap and a reboot.
func run():
	root.size=Vector2i(1280,720)
	var rotations:=[]
	for seed_value in [1337,42,2026]:
		await boot_seed(seed_value)
		var town=live.writs.boards(live,TOWN)[0]
		var src:Dictionary={town=TOWN,node=town,royal=false}
		var names:=[]
		var shape:=hash(w.regions[Vector2i.ZERO].blocks)
		for i in live.writs.LOCAL.size():
			w._day=1+7*i
			var q:Dictionary=live.writs.offer(live,src)
			assert(live.writs.valid(q) and q.kind not in names,str([seed_value,i,q.get('kind'),names]))
			assert(live.writs.valid(JSON.parse_string(JSON.stringify(q))))
			assert(q.kind==live.writs.local_kind(seed_value,Vector2i.ZERO,w._day))
			if q.has('contact'): assert(live.actors.has(q.contact))
			names.append(q.kind)
			w._day+=6
			assert(live.writs.offer(live,src)==q)
		print('CALENDAR_DECK ',seed_value,' ',names)
		rotations.append(names.front())
		assert(names.size()>=12 and hash(w.regions[Vector2i.ZERO].blocks)==shape)
		var issuer:Dictionary={town=TOWN,key=TOWN+'court/king',node=live.actors[TOWN+'court/king'].node,royal=true}
		for kind in live.writs.ROYAL:
			var order:Dictionary=live.writs.offer(live,issuer)
			assert(live.writs.valid(order) and order.kind==kind,kind+' '+str(seed_value))
			if kind=='sealbreak' and order.tier>2:
				print('CALENDAR_EARLY_TIER ',seed_value,' first T',order.tier)
				quit(1)
				return
			if kind=='toll':
				live.state.bell_links={'first':order.route.duplicate(true)}
				if S.available(live,S.pos(order.route[0]),'royal/fires'):
					print('CALENDAR_SAVED_BELL_COLLISION')
					quit(1)
					return
			if kind=='witness': assert(S.pos(order.route[1]).distance_to(S.pos(live.state.bell_links.first[1]))>7)
			if kind=='assize': assert(order.tier==5)
			w._inventory.rewards['writ/'+order.id]=true
		await stop_world()
	assert(rotations.any(func(name): return name!=rotations.front()))
	folder+='-wrap'
	await boot()
	var held:=await open_job('cache')
	var before:=held.duplicate(true)
	w._day+=live.writs.LOCAL.size()*7
	assert(w._save_player() and live.try_save())
	await reboot()
	assert(live.state.writs[held.id].route==before.route)
	await reach(board,2.1,'notice board')
	await use_action()
	var sheet=live.get_node('CharacterSheet')
	var src:Dictionary=sheet.journal.source
	var extra:Dictionary=live.writs.offer(live,src)
	if extra.is_empty():
		print('CALENDAR_EMPTY_WRAP ',held.id,' on day ',w._day)
		quit(1)
		return
	assert(extra.kind!=held.kind and extra.id!=held.id)
	w._day+=7
	assert('no longer' in live.writs.accept(live,src,extra))
	assert(live.writs.offer(live,src).kind!=extra.kind and live.state.writs.size()==1)
	# Consecutive blocked sites must not yield the same emergency posting.
	var previous:=''
	for i in live.writs.LOCAL.size()+1:
		var index:int=i%live.writs.LOCAL.size()
		var kind:String=live.writs.LOCAL[index]
		var spare:Dictionary=live.writs.substitute(live,'local/'+TOWN+str(i),kind,TOWN,board)
		assert(spare.kind not in [kind,previous,live.writs.LOCAL[index-1],live.writs.LOCAL[(index+1)%live.writs.LOCAL.size()]])
		previous=spare.kind
	await press(KEY_ESCAPE)
	await stop_world()
	print('WRIT_CALENDAR_OK')
	quit()

func boot_seed(seed_value:int):
	w=load('res://scenes/world.tscn').instantiate()
	w.world_seed=seed_value
	w.save_root=folder
	w.load_radius=0
	root.add_child(w)
	current_scene=w
	for i in 400:
		await physics_frame
		if w._living.initialized and w.player.is_on_floor(): break
	live=w._living
	assert(w._inv_loaded and live.initialized)
	w._inventory.set_creative(false)
	base=Vector3(live.Sites.plan(live.gen,0,0).center)+Vector3(.5,1,.5)
	live.populate(base)
	await physics_frame
