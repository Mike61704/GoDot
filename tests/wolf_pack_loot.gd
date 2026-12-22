extends 'res://tests/wolf_friend_test.gd'

const Store = preload('res://scripts/chest_store.gd')
const Packs = preload('res://scripts/trail_packs.gd')


func scan():
	live.clock += .5
	live.wolf_pack.tick(live,FEET)

func run():
	setup()
	await physics_frame
	live.add_actor(DEN,'animal','wolf',SITE)
	inv.add(312)
	friend.gear_hint(live,FEET,true)
	inv.add(Blocks.Id.STONE,5)
	inv.release_stack(0,false,SITE)
	inv.storage['1,2,3'] = [{'id':311,'count':6}]
	var bag := inv.snapshot_slots()
	var manual := inv.ground_stacks.duplicate(true)
	Packs.leave(inv,SITE,{311:5,'gold':2},true)
	Packs.leave(inv,SITE+Vector3.RIGHT*6,{311:1})
	Packs.leave(inv,SITE+Vector3.BACK*2,{312:4})
	Packs.leave(inv,SITE,{311:3})
	live.sync_packs(FEET)
	w.wall = true
	inv.set_creative(true)
	scan()
	check(inv.packs.size()==4 and not inv.storage.has(Store.WOLF),'Creative leaves packs alone')
	inv.set_creative(false)
	friend.wolf.node.hide()
	scan()
	check(inv.packs.size()==4,'absent wolf')
	friend.wolf.node.show()
	w.regions[Vector2i.ZERO]=w.rd
	live.next_scan=1000
	live.predators.next_scan=1000
	set_meta('audio_probe',true)
	live.clock+=.5
	live._physics_process(1.0/60)
	check(Audio.deadlines.has('trade.pickup'),'live tick emits one pickup cue')
	check(inv.packs.size()==3 and live.pack_nodes.size()==3,'only nearby visible spoils removed')
	check(inv.snapshot_slots()==bag and inv.ground_stacks==manual and inv.gold==0,'no player or manual drop changes')
	check(inv.load_from_disk() and inv.packs.size()==3 and inv.packs[0].recovery and inv.packs[0].goods.gold==2,'persist ground side')
	check(Store.slots(live,Store.WOLF)[0].get('count')==3 and inv.storage['1,2,3'][0].count==6,'persist pack side only')
	w.wall = false
	scan()
	check(inv.packs.size()==2 and Store.slots(live,Store.WOLF)[1].get('count')==4,'wall removal enables pickup')
	var full := [{'id':311,'count':63}]
	for i in 23: full.append({'id':Blocks.Id.LOG,'count':64})
	inv.storage[Store.WOLF] = full
	Packs.leave(inv,SITE,{311:4,312:2})
	scan()
	check(Store.slots(live,Store.WOLF)[0].get('count')==64 and inv.packs.back().goods['311']==3,'partial stack leaves exactly excess')
	check(inv.load_from_disk() and inv.packs.back().goods['312']==2,'overflow saved with cargo')
	var before := inv.save_data()
	scan()
	check(inv.save_data()==before and not inv.take_dirty(),'no repeated full-pack commit')
	# Wolves do not award the player XP. A second delivery of a kill must be inert.
	inv.packs.clear()
	live.add_actor('doe','animal','deer',SITE+Vector3.RIGHT)
	var deer: Dictionary = live.actors.doe
	live.hit(deer,deer.hp,false)
	live.wolf_pack.prey(live,deer)
	live.wolf_pack.prey(live,deer)
	check(inv.packs.size()==1 and inv.packs[0].goods=={'311':1,'312':1},'full wolf leaves one prey drop')
	check(inv.load_from_disk() and inv.packs.size()==1 and Packs.at(inv.packs[0])==SITE+Vector3.RIGHT,'prey saved at kill')
	inv.storage.erase(Store.WOLF)
	inv.packs.clear()
	live.add_actor('hare','animal','rabbit',SITE+Vector3.RIGHT)
	var hare: Dictionary = live.actors.hare
	hare.hp=1
	friend._bite(live,live.state.wolf_friend,hare)
	check(Store.slots(live,Store.WOLF)[0].get('id')==311,'lethal bite routes drops')
	live.wolf_pack.prey(live,hare)
	check(inv.packs.is_empty() and Store.slots(live,Store.WOLF)[0]=={'id':311,'count':1},'wolf keeps prey once')
	check(live.xp==0 and inv.snapshot_slots()==bag,'no player rewards')
	# Advance both sides through the real wildlife loop.
	for kind in ['rabbit','deer']:
		inv.storage.erase(Store.WOLF)
		live.state.wolf_friend.hunt_wait=0.0
		var key: String='wild/'+kind
		# Give prey a deterministic grazing route across the wolf's patrol area.
		var origin:=FEET+Vector3.FORWARD*4.1+Vector3.LEFT*.4 if kind=='deer' else FEET+Vector3.FORWARD*4.5+Vector3.LEFT*3
		live.add_actor(key,'animal',kind,origin)
		var prey: Dictionary=live.actors[key]
		var start: Vector3=prey.node.position
		for hour in range(10,16):
			w._time=hour/24.0
			live.wildlife(prey,FEET,0.0)
			if prey.agenda=='forage': break
		check(prey.agenda=='forage','daytime foraging')
		prey.goal=start+Vector3.RIGHT*7
		# The deer will keep moving away during the bite windup.
		if kind=='deer':
			friend.idle_at=live.clock
			friend.next_search=live.clock
			friend.wolf.node.position=start+Vector3.LEFT*1.3
			friend.wolf.node.rotation.y=0.0
		var travel:=0.0
		for frame in 480:
			live._physics_process(1.0/60)
			if not live.actors.has(key): break
			travel=maxf(travel,prey.node.position.distance_to(start))
		var cargo:={}
		for slot in Store.slots(live,Store.WOLF):
			if slot: cargo[slot.id]=slot.count
		print('FIELD_HUNT ',kind,' travel=',travel,' cargo=',cargo)
		check(travel>.3 and travel<6.5 and prey.hp<=0 and not live.actors.has(key),'moving '+kind+' hunted before stopping')
		check(cargo==Living.Hunt.drops(kind) and live.xp==0 and inv.packs.is_empty(),'only wolf received '+kind+' spoils')
	await create_timer(1.3).timeout
	w.free()
	if not failed: print('WOLF_PACK_LOOT_OK')
	quit(int(failed))