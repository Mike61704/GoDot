extends RefCounted
## The agenda remains authoritative. Never retain an actor record across despawn.
const Gear = preload("res://scripts/frontier_assets.gd")
var bread:MeshInstance3D
var anvil:MeshInstance3D
var equipment:MeshInstance3D
var rest:Transform3D
var basket:MeshInstance3D
var left:Node3D
var right:Node3D
var palm:Node3D
var hand:Node3D
var head:Node3D
var torso:Node3D

func _init(body:Node3D,role:String) -> void:
	torso = body
	left = torso.get_node("LeftArm")
	right = torso.get_node("RightArm")
	palm = left.get_node("LeftHand")
	hand = right.get_node("RightHand")
	head = torso.get_node("Head")
	equipment = hand.get_node("Equipment")
	rest = equipment.transform
	if role == "villager": basket = equipment

func reset() -> void:
	left.rotation = Vector3.ZERO
	right.rotation = Vector3.ZERO
	palm.rotation = Vector3.ZERO
	hand.rotation = Vector3.ZERO
	equipment.transform = rest
	if basket: basket.hide()
	if bread: bread.hide()

func shopping(a:Dictionary,live) -> bool:
	var family:bool = a.get("social_topic","") == "shopping" and a.get("activity","") == "Buying provisions"
	if not family and a.get("agenda") != "market": return false
	if a.get("title","") in ["Child","King","Traveler"]: return false
	if a.node.position.distance_to(a.goal) > .46: return false
	var peer:Dictionary = live.actors.get(a.get("social_partner") if family else a.get("plan",{}).get("peer",""),{})
	return not peer.is_empty() and peer.node.visible and not peer.get("sleeping",false) \
		and (peer.kind == "merchant" or peer.get("title") == "Miller") \
		and a.node.position.distance_to(peer.node.position) <= 2.5

func apply(actor, a:Dictionary, seconds:float) -> void:
	var role:String = actor.profile.role
	equipment.visible = role in ["guard","knight","hunter","witch","sorcerer"]
	if a.get("sleeping",false) or a.get("routine","") in ["bed","inside"]:
		equipment.hide()
		return
	if actor.has_meta("swing_start") or not actor.visible: return
	var activity:String = a.get("activity","")
	var arrived:bool = a.has("goal") and actor.position.distance_to(a.goal) <= .46
	if activity == "Supper" or (arrived and (activity == "Sharing bread" or a.get("agenda") == "meal")):
		eat(seconds,a.get("meal"))
		return
	if shopping(a,actor.get_parent()):
		if not basket:
			var source = preload("res://assets/models/folk_villager.glb").instantiate()
			basket = MeshInstance3D.new()
			basket.mesh = source.find_child("Equipment",true,false).mesh
			hand.add_child(basket)
			basket.transform = rest
			source.free()
		basket.show()
		right.rotation.x = -.32
		basket.rotation.x = .32
		left.rotation.x = -.92+.27*sin(seconds*4)
		return
	if activity in ["Swapping stories","Listening","Making faces","Counting"] or (arrived and a.get("agenda") == "visit"):
		gesture(activity,seconds)
		return
	match role:
		"merchant": equipment.visible = actor.task == 2
		"innkeeper": equipment.visible = actor.task == 1
		"healer": equipment.visible = actor.task == 7
		"farmer": equipment.visible = actor.task == 3 and a.get("title") == "Crofter"
		"bard":
			if actor.get_meta("playing_lute",false): play(seconds)
		"blacksmith":
			if actor.task == 0 and a.has("village"): forge(actor,a,seconds)
	if equipment.visible and actor.task in [1,2,3,7]:
		right.rotation.x = -.68+.17*sin(seconds*4)
		equipment.rotation.x = -right.rotation.x

# All targets are in torso space. The GLB has two eight-voxel segments and
# the centre of the closed fist is one voxel in front of the forearm.
const GRIP := Vector3(0,-8,1)/32
func reach(arm:Node3D,fore:Node3D,target:Vector3) -> void:
	var delta := target-arm.position
	var axis := delta.normalized()
	var bend := Vector3(signf(arm.position.x)*.5,-1,-.25).slide(axis).normalized()
	var midpoint := minf(.25,delta.length()*.5)
	var elbow := axis*midpoint+bend*sqrt(maxf(0,.0625-midpoint*midpoint))
	arm.basis = Basis(Quaternion(Vector3.DOWN,elbow.normalized()))
	fore.basis = arm.basis.inverse()*Basis(Quaternion(GRIP.normalized(),(delta-elbow).normalized()))

