extends SceneTree

const Living = preload("res://scripts/living_world.gd")
const Sites = preload("res://scripts/realm_sites.gd")
const B = Blocks.Id

const Fixture = preload("res://tests/realms_test.gd").Fixture

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var w := Fixture.new()
	root.add_child(w)
	w.setup()
	var live := Living.new()
	w.add_child(live)
	live.set_physics_process(false)
	var site := Sites.plan(live.gen,0,0)
	var base := Vector3(site.center)+Vector3(.5,1,.5)
	live.populate(base)
	var village = live.homes["(0, 0)/"]
	var street = preload("res://scripts/guild_street.gd")
	assert(village.guild.stock.size()==3)
	for i in 8:
		var at := Vector3i(base.floor())+Vector3i(street.center(i))
		for z in range(1,10):
			var front:int = at.z+z*(1 if i<4 else -1)
			assert(w.get_block_world(at.x,at.y,front)==B.AIR)
			assert(w.get_block_world(at.x,at.y+1,front)==B.AIR)
		if i<6: continue
		var height := 9 if i==6 else 12
		for n in height:
			var x := at.x+3-mini(n,6)
			var z := at.z+3-maxi(0,n-6)
			var y := at.y+n
			assert(w.get_block_world(x,y,z)==B.HEWN_OAK)
			for dy in [1,2]: assert(w.get_block_world(x,y+dy,z)==B.AIR)
	for hour in [.54,.75,.91]:
		w._time = hour
		for frame in 1800:
			for a in live.actors.values():
				if a.group=="town": live.resident(a,.02)
		for a in live.actors.values():
			if a.group!="town": continue
			if hour==.54:
				assert(a.node.task==street.JOBS.find(a.kind))
				var label:String=live.TASKS[a.node.task]
				if live.ShopShift.keeper(a):
					label={'stock':'Sorting stock','serve':'Serving a customer','craft':live.ShopShift.JOB[a.kind]}[a.shop_action]
				var prompt:String = live.interact(a.node.position,false)
				assert(label in prompt, '%s: missing %s in %s' % [a.kind,label,prompt])
			else:
				assert(a.node.task==-1 and not a.has("route"))
				if hour==.91 and a.kind!="guard": assert(a.sleeping)
	print("GUILD_OK lots=8 stairs=21 shifts=8")
	quit()
