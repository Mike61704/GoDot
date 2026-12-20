extends SceneTree
func _initialize():
	var live=preload('res://tests/homestead_test.gd').Farm.new()
	var inv=live.world._inventory
	inv.ensure_ready()
	live.decor.records.a[0]=505
	inv.add(6,2)
	var kiln=load('res://scripts/kiln.gd')
	assert(kiln!=null,'No timed furnace')
	assert(kiln.start(live,'a',6,6)=='')
	assert(not inv.has(301) and not inv.has(6))
	var home=preload('res://scripts/homestead.gd')
	assert(home.has_contents(live,'a'),'protect burning furnace')
	kiln.tick(live,3.0)
	assert(kiln.claim(live,'a')!='')
	var data=JSON.parse_string(JSON.stringify(inv.save_data()))
	var mixed=data.duplicate(true)
	var jobs:Dictionary=mixed.kilns
	jobs['bad']=[]
	jobs['empty']={}
	jobs[42]=jobs.a
	jobs['']=jobs.a
	for field in ['input','fuel','output','remaining','duration']:
		var missing=jobs.a.duplicate()
		missing.erase(field)
		jobs['missing_'+field]=missing
		for value in [null,{},true,'6',-1,9999,INF,NAN]:
			var invalid=jobs.a.duplicate()
			invalid[field]=value
			jobs[str(jobs.size())]=invalid
	jobs['wrong_product']=jobs.a.merged({'output':353},true)
	jobs['fraction']=jobs.a.merged({'fuel':6.5},true)
	jobs['ready']={'input':352,'fuel':300,'output':353,'remaining':0,'duration':8}
	inv.load_data(mixed)
	assert(inv.kilns.size()==2 and inv.kilns.has('a') and inv.kilns.has('ready'),'Discard invalid jobs independently')
	kiln.tick(live,0.5)
	assert(inv.kilns.a.remaining==8.5 and inv.kilns.ready.remaining==0)
	var legacy=data.duplicate(true)
	legacy.erase('kilns')
	inv.load_data(legacy)
	assert(inv.kilns.is_empty())
	inv.load_data(data)
	assert(kiln.status(live,'a').remaining>0 and kiln.status(live,'a').remaining<kiln.status(live,'a').duration)
	kiln.tick(live,20.0)
	assert(not inv.has(301) and kiln.start(live,'a',6,6)!='')
	inv.add(2,5000)
	assert(kiln.claim(live,'a')!='' and kiln.status(live,'a').output==301)
	inv.remove(2,inv.count_of(2))
	assert(kiln.claim(live,'a')=='' and inv.count_of(301)==1)
	assert(kiln.claim(live,'a')!='' and inv.count_of(301)==1)
	inv.free()
	print('KILN_OK')
	quit()