func hold(pose:Transform3D) -> void:
	equipment.show()
	equipment.transform = (right.transform*hand.transform).affine_inverse()*pose

func play(seconds:float) -> void:
	var beat := seconds*TAU*1.6
	var pluck := sin(beat*2+.18*sin(beat))
	torso.rotation.y = .11*sin(beat*.5)
	head.rotation.x = .17+.07*cos(beat)
	var cradle := Transform3D(Basis(Vector3.BACK,-1.12+.03*sin(beat)),Vector3(-.22,.23,.24))
	reach(right,hand,cradle*(Vector3(-2+3.2*pluck,2,6.3)/32))
	reach(left,palm,cradle*(Vector3(-2,18+sin(beat),2)/32))
	hold(cradle)

func forge(actor,a:Dictionary,seconds:float) -> void:
	# Cache only a reachable, generated anvil. Tending the hearth isn't hammering.
	if not is_instance_valid(anvil):
		var village = actor.get_parent().homes.get(a.village)
		if not village: return
		var mesh := Gear.model(506)
		var nearest := INF
		for prop in village.get_children():
			if prop is MeshInstance3D and prop.mesh == mesh:
				var dist:float = prop.global_position.distance_to(actor.global_position)
				if dist < nearest:
					nearest = dist
					anvil = prop
	if not anvil or not anvil.is_visible_in_tree(): return
	var delta:Vector3 = anvil.global_position-actor.global_position
	if delta.length() > 1.26 or delta.length() < .4: return
	# Land the silver -X face flat on the 23-voxel working surface.
	var horizontal := delta.slide(Vector3.UP)
	var impact := anvil.to_global(Vector3.UP*23/32)-horizontal.normalized()*clampf(horizontal.length()-.83,0,.15)
	var local:Vector3 = actor.to_local(impact)-torso.position
	torso.rotation.y = atan2(local.x,local.z)+.42
	var phase := fposmod(seconds,1.2)
	var lift := smoothstep(.12,.82,phase)*(1-smoothstep(.87,1.2,phase))
	var strike := Basis(Vector3.UP,Vector3.BACK,Vector3.RIGHT)
	var basis := Basis(Vector3.RIGHT,-1.55*lift)*strike
	var grip := torso.to_local(impact)-strike*(Vector3(-7.5,13,0)/32)
	grip = grip.lerp(Vector3(-.42,.76,.27),lift)
	reach(right,hand,grip)
	hold(Transform3D(basis,grip))
	head.rotation.x = .29-.19*lift
	left.rotation.x = -.46-.23*lift

func eat(seconds:float,cup:MeshInstance3D) -> void:
	var phase := fposmod(seconds,2.6)
	var bite := smoothstep(.2,.9,phase)*(1-smoothstep(1.25,1.92,phase))
	var grip := Vector3(.3,.16,.34).lerp(Vector3(.09,.61,.35),bite)
	reach(left,palm,grip)
	head.rotation.x = .13*bite
	if cup:
		carry(cup,grip+Vector3(-.08,0,0),-.65*bite)
		return
	if not bread:
		var source = preload("res://assets/vendor/voxel_survival_camp/GLB/bread.glb").instantiate()
		bread = MeshInstance3D.new()
		bread.name = "Bread"
		bread.mesh = source.find_children("*","MeshInstance3D",true,false)[0].mesh
		palm.add_child(bread)
		source.free()
		Gear.fit(bread,.3)
	bread.show()
	carry(bread,grip+Vector3(-.10,.065,0),-.4*bite)

func carry(item:MeshInstance3D,center:Vector3,tilt:float) -> void:
	var pose := Transform3D(Basis(Vector3.RIGHT,tilt)*Basis.from_scale(item.scale),center)
	pose.origin -= pose.basis*item.mesh.get_aabb().get_center()
	item.transform = (left.transform*palm.transform).affine_inverse()*pose

func gesture(activity:String,seconds:float) -> void:
	var wave := sin(seconds*5)
	head.rotation.x = .09+.12*wave
	if activity == "Listening": return
	if activity in ["Making faces","Counting"]:
		var x := .135 if activity == "Counting" else .29
		reach(left,palm,Vector3(x,.84,.26))
		reach(right,hand,Vector3(-x,.84,.26))
		head.rotation.z = .14*wave
		return
	left.rotation = Vector3(-.94+.29*wave,0,.38)
	palm.rotation.x = -.77+.45*cos(seconds*5)
	torso.rotation.y = -.12*wave
