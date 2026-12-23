extends SceneTree
const Fixture=preload("res://tests/realms_test.gd").Fixture
class Yard extends Fixture:
	var height:=1
	func get_block_world(x:int,y:int,z:int) -> int:
		return Blocks.Id.STONE if y<0 or (x>=2 and y<height) else Blocks.Id.AIR
func _initialize(): run.call_deferred()
func run():
	var world:=Yard.new()
	root.add_child(world)
	world.add_child(world.player)
	world.add_child(world._inventory)
	var live:=preload("res://scripts/living_world.gd").new()
	world.add_child(live)
	live.set_physics_process(false)
	for role in ["zombie","bandit","guard","merchant","cow","dog","chicken"]:
		var group:="enemy" if role in ["zombie","bandit"] else ("town" if role in ["guard","merchant"] else "animal")
		var key:String="yard/"+role
		for h in [1,2]:
			world.height=h
			live.add_actor(key,group,role,Vector3(.5,0,.5))
			var actor:Dictionary=live.actors[key]
			actor.goal=Vector3(4.5,h,4.5)
			for i in 160:
				live.clock+=.04
				live.walk(actor,.04,2.25)
				assert(live.clear_body(actor.node.position,.28))
			if h==1: assert(actor.node.position.distance_to(actor.goal)<.5,role+" stuck at curb: "+str(actor.node.position))
			else: assert(actor.node.position.x<2 and actor.node.position.y==0)
			live.remove_actor(key)
	var count:=0
	for group in ["enemy","animal","town"]:
		var roster:Array={"enemy":live.Foes.KINDS,"animal":live.Animals.SPECIES,"town":live.People.ROLES}[group]
		for role in roster:
			live.add_actor("pose",group,role,Vector3(0,0,-3))
			var a:Dictionary=live.actors.pose
			for yaw in [0.0,.75,PI*.5]:
				a.node.rotation.y=yaw
				var box:=live.body_bounds(a)
				assert(box.has_volume())
				for mesh in a.node.find_children("*","MeshInstance3D",true,false):
					if mesh.is_visible_in_tree() and mesh.mesh:
						assert(box.encloses(mesh.global_transform*mesh.get_aabb()),role)
			live.remove_actor("pose")
			count+=1
	print("VILLAGE_STEP_OK full_body=",count)
	quit()
