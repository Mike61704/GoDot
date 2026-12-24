extends 'res://tests/settlement_variety.gd'

# Natural site rolls; uniform foundation removes differences from terrain,
# absolute position, materials, roofing and the neighbouring countryside.
const SAMPLE={
	'hamlet':Rect2i(-11,-10,23,21),
	'market':Rect2i(-19,-10,39,7),
	'streets':Rect2i(-19,-10,39,7),
	'keep':Rect2i(3,4,17,13),
	'city':Rect2i(-46,-46,93,93),
}

func mask(s,area:Rect2i)->PackedByteArray:
	var key:=PackedByteArray()
	for z in range(area.position.y,area.end.y):
		for x in range(area.position.x,area.end.x):
			key.append(int(Blocks.is_solid(block(s,x,1,z)))+2*int(Blocks.is_solid(block(s,x,2,z))))
	return key

func build_site(plan):
	var s=fixture()
	plan.center=CENTER
	s.build(plan,s.blocks,s.hm)
	return s

func run():
	var totals:={}
	for seed_id in [51708,1337,-251]:
		var gen:=WorldGen.new()
		gen._setup(seed_id)
		var results:={}
		for x in range(-18,19):
			for z in range(-18,19):
				var plan:=Sites.plan(gen,x,z)
				if not plan.has('district_seed') or plan.get('prototype',false): continue
				var kinds:Array=['hamlet'] if plan.get('hamlet',false) else (['city'] if plan.get('city',false) else (['streets','keep'] if plan.keep else ['market']))
				var fresh=build_site(plan)
				var old=build_site(Sites.plan(gen,x,z,Sites.STONEWORK))
				for kind in kinds:
					if not results.has(kind):
						var again=build_site(Sites.plan(gen,x,z))
						check(again.blocks==fresh.blocks and again.hm==fresh.hm,'Changed on regeneration: '+kind)
						results[kind]={count=0,before={},after={},changes=[]}
					var r:Dictionary=results[kind]
					r.count+=1
					var key:=mask(fresh,SAMPLE[kind])
					r.after[key]=true
					var before:=mask(old,SAMPLE[kind])
					r.before[before]=true
					var different:=0
					for j in key.size(): different+=int(key[j]!=before[j])
					r.changes.append(different)
					if not totals.has(kind): totals[kind]={}
					totals[kind][key]=true
		for kind in SAMPLE:
			if not results.has(kind):
				check(false,'Missing '+kind)
				continue
			var r:Dictionary=results[kind]
			r.changes.sort()
			var median:int=r.changes[r.count>>1]
			print('SHIRE_WALK ',seed_id,' ',kind,' sites=',r.count,' old=',r.before.size(),' new=',r.after.size(),' median_changed_cells=',median)
			check(median>=12,'Same walk in '+kind+' seed '+str(seed_id))
			check(r.after.size()>=ceili(r.count*.8),'Too many repeats in '+kind+' seed '+str(seed_id))
	for kind in totals: print('SHIRE_DISTINCT ',kind,' ',totals[kind].size())
	if not errors: print('SHIRE_SURVEY_OK')
	quit(int(errors!=0))
