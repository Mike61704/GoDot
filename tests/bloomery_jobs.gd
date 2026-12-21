extends SceneTree

const Kiln=preload('res://scripts/kiln.gd')
const B=Blocks.Id

func _initialize():
	var live=preload('res://tests/homestead_test.gd').Farm.new()
	var inv=live.world._inventory
	inv.ensure_ready()
	live.decor.records.a[0]=637
	live.decor.records.b[0]=505
	inv.add(307)
	inv.add(300)
	assert(Kiln.start(live,'a',307,300)=='','Bloomery accepts merchant iron ore')
	Kiln.tick(live,1.0)
	inv.load_data(JSON.parse_string(JSON.stringify(inv.save_data())))
	assert(Kiln.claim(live,'a')!='')
	Kiln.tick(live,1.0)
	assert(Kiln.claim(live,'a')=='' and inv.count_of(302)==1)
	assert(Kiln.claim(live,'a')!='' and inv.count_of(302)==1)
	var legacy={'input':352,'fuel':300,'output':353,'remaining':0,'duration':8}
	var saved={'b':legacy,'a':{'input':308,'fuel':301,'output':303,'remaining':0,'duration':10,'count':5}}
	for bad in [0,65,-1,1.5,true,null,'1',{},NAN,INF]:
		saved[str(saved.size())]=legacy.merged({'count':bad})
	saved['missing_count']={'input':308,'fuel':300,'output':303,'remaining':0,'duration':2}
	saved['wood']=saved.a.merged({'fuel':B.LOG},true)
	saved['wrong']=saved.a.merged({'output':302},true)
	saved['short']=saved.a.merged({'duration':2},true)
	inv.kilns=Kiln.load_jobs(saved)
	assert(inv.kilns.size()==2 and inv.kilns.has('a') and inv.kilns.has('b'),'Keep batch and legacy jobs only')
	assert(Kiln.status(live,'b').count==1 and Kiln.claim(live,'b')=='')
	live.decor.records.a[0]=505
	assert(Kiln.claim(live,'a')!='' and not inv.has(303))
	live.decor.records.a[0]=637
	inv.add(303,62)
	inv.add(B.STONE,5000)
	var before=inv.snapshot_slots()
	assert(Kiln.claim(live,'a')=='Inventory full' and inv.snapshot_slots()==before)
	assert(Kiln.status(live,'a').count==5)
	inv.remove(B.STONE,inv.count_of(B.STONE))
	assert(Kiln.claim(live,'a')=='' and inv.count_of(303)==67)
	inv.add(B.LOG,7)
	assert(Kiln.max_batch(live,'b',B.LOG,B.LOG)==3)
	assert(Kiln.start(live,'b',B.LOG,B.LOG,4)!='' and inv.count_of(B.LOG)==7)
	assert(Kiln.start(live,'b',B.LOG,B.LOG,3)=='' and inv.count_of(B.LOG)==1)
	Kiln.tick(live,36)
	assert(Kiln.claim(live,'b')=='' and inv.count_of(301)==3)
	inv.free()
	_metal_batches()

func _metal_batches():
	var live=preload('res://tests/homestead_test.gd').Farm.new()
	var inv=live.world._inventory
	inv.ensure_ready()
	live.decor.records.a[0]=637
	live.decor.records.b[0]=505
	assert(Kiln.products(live,'a')=={B.IRON_ORE:302,B.GOLD_ORE:303,307:302,308:303,638:309,302:310})
	assert(Kiln.products(live,'b')==Kiln.PRODUCTS and Kiln.products(live,'missing').is_empty())
	assert(Kiln.fuels(live,'b')==Kiln.FUELS and Kiln.fuels(live,'missing').is_empty())
	assert(Kiln.fuel_cost(638,4)==1 and Kiln.fuel_cost(638,5)==2)
	assert(Kiln.fuel_cost(302,5)==5 and Kiln.fuel_cost(B.SAND,5)==5)
	inv.add(B.IRON_ORE,80)
	inv.add(B.COAL_ORE,2)
	inv.add(B.LOG,2)
	assert(Kiln.max_batch(live,'a',B.IRON_ORE,B.COAL_ORE)==8,'One fuel fires four ore')
	var before=inv.snapshot_slots()
	for count in [-1,0,9,65]:
		assert(Kiln.start(live,'a',B.IRON_ORE,B.COAL_ORE,count)!='')
	assert(Kiln.start(live,'a',B.IRON_ORE,B.LOG)!='')
	assert(Kiln.start(live,'a',B.LOG,B.LOG)!='')
	assert(Kiln.start(live,'b',B.IRON_ORE,B.LOG)!='')
	assert(inv.snapshot_slots()==before and inv.kilns.is_empty() and live.saves==0)
	assert(Kiln.start(live,'a',B.IRON_ORE,B.COAL_ORE,5)=='')
	assert(inv.count_of(B.IRON_ORE)==75 and not inv.has(B.COAL_ORE))
	Kiln.tick(live,3.5)
	var path:='user://bloomery_jobs_%d.json'%OS.get_process_id()
	assert(inv.save_to_disk(path))
	inv.kilns.clear()
	assert(inv.load_from_disk(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var job:=Kiln.status(live,'a')
	assert(job.count==5 and job.remaining==6.5 and job.duration==10)
	inv.add(301,20)
	assert(Kiln.start(live,'a',B.IRON_ORE,301,5)!='' and inv.count_of(301)==20)
	Kiln.tick(live,7)
	assert(Kiln.claim(live,'a')=='' and inv.count_of(302)==5)
	assert(Kiln.max_batch(live,'a',B.IRON_ORE,301)==64)
	assert(Kiln.start(live,'a',B.IRON_ORE,301,65)!='')
	assert(Kiln.start(live,'a',B.IRON_ORE,301,64)=='')
	Kiln.tick(live,128)
	assert(Kiln.claim(live,'a')=='' and inv.count_of(302)==69 and inv.count_of(301)==4)
	for fuel in [301,300,B.COAL_ORE]:
		if fuel!=301: inv.add(fuel,4)
		assert(Kiln.max_batch(live,'a',302,fuel)==4)
		assert(Kiln.start(live,'a',302,fuel,5)!='')
		assert(Kiln.start(live,'a',302,fuel,4)=='' and not inv.has(fuel))
		Kiln.tick(live,8)
		assert(Kiln.claim(live,'a')=='')
	assert(inv.count_of(310)==12 and inv.count_of(302)==57)
	inv.free()
	print('BLOOMERY_JOBS_OK')
	quit()
