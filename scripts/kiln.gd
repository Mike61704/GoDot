extends RefCounted
# Jobs live alongside the slots they debit, not in the streamed scene.
const PRODUCTS={
	Blocks.Id.LOG:301,352:353,354:355,541:351,
	Blocks.Id.SAND:Blocks.Id.GLASS,313:Blocks.Id.BRICK,Blocks.Id.COBBLESTONE:Blocks.Id.SMOOTH_STONE,
}
const FUELS=[Blocks.Id.LOG,Blocks.Id.PLANKS,300,301]
const Audio=preload('res://scripts/play_audio.gd')

static func _duration(ingredient:int)->float:
	return 12.0 if ingredient==Blocks.Id.LOG else 8.0

static func load_jobs(saved:Variant)->Dictionary:
	var jobs:={}
	if not saved is Dictionary: return jobs
	for key in saved:
		if not key is String or key.strip_edges().is_empty(): continue
		var job=saved[key]
		if not job is Dictionary or not _valid_job(job): continue
		var ingredient:=int(job.input)
		jobs[key]={"input":ingredient,"fuel":int(job.fuel),"output":PRODUCTS[ingredient],
			"remaining":float(job.remaining),"duration":_duration(ingredient)}
	return jobs

static func _valid_job(job:Dictionary)->bool:
	# JSON decodes item IDs as floats. Never truncate a fractional ID into a recipe.
	for field in ['input','fuel','output','remaining','duration']:
		var value=job.get(field)
		if not (value is int or value is float) or not is_finite(value): return false
	for field in ['input','fuel','output']:
		var id=job[field]
		if id<=0 or id>2147483647 or id!=int(id): return false
	var ingredient:=int(job.input)
	return PRODUCTS.has(ingredient) and int(job.fuel) in FUELS and job.output==PRODUCTS[ingredient] \
		and job.duration==_duration(ingredient) and job.remaining>=0 and job.remaining<=job.duration

static func status(live,key:String)->Dictionary:
	var job=live.world._inventory.kilns.get(key,{})
	return {"input":int(job.get('input',0)),"fuel":int(job.get('fuel',0)),
		"output":int(job.get('output',0)),"remaining":float(job.get('remaining',0)),
		"duration":float(job.get('duration',0))}

static func valid(live,key:String)->bool:
	var record:Array=live.decor.records.get(key,[])
	return not record.is_empty() and int(record[0])==505

static func start(live,key:String,ingredient:int,fuel:int)->String:
	var inv=live.world._inventory
	if not valid(live,key): return 'Furnace unavailable'
	if inv.is_creative(): return 'Switch to Survival to use fuel'
	if inv.kilns.has(key): return 'Finish and collect the previous batch first'
	if not PRODUCTS.has(ingredient) or not inv.has(ingredient): return 'Choose an ingredient you have'
	if not fuel in FUELS or not inv.has(fuel,2 if ingredient==fuel else 1): return 'Choose separate fuel'
	var before=inv.snapshot_slots()
	if not inv.remove(ingredient) or not inv.remove(fuel):
		inv.restore_slots(before)
		return 'Missing ingredient or fuel'
	var seconds:=_duration(ingredient)
	inv.kilns[key]={"input":ingredient,"fuel":fuel,"output":PRODUCTS[ingredient],"remaining":seconds,"duration":seconds}
	live.save()
	var rec:Array=live.decor.records[key]
	if live.field: Audio.emit(live.field,'workshop.furnace_ignite',Vector3(rec[1],rec[2],rec[3]))
	return ''

static func tick(live,dt:float)->void:
	var inv=live.world._inventory
	var finished:=false
	for key in inv.kilns:
		var job:Dictionary=inv.kilns[key]
		if job.remaining<=0: continue
		job.remaining=maxf(0.0,job.remaining-dt)
		inv.mark_dirty()
		if job.remaining==0: finished=true
	if finished: live.save()

static func claim(live,key:String)->String:
	var inv=live.world._inventory
	if not valid(live,key) or not inv.kilns.has(key): return 'Nothing to collect'
	if inv.is_creative(): return 'Switch to Survival to collect'
	var job:=status(live,key)
	if job.remaining>0: return 'Still burning'
	if inv.add(job.output)!=1: return 'Inventory full'
	inv.kilns.erase(key)
	live.save()
	if live.field: Audio.emit(live.field,'trade.pickup')
	return ''
