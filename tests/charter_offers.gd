extends 'res://tests/writ_ledger.gd'

func desk() -> Dictionary:
	return {town=TOWN,node=live.writs.boards(live,TOWN)[0],royal=false}

func run():
	root.size=Vector2i(1280,720)
	await boot()
	await reach(board,2.1,'notice board')
	var src:=desk()
	if not live.writs.has_method('offers'):
		print('CHARTER_FAIL only one board notice, no tier selection')
		quit(1)
		return
	var jobs=live.writs
	var day:int=w._day
	var decks=jobs.Charters
	var patterns:={}
	var last:=''
	for season in 15:
		var three:=[]
		for i in 3:
			var pick:String=decks.choose(decks.DECKS[0],[1337,TOWN,'board','',0],3*season+i)
			assert(pick!=last and pick not in three)
			three.append(pick)
			last=pick
		patterns[str(three)]=true
	if patterns.size()<3:
		print('CHARTER_FAIL rigid three-week repeat')
		quit(1)
		return
	var original:Array=jobs.offers(live,src)
	assert(original[0]==jobs.offer(live,src))
	var prior_set:={}
	var pool:={}
	for cycle in 6:
		w._day=day+7*cycle
		var this_week:={}
		for tier in 4:
			var offers:Array=jobs.offers(live,src,tier)
			assert(offers.size()>=2)
			for q in offers:
				if not q.has('channel'): continue
				assert(jobs.valid(q) and q.tier==tier and q.channel=='board')
				assert(not this_week.has(q.kind) and not prior_set.has(q.kind))
				assert(int(q.id.get_slice('/',2))==cycle)
				assert(jobs.BOOK[q.kind].has('item')==(tier==3))
				this_week[q.kind]=true
				pool[q.kind]=true
		assert(this_week.size()>=8)
		prior_set=this_week
	assert(pool.size()>=20)
	assert('available' in jobs.accept(live,src,original.back()))
	w._day=day
	assert(jobs.offers(live,src)==original)
	var chosen:Dictionary=original[1]
	var forged:=chosen.duplicate(true)
	forged.kind=original.back().kind
	assert('available' in jobs.accept(live,src,forged))
	assert('Accepted' in jobs.accept(live,src,chosen))
	assert('available' in jobs.accept(live,src,chosen))
	assert(jobs.active(live).size()==1 and chosen not in jobs.offers(live,src))
	assert(live.state.wayfinder.track=='writ/'+chosen.id)
	await reboot()
	await reach(board,2.1,'notice board')
	jobs=live.writs
	var held:Dictionary=jobs.active(live)[chosen.id]
	assert(jobs.valid(held) and held.kind==chosen.kind)
	assert(jobs.matches(desk(),held) and not jobs.matches({royal=false,town=TOWN,channel='shop',key='smith'},held))
	var entry:Dictionary=jobs.BOOK[held.kind]
	var old:int=w._inventory.gold
	for need in entry.needs: w._inventory.add(need[0],need[1])
	assert('Received' in jobs.deliver(live,desk(),held))
	assert('Already' in jobs.deliver(live,desk(),held) and w._inventory.gold==old+entry.gold)
	for q in jobs.offers(live,desk()): assert(q.id!=held.id)
	await stop_world()
	print('CHARTER_OFFERS_OK distinct=',pool.size())
	quit()
