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
	# Let the cooldown expire between field trips rather than clearing it.
	for trip in [['(2, 5)/0','rabbit',Vector2i.ZERO,Vector3(40,95,120),10],
			['(9, 16)/0','deer',Vector2i.ONE,Vector3(296,103,456),13]]:
		step(920,w.player.position-Vector3.UP*.84)
		w.flush_dirty()
		await wilderness_hunt(trip[0],trip[1],trip[2],trip[3],trip[4])
	await create_timer(1.3).timeout
	w.free()
	if not failed: print('WOLF_PACK_LOOT_OK')
	quit(int(failed))

# Unedited seed-1337 terrain, herd roll, HP, AI and foraging goal. The owner
# approaches at one block/s. Never place Ash at the quarry or aim a bite for him.
func wilderness_hunt(key:String,kind:String,cell:Vector2i,scan_from:Vector3,hour:int):
	w.generated=true
	w.regions.clear()
	w.regions[cell]=WorldGen.generate_region(w._cfg_seed,cell.x,cell.y)
	w._time=hour/24.0
	inv.storage.erase(Store.WOLF)
	reload_live()
	live.next_scan=INF
	live.predators.next_scan=INF
	live.wilderness(scan_from,false)
	check(live.actors.has(key) and live.actors[key].kind==kind,'natural '+kind+' spawn')
	if not live.actors.has(key): return
	var prey:Dictionary=live.actors[key]
	var start:Vector3=prey.node.position
	var approach:=Vector3.RIGHT if kind=='rabbit' else Vector3.FORWARD
	var p:=start+approach*13.5
	var peak:=0.0
	var frame:=0
	var first:=-1
	var moving_hits:=0
	var moving:=false
	var xp:int=friend.profile(live).xp
	while frame<420 and live.actors.has(key):
		p-=approach/60
		p.y=live.ground(floori(p.x),floori(p.z))
		w.player.position=p+Vector3.UP*.84
		var before:Vector3=prey.node.position
		var hp:int=prey.hp
		live._physics_process(1.0/60)
		if prey.hp<hp:
			if first<0:
				var jaw:Node3D=friend.wolf.node.get_node('Body/Neck/Head/Jaw')
				var gap:float=prey.node.position.distance_to(friend.wolf.node.position)
				var height:float=jaw.global_position.y-prey.node.position.y
				print('BITE_CONTACT ',kind,' gap=',gap,' jaw=',height)
				check(height<.49 and gap>.64 if kind=='rabbit' else height>.68 and gap>1.08,'bite meets '+kind+' at contact')
				first=frame
				if DisplayServer.get_name()!='headless': await hunt_view(prey)
			if moving: moving_hits+=1
		moving=before.distance_to(prey.node.position)>.01
		if not friend.wolf.is_empty(): peak=maxf(peak,friend.wolf.node.position.distance_to(p))
		frame+=1
	var travel:=start.distance_to(prey.node.position)
	print('WILD_HUNT ',key,' ',kind,' travel=',travel,' first=',first,' moving_hits=',moving_hits,' frames=',frame,' peak=',peak,' hp=',prey.hp)
	check(travel>.5 and moving_hits>=2 and prey.hp<=0 and not live.actors.has(key),kind+' killed while walking')
	check(peak<=18 and live.xp==0 and friend.profile(live).xp==xp,'bounded, untrained hunt')
	w.flush_dirty()
	reload_live()
	check(inv.load_from_disk(),'wild prey save')
	var cargo:={}
	for slot in Store.slots(live,Store.WOLF):
		if slot: cargo[slot.id]=slot.count
	check(live.state.get('dead/'+key)==w._day and live.state.wolf_friend.hunt_wait>0,'death and cooldown on disk')
	check(cargo==Living.Hunt.drops(kind) and inv.packs.is_empty(),kind+' drops saved once')

# The generated land is simulated but not meshed in this fixture. Keep the
# same plain stage as the wolf equipment captures to show actual contact.
func hunt_view(prey:Dictionary):
	live.get_node('Status').hide()
	var at:Vector3=prey.node.position
	var dog:Vector3=friend.wolf.node.position
	var center:=at.lerp(dog,.5)
	var floor_mesh:=MeshInstance3D.new()
	floor_mesh.mesh=PlaneMesh.new()
	floor_mesh.position=center
	floor_mesh.scale=Vector3.ONE*20
	floor_mesh.material_override=StandardMaterial3D.new()
	floor_mesh.material_override.albedo_color=Color('747e52')
	live.add_child(floor_mesh)
	var view:=Camera3D.new()
	live.add_child(view)
	view.position=center+at.direction_to(dog).cross(Vector3.UP)*4.3+Vector3.UP*1.55
	view.look_at(center+Vector3.UP*.86)
	view.fov=47
	view.far=15
	view.make_current()
	await capture('hunt_'+prey.kind)
	cam.make_current()
