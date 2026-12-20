extends SceneTree
const Living = preload("res://scripts/living_world.gd")
const Fixture = preload("res://tests/realms_test.gd").Fixture
class Yard extends Fixture:
	var wall := true
	func get_block_world(x:int,y:int,z:int) -> int:
		return Blocks.Id.STONE if y<0 or (wall and x==2 and abs(z)<=2 and y<3) else Blocks.Id.AIR

func _initialize(): run.call_deferred()
func run():
	var w := Yard.new()
	root.add_child(w)
	w.add_child(w.player)
	w.add_child(w._inventory)
	var live := Living.new()
	w.add_child(live)
	live.set_physics_process(false)
	var start := Vector3(.5,0,.5)
	for role in ["dog","merchant"]:
		live.add_actor(role,"animal" if role=="dog" else "town",role,start)
		var a:Dictionary = live.actors[role]
		a.goal = start+Vector3.RIGHT*5
		for i in 160:
			live.clock += .04
			live.walk(a,.04,3)
			var p:Vector3 = a.node.position
			assert(p.x<=1.75 or p.x>=3.25 or p.z<=-2.25 or p.z>=3.25,"body clipped wall")
		assert(a.node.position.distance_to(a.goal)<.5,"no route around wall")
		live.remove_actor(role)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position=start+Vector3.UP*.45
	cam.look_at(cam.position+Vector3.RIGHT)
	live.add_actor("dog","animal","dog",start+Vector3.RIGHT*3)
	assert(not live.strike(cam,4,true),"attack through wall")
	w.wall=false
	assert(live.strike(cam,4,true),"animal not targetable")
	for i in 12: live.strike(cam,4,true)
	assert(not live.actors.has("dog") and live.state.has("dead/dog"))
	var replay:=Living.new()
	w.add_child(replay)
	replay.set_physics_process(false)
	replay.add_actor("dog","animal","dog",start)
	assert(not replay.actors.has("dog"),"dead animal respawned on reload")
	replay.free()
	live.add_actor("guard","town","guard",start+Vector3.RIGHT*5)
	live.add_actor("farmer","town","farmer",start+Vector3.RIGHT*1.5)
	var g:Dictionary=live.actors.guard
	g.village="yard"
	live.actors.farmer.village="yard"
	w.player.position=start+Vector3.UP*.84
	assert(live.strike(cam,4,true) and "Guard" in live.message)
	w.wall=true
	var hp:=live.health
	for i in 200:
		live.clock+=.04
		live.resident(g,.04)
		if g.node.position.x>3: assert(live.health==hp)
	assert(live.health<hp,"guard did not pursue and attack")
	DirAccess.remove_absolute(live.path)
	DirAccess.remove_absolute(w.folder)
	live.dress_square("yard",Vector3(16,0,16))
	var house=live.homes.yard
	var door=house.doors[0]
	var entry:Vector3=house.position+door.point
	live.add_actor("chicken","animal","chicken",entry+Vector3.BACK*1.4)
	var bird=live.actors.chicken
	bird.goal=entry+Vector3.FORWARD*2
	for i in 20:
		live.walk(bird,.04,2)
		var pos:Vector3=bird.node.position-entry
		assert(abs(pos.x)>.8 or pos.z>.6,"walked through closed door")
	var town:=Fixture.new()
	root.add_child(town)
	town.setup()
	var sim:=Living.new()
	town.add_child(sim)
	sim.set_physics_process(false)
	var site=sim.Sites.plan(sim.gen,0,0)
	var base:=Vector3(site.center)+Vector3(.5,1,.5)
	sim.populate(base)
	var guard=sim.actors["(0, 0)/guard"]
	var village=sim.homes[guard.village]
	town._time=.26
	var seller=sim.actors["(0, 0)/merchant"]
	var furthest:=0.0
	for i in 400:
		sim.clock+=.04
		sim.resident(seller,.04)
		furthest=maxf(furthest,seller.home.distance_to(seller.node.position))
	assert(furthest>1,"merchant never leaves post")
	town._time=.36
	for i in 800:
		sim.resident(guard,.04)
		village.tick(.04,.36,base)
	assert(guard.sleeping)
	town.player.position=base+Vector3.UP*.84
	sim.hit(sim.actors["(0, 0)/merchant"],2,true)
	for i in 500:
		sim.clock+=.04
		sim.resident(guard,.04)
		village.tick(.04,.36,base)
		if sim.health<20: break
	assert(sim.health<20,"sleeping guard failed to reach square: "+str(guard.node.position-base))
	sim.clock+=31
	var after:=sim.health
	for i in 15:
		sim.clock+=.04
		sim.resident(guard,.04)
	assert(sim.health==after,"attack continued after alarm expired")
	DirAccess.remove_absolute(sim.path)
	DirAccess.remove_absolute(town.folder)
	print("PATH_OK")
	quit()
