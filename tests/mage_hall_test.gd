extends SceneTree

const Live = preload('res://scripts/living_world.gd')
const Stable = preload('res://tests/castle_stable_test.gd')
const Fixture = Stable.Fixture
const Guest = Stable.Guest
const HOME := '(0, 0)/'
const LOT := Vector3(30,0,18.5)
var errors := 0

func _initialize(): run.call_deferred()

func check(ok:bool, reason:String):
	if not ok:
		push_error(reason)
		errors += 1

func walk(guest:CharacterBody3D,start:Vector3,end:Vector3):
	guest.position = start+Vector3.UP*.85
	var contact := guest.move_and_collide(end-start)
	check(not contact and guest.position.distance_to(end+Vector3.UP*.85)<.03,'Route blocked: %s to %s' % [start,end])

func run():
	var w := Fixture.new()
	root.add_child(w)
	w.player.free()
	w.player = Guest.new()
	var cam := Camera3D.new()
	cam.name = 'Camera3D'
	w.player.add_child(cam)
	cam.position.y = .72
	var body := CollisionShape3D.new()
	body.shape = CapsuleShape3D.new()
	body.shape.height = 1.68
	body.shape.radius = .36
	w.player.add_child(body)
	w.setup()
	var live = Live.new()
	w.add_child(live)
	live.set_physics_process(false)
	var base := Vector3(Live.Sites.plan(live.gen,0,0).center)+Vector3(.5,1,.5)
	var p := base+LOT
	w.player.position = p+Vector3.UP*.85
	live.populate(p)
	live.castle_stable.tick(live,p)
	print('Seed ',w._cfg_seed,' courtyard ',p,' actors ',live.actors.size())
	var hall = live.mage_hall
	hall.tick(live,p)
	await physics_frame
	check(hall.center(live)==p,'Guild missing from east court')
	check(is_instance_valid(live.castle_stable.stall),'Stable displaced')
	walk(w.player,base+Vector3(19,0,16),base+Vector3(34,0,16))
	walk(w.player,base+Vector3(28,0,5),base+Vector3(28,0,10))
	walk(w.player,base+Vector3(27,0,12),base+Vector3(27,0,21))
	walk(w.player,base+Vector3(27,0,21),base+Vector3(32,0,21))
	walk(w.player,p+Vector3.FORWARD*4,p)
	walk(w.player,p,p+Vector3.FORWARD*4)
	w.player.position = p+Vector3.UP*.85
	check(w.player.test_move(w.player.transform,Vector3.RIGHT*4),'Missing side collision')
	check(w.player.test_move(w.player.transform,Vector3.UP*7),'Missing roof collision')
	var tutor = hall.room.get_node_or_null('Archmage')
	check(tutor!=null,'Archmage missing')
	if tutor:
		cam.look_at(tutor.global_position+Vector3.UP*1.4)
		check(hall.near_master(live),'Master not reachable')
		check('Archmage' in live.interact(p,false),'No shop prompt')
		w.player.touch_mode = true
		check(live.interact(p,false).begins_with('Interact'),'Wrong touch verb')
		w.player.position += Vector3.BACK*2.7
		check(not hall.near_master(live),'Interaction through the rear wall')
		w.player.position = p+Vector3.UP*.85
		w.player.touch_mode = false
		var seen := []
		var reader = hall.room.get_node('Reader')
		var start:Vector3 = reader.position
		var distance := 0.0
		var practice := false
		for frame in 360:
			live.clock += .05
			hall.tick(live,p)
			distance = maxf(distance,start.distance_to(reader.position))
			practice = practice or hall.room.get_node('PracticeSpell').visible
			var caption:Label = live.street.caption
			if caption.visible and caption.text not in seen: seen.append(caption.text)
		print('Lesson ',seen)
		check(seen==['Archmage  ·  What holds a spirit here?', 'Apprentice  ·  The circle, Master?', 'Archmage  ·  Your focus. The circle just keeps your boots safe.', 'Apprentice  ·  That explains the scorch marks.'],'Timed lesson out of order')
		check(not live.street.caption.visible and distance>.6 and practice,'Lesson did not finish, move or cast')
		live.clock += 80
		hall.tick(live,p)
		check(live.street.caption.visible,'Lesson did not restart after cooldown')
		var press := InputEventKey.new()
		press.keycode = KEY_F
		press.pressed = true
		root.push_input(press,true)
		check(not live.street.caption.visible,'Lesson continued over the shop')
		check(paused and live.has_node('Merchant') and w.player.inventory_open,'F did not open the guild shop')
		if live.has_node('Merchant'):
			var panel = live.get_node('Merchant')
			check(panel.role=='mage','F selected another merchant')
			panel.close()
			await process_frame
		check(not paused and w.player.captured(),'Shop did not release input')
	var key := HOME+'guild/watch0'
	check(live.actors.has(key) and live.actors.has(HOME+'guild/watch1'),'No guild patrol pair')
	if live.actors.has(key):
		live.next_scan = INF
		var watch:Dictionary = live.actors[key]
		for mage in [watch,live.actors[HOME+'guild/watch1']]:
			for n in mage.circuit.size():
				var origin:Vector3 = base+mage.circuit[n-1]
				var dest:Vector3 = base+mage.circuit[n]
				for i in 21:
					var at := Vector3i(origin.lerp(dest,i*.05).floor())
					if not Blocks.is_solid(w.get_block_world(at.x,at.y-1,at.z)):
						check(false,'Patrol crosses water '+str(at))
						break
		var start:Vector3 = watch.node.position
		for i in 125: live._physics_process(.05)
		check(watch.node.position.distance_to(start)>1,'Patrol stuck at home')
		for time in [.4,.9]:
			w._time = time
			watch.node.position = base+Vector3(26,0,14)
			watch.pause = live.clock+6
			watch.attack = 0
			live.add_actor('raid','enemy','bandit',base+Vector3(30,0,14))
			var enemy:Dictionary = live.actors.raid
			enemy.stagger_until = live.clock+6
			var hp:int = enemy.hp
			var flight := false
			var landed := false
			var previous := hp
			for step in 30:
				live._physics_process(.05)
				for bolt in live.spells.bolts:
					if bolt.actor.key==key: flight = true
				# Knights can reach the second raid before the next cast finishes.
				if previous-enemy.hp==7:
					check(step>=16 and flight,'Premature damage')
					landed = true
				previous = enemy.hp
			print('Watch time ',time,' flight ',flight,' damage ',hp-enemy.hp)
			check(flight and landed,'No frost impact')
			if live.actors.has('raid'): live.remove_actor('raid')
		watch.node.position = base+Vector3(26,0,14)
		watch.attack = 0
		live.add_actor('cover','enemy','bandit',base+Vector3(30,0,14))
		var foe:Dictionary = live.actors.cover
		var cover := Vector3i((base+Vector3(28,0,14)).floor())
		for y in 3: WorldGen.set_block(w.regions[Vector2i.ZERO],cover.x,cover.y+y,cover.z,Blocks.Id.STONE)
		check(not live.spells.cast(live,watch,foe,.05),'Cast through masonry')
		for y in 3: WorldGen.set_block(w.regions[Vector2i.ZERO],cover.x,cover.y+y,cover.z,Blocks.Id.AIR)
		check(live.spells.cast(live,watch,foe,.05),'Open lane remains blocked')
		live.remove_actor('cover')
		live.spells.tick(live,.05)
		check(not live.spells.charges.has(key),'Cast survived target removal')
	var rd:Dictionary = w.regions[Vector2i.ZERO]
	var cell := Vector3i(p.floor())
	WorldGen.set_block(rd,cell.x,cell.y,cell.z,Blocks.Id.STONE)
	live.clock += 1
	hall.tick(live,p)
	check(hall.center(live)==Vector3.ZERO and not live.actors.has(key),'Failed to yield to edits')
	check(live.homes[HOME].get_node('PracticePell').position==Vector3(28.64,0,18.05),'Drill props not restored')
	live.save()
	live.free()
	var path := 'user://guild_'+str(Time.get_ticks_usec())+'.gdr'
	check(RegionIO.save_region(path,rd)==OK,'Region save failed')
	w.regions[Vector2i.ZERO] = RegionIO.load_region(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	live = Live.new()
	w.add_child(live)
	live.set_physics_process(false)
	live.populate(p)
	hall = live.mage_hall
	hall.tick(live,p)
	check(hall.center(live)==Vector3.ZERO and w.get_block_world(cell.x,cell.y,cell.z)==Blocks.Id.STONE,'Edit lost on reload')
	WorldGen.set_block(w.regions[Vector2i.ZERO],cell.x,cell.y,cell.z,Blocks.Id.AIR)
	# A balcony in the new library volume must not cost an old save the shop.
	var balcony := cell+Vector3i(-3,5,-4)
	WorldGen.set_block(w.regions[Vector2i.ZERO],balcony.x,balcony.y,balcony.z,Blocks.Id.PLANKS)
	check(RegionIO.save_region(path,w.regions[Vector2i.ZERO])==OK,'Balcony save failed')
	w.regions[Vector2i.ZERO] = RegionIO.load_region(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	live.clock += 1
	hall.tick(live,p)
	check(hall.center(live)==p and not hall.room.expanded,'New tower overlaps a saved balcony')
	check(w.get_block_world(balcony.x,balcony.y,balcony.z)==Blocks.Id.PLANKS,'Lost balcony')
	WorldGen.set_block(w.regions[Vector2i.ZERO],balcony.x,balcony.y,balcony.z,Blocks.Id.AIR)
	var seat := p+Vector3(2,6.8,-3)
	live.decor.records[str(Vector3i(seat.floor()))] = [517,seat.x,seat.y,seat.z,0.0]
	live.clock += 1
	hall.tick(live,p)
	check(hall.center(live)==p and not hall.room.expanded,'Tower overlaps saved furniture before streaming')
	live.decor.records.erase(str(Vector3i(seat.floor())))
	live.clock += 1
	hall.tick(live,p)
	check(hall.center(live)==p and hall.room.expanded,'Clearing the balcony did not restore the tower')
	live.clock += 1
	hall.tick(live,p)
	check(hall.center(live)==p,'Vacated courtyard did not reopen')
	live.populate(base+Vector3.LEFT*128)
	await process_frame
	hall.tick(live,base+Vector3.LEFT*128)
	check(hall.center(live)==Vector3.ZERO and not live.actors.has(key),'Guild survived unload')
	live.populate(p)
	live.clock += 1
	hall.tick(live,p)
	check(hall.center(live)==p and live.actors.has(key),'Return did not rebuild guild')
	w.free()
	for seed_id in [1234,513,2026]:
		var gen := WorldGen.new()
		gen._setup(seed_id)
		var site:Dictionary = Live.Sites.plan(gen,0,0)
		check(not site.is_empty(),'Home keep missing at '+str(seed_id))
		if site.is_empty(): continue
		var other := Fixture.new()
		other._cfg_seed = seed_id
		root.add_child(other)
		other.setup()
		var sim = Live.new()
		other.add_child(sim)
		sim.set_physics_process(false)
		var local := Vector3(site.center)+Vector3(.5,1,.5)+LOT
		sim.populate(local)
		sim.mage_hall.tick(sim,local)
		print('Seed ',seed_id,' guild ',sim.mage_hall.center(sim),' towers ',site.turrets)
		check(sim.mage_hall.center(sim)==local,'Guild missing at '+str(seed_id))
		other.free()
	if not errors: print('MAGE_HALL_OK')
	quit(int(errors>0))