extends SceneTree

const Fixture = preload('res://tests/realms_test.gd').Fixture

const KEY = '(0, 0)/'
func _initialize(): run.call_deferred()

func run():
	var w = Fixture.new()
	root.add_child(w)
	w.setup()
	var live = preload('res://scripts/living_world.gd').new()
	w.add_child(live)
	live.set_physics_process(false)
	var base := Vector3(live.Sites.plan(live.gen,0,0).center)+Vector3(.5,1,.5)
	w.player.position = base + Vector3.UP*.85
	live.populate(base)
	var count:int = live.actors.size()
	live.populate(base)
	var family:Array = live.actors.values().filter(func(a): return a.has('household'))
	print('Population ',count,' household members ',family.size(),' square ',base)
	if family.size() != 6 or count != live.actors.size():
		push_error('Expected two stable households of three')
		quit(1)
		return
	for i in 4:
		var adult:Dictionary = live.actors[KEY+'family/'+str(i)]
		var role := 'Parent' if i%2==0 else 'Neighbor'
		var prompt:String = live.interact(adult.node.position,false)
		assert(('Talk to '+role) in prompt and not adult.title in prompt,prompt)
		assert(live.street.role(adult)==role)
		adult.agenda = 'meal'
		live.interact(adult.node.position,true)
		assert(live.message.begins_with(role+': '),live.message)
		adult.erase('agenda')
		adult.erase('talk_after')
		adult.line_index = 2
		live.message = ''
		live.interact(adult.node.position,true)
		assert(live.message.begins_with(role+': '),live.message)
		adult.erase('talk_after')
	var seen := {}
	var chasers := {}
	var spoke := {}
	var distance := 0.0
	var child:Dictionary = live.actors[KEY+'family/4']
	for period in [.4,.43,.32,.49]:
		w._time = period
		for step in 1000:
			live.clock += .05
			if period == .32: live.resident(live.actors[KEY+'merchant'],.05)
			var start:Vector3 = child.node.position
			for a in family:
				live.resident(a,.05)
				if a.activity == 'Chasing' and period == .4: chasers[a.key] = true
				if not a.has('social_topic'): continue
				var peer = live.actors[a.social_partner]
				assert(peer.node.position.distance_to(a.node.position)<3)
				seen[a.social_topic] = true
				if a.social_topic == 'friends' and a.node.task>=0: spoke[a.key] = true
				if a.social_topic == 'shopping': assert(peer.kind=='merchant')
			distance += child.node.position.distance_to(start)
		if period == .32:
			assert(family[0].get('social_topic')=='shopping' and family[0].node.position.z<base.z-40)
	print('topics=',seen.keys(),' chasers=',chasers.size(),' storytellers=',spoke.size(),' child travel=',snappedf(distance,.1))
	for topic in ['play','trouble','friends','meal','shopping','work']:
		if not seen.has(topic):
			push_error('Never saw '+topic)
			quit(1)
			return
	assert(chasers.size()==2 and spoke.size()>=2 and distance>20)
	var original:Dictionary = live.actors[KEY+'child0']
	w._time = .41
	live.clock = 15
	live.resident(original,.05)
	assert(original.activity=='Counting')
	live.clock = 19
	live.resident(original,.05)
	assert(original.activity=='Seeking')
	for round_index in 2:
		live.clock = 19+36*round_index
		for i in 3:
			live.resident(live.actors[KEY+'child'+str(i)],.05)
		for i in 3:
			var kid:Dictionary = live.actors[KEY+'child'+str(i)]
			if i%2!=round_index:
				assert(kid.activity=='Hiding')
				continue
			assert(kid.activity=='Seeking')
			var target:Dictionary = live.actors[KEY+'child'+str(1 if i%2==0 else 2)]
			var offset := Vector3.RIGHT if i%2 else Vector3.LEFT
			assert(kid.goal.distance_to(target.node.position+offset)<.25,kid.key+' missed the hider')
	# The missing third player must not break the remaining opposite-seat pair.
	var second:Dictionary = live.actors[KEY+'child1']
	var third:Dictionary = live.actors[KEY+'child2']
	third.node.visible = false
	live.resident(original,.05)
	live.resident(second,.05)
	assert(original.activity=='Hiding' and second.activity=='Seeking')
	assert(second.goal.distance_to(original.node.position+Vector3.RIGHT)<.25)
	third.node.visible = true
	live.clock = 19
	live.alarms[KEY] = live.clock+10
	live.resident(child,.05)
	assert(not child.has('social_topic') and child.activity=='Taking shelter')
	w._time = .80
	live.resident(child,.05)
	assert(not child.node.visible)
	w._time = .4
	live.clock = 32
	live.remove_actor(child.friend)
	live.resident(child,.05)
	assert(child.activity=='Waiting for friends' and not child.has('social_partner'))
	var old = w.regions[Vector2i.ZERO]
	w.regions[Vector2i.ZERO] = {}
	live.resident(child,.05)
	assert(not child.has('agenda'))
	w.regions[Vector2i.ZERO] = old
	live.state['dead/'+KEY+'family/0'] = w._day
	live.remove_actor(KEY+'family/0')
	live.populate(base)
	assert(not live.actors.has(KEY+'family/0') and live.actors.has(child.friend))
	# Keep slots open for hostiles and don't spawn a replacement in a new wall.
	var pos:Vector3 = child.home
	live.remove_actor(child.key)
	WorldGen.set_block(old,int(pos.x),int(pos.y),int(pos.z),Blocks.Id.STONE)
	live.populate(base)
	assert(not live.actors.has(child.key))
	WorldGen.set_block(old,int(pos.x),int(pos.y),int(pos.z),Blocks.Id.AIR)
	for i in range(live.actors.size(),64): live.add_actor('crowd/'+str(i),'animal','sheep',base)
	live.populate(base)
	assert(live.actors.size()==64 and not live.actors.has(child.key))
	assert(hamlet(live.gen))
	print('SOCIAL57_OK')
	quit()

func hamlet(gen:WorldGen) -> bool:
	for i in range(1,3000):
		var cell := Vector2i(i%51-25,floori(i/51.0)-25)
		var plan := preload('res://scripts/realm_sites.gd').plan(gen,cell.x,cell.y)
		if not plan.get('hamlet',false): continue
		var data := WorldGen.generate_region(1337,cell.x,cell.y)
		for legacy in [false,true]:
			var w = preload('res://tests/settlement_variety.gd').RegionWorld.new()
			root.add_child(w)
			w.add_child(w.player)
			w.add_child(w._inventory)
			if legacy:
				var site = preload('res://tests/settlement_variety.gd').fixture()
				site.center = plan.center
				preload('res://scripts/borderlands.gd').hamlet(site)
				data.blocks = site.blocks
				data.heightmap = site.hm
				data.sites53 = false
			var path := 'user://social57_%s.gdr'%Time.get_ticks_usec()
			assert(RegionIO.save_region(path,data)==OK)
			w.regions[cell] = RegionIO.load_region(path)
			assert(w.regions[cell].sites53 != legacy)
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
			var live = preload('res://scripts/living_world.gd').new()
			w.add_child(live)
			live.set_physics_process(false)
			var base := Vector3(plan.center)+Vector3(cell.x*256+.5,1,cell.y*256+.5)
			w.player.position = base+Vector3.UP*.85
			live.populate(base)
			var family:Array = live.actors.values().filter(func(a): return a.has('household'))
			print('Hamlet ',cell,' legacy=',legacy,' family=',family.size(),' actors=',live.actors.size())
			w.free()
			if family.size()!=4: return false
		return true
	return false
