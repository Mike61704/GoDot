extends RefCounted
# Jobs live alongside the slots they debit, not in the streamed scene.
const PRODUCTS={
	Blocks.Id.LOG:301,352:353,354:355,541:351,
	Blocks.Id.SAND:Blocks.Id.GLASS,313:Blocks.Id.BRICK,Blocks.Id.COBBLESTONE:Blocks.Id.SMOOTH_STONE,
}
const METALS={Blocks.Id.IRON_ORE:302,Blocks.Id.GOLD_ORE:303,307:302,308:303,638:309,302:310}
const METAL_FUELS=[Blocks.Id.COAL_ORE,300,301]
const FUELS=[Blocks.Id.LOG,Blocks.Id.PLANKS,300,301]
const Audio=preload('res://scripts/play_audio.gd')

const MAX_BATCH=64

static func _station(live,key:String)->int:
	var record=live.decor.records.get(key)
	if not record is Array or record.is_empty(): return 0
	# JSON restores furnishing IDs as floats; Array.has requires the same type.
	var id = record[0]
	if (id is int or id is float) and (id == 505 or id == 637): return int(id)
	return 0

static func products(live,key:String)->Dictionary:
	match _station(live,key):
		505: return PRODUCTS
		637: return METALS
	return {}

static func fuels(live,key:String)->Array:
	match _station(live,key):
		505: return FUELS
		637: return METAL_FUELS
	return []

static func duration(ingredient:int,count:int)->float:
	if METALS.has(ingredient): return 2.0*count
	return (12.0 if ingredient==Blocks.Id.LOG else 8.0)*count

static func load_jobs(saved:Variant)->Dictionary:
	var jobs:={}
	if not saved is Dictionary: return jobs
	for key in saved:
		if not key is String or key.strip_edges().is_empty(): continue
		var job=saved[key]
		if not job is Dictionary or not _valid_job(job): continue
		var ingredient:=int(job.input)
		jobs[key]={"input":ingredient,"fuel":int(job.fuel),"output":int(job.output),
			"remaining":float(job.remaining),"duration":float(job.duration),"count":int(job.get("count",1))}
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
	var count=job.get('count',1)
	if not (count is int or count is float) or not is_finite(count): return false
	if count<1 or count>MAX_BATCH or count!=int(count): return false
	var metal:=METALS.has(ingredient)
	if metal and not job.has('count'): return false
	var recipes:=METALS if metal else PRODUCTS
	if int(job.fuel) not in (METAL_FUELS if metal else FUELS): return false
	return recipes.get(ingredient)==job.output \
		and job.duration==duration(ingredient,int(count)) and job.remaining>=0 and job.remaining<=job.duration

# A paid job stays on its tile when a stale furnishing save needs repair.
static func required_station(inv,key:String)->int:
	if not inv or not inv.kilns.has(key): return 0
	var job:Dictionary=inv.kilns[key]
	if METALS.has(job.input): return 637
	if PRODUCTS.has(job.input): return 505
	return 0

static func replacement(inv,key:String,record:Array)->String:
	if record.is_empty(): return ''
	var required:=required_station(inv,key)
	if record[0]==505 and required==637: return 'Bloomery'
	if record[0]==637 and required==505: return 'Furnace'
	return ''

static func status(live,key:String)->Dictionary:
	var job=live.world._inventory.kilns.get(key,{})
	return {"count":int(job.get("count",0)),"input":int(job.get('input',0)),"fuel":int(job.get('fuel',0)),
		"output":int(job.get('output',0)),"remaining":float(job.get('remaining',0)),
		"duration":float(job.get('duration',0))}

static func valid(live,key:String)->bool:
	return not products(live,key).is_empty()

static func _units_per_fuel(ingredient:int)->int:
	# Steel consumes one carbon fuel for each iron ingot.
	return 4 if METALS.has(ingredient) and ingredient!=302 else 1

static func fuel_cost(ingredient:int,count:int)->int:
	return ceili(float(count)/_units_per_fuel(ingredient))

static func max_batch(live,key:String,ingredient:int,fuel:int)->int:
	var inv=live.world._inventory
	if inv.is_creative() or inv.kilns.has(key): return 0
	if not products(live,key).has(ingredient) or fuel not in fuels(live,key): return 0
	var stock:int=inv.count_of(ingredient)
	# When charring logs with logs, reserve a second log for each output.
	if ingredient==fuel: return mini(MAX_BATCH,stock >> 1)
	return mini(MAX_BATCH,mini(stock,inv.count_of(fuel)*_units_per_fuel(ingredient)))

static func start(live,key:String,ingredient:int,fuel:int,count:int=1)->String:
	var inv=live.world._inventory
	if not valid(live,key): return 'Furnace unavailable'
	if inv.is_creative(): return 'Switch to Survival to use fuel'
	if inv.kilns.has(key): return 'Finish and collect the previous batch first'
	var recipes:=products(live,key)
	if count<1 or count>MAX_BATCH: return 'Choose 1 to 64 items'
	if not recipes.has(ingredient) or not inv.has(ingredient,count): return 'Choose an ingredient you have'
	if count>max_batch(live,key,ingredient,fuel): return 'Choose separate fuel'
	var before=inv.snapshot_slots()
	if not inv.remove(ingredient,count) or not inv.remove(fuel,fuel_cost(ingredient,count)):
		inv.restore_slots(before)
		return 'Missing ingredient or fuel'
	var seconds:=duration(ingredient,count)
	inv.kilns[key]={"count":count,"input":ingredient,"fuel":fuel,"output":recipes[ingredient],
		"remaining":seconds,"duration":seconds}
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
	if products(live,key).get(job.input)!=job.output: return 'Wrong station'
	if job.remaining>0: return 'Still burning'
	var before=inv.snapshot_slots()
	if inv.add(job.output,job.count)!=job.count:
		inv.restore_slots(before)
		return 'Inventory full'
	inv.kilns.erase(key)
	live.save()
	if live.field: Audio.emit(live.field,'trade.pickup')
	return ''
