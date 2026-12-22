extends SceneTree
const Living=preload('res://scripts/living_world.gd')
const Fixture=preload('res://tests/realms_test.gd').Fixture
const Predators=preload('res://scripts/predators.gd')
const Ground=preload('res://scripts/spawn_ground.gd')
func _initialize(): run.call_deferred()
func run():
	var w:=Fixture.new()
	root.add_child(w)
	w.setup()
	var live:=Living.new()
	w.add_child(live)
	live.set_physics_process(false)
	var patrol:Predators=live.predators
	live.sites[Vector2i.ZERO]=Living.Sites.plan(live.gen,0,0)
	var kinds:={}
	var valid:=true
	for z in range(32,256,48):
		for x in range(32,256,48):
			var p:=Vector3(x,live.gen.surface_height(x,z)+1,z)
			for i in 6:
				live.clock+=2.5
				patrol.tick(live,p)
			valid=valid and live.actors.size()<=4
			for a in live.actors.values():
				var h:Vector3=a.home
				if not kinds.has(a.kind): print(a.kind,' ',h,' biome=',live.gen.landscape(floori(h.x),floori(h.z)).y)
				kinds[a.kind]=true
				valid=valid and Ground.allowed(live,h) and h.distance_to(p)>=14
				live.remove_actor(a.key)
	w.free()
	if valid and kinds.size()==4:
		print('PREDATORS_SPAWN_OK ',kinds.keys())
		quit()
	else:
		print('FAIL habitat populations ',kinds)
		quit(1)