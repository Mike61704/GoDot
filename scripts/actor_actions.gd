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
	if role == "innkeeper" and activity == "Bringing drinks":
		equipment.show()
		right.rotation.x = -1.08
		equipment.rotation.x = -right.rotation.x
		return
	var available:bool = actor.task < 0 and a.get("group") in ["town","citizen"] \
		and not actor.get_meta("playing_lute",false) and actor.get_meta("gait",Vector2.ZERO).y < .05 \
		and activity not in ["Defending","Swapping stories","Making faces","Counting","Working"]
	if available:
		var live = actor.get_parent()
		for chat in live.street.chats:
			if chat.who == a.key: available = false
		available = available and live.clock >= a.get("flee_until",0) and live.clock >= a.get("talk_after",0) \
			and live.clock >= live.alarms.get(a.get("village",""),0)
		if available and a.get("reaction") == "laugh" and live.clock < a.get("react_until",0):
			chuckle(1.2-(a.react_until-live.clock))
			return
	if activity in ["Swapping stories","Listening","Making faces","Counting"] or (arrived and a.get("agenda") == "visit"):
		gesture(activity,seconds)
		return
	if available and not actor.has_meta("head_glance"):
		idle(seconds*actor.profile.tempo+actor.profile.phase*5)
	var action:String = a.get("shop_action","")
	match role:
		"merchant": equipment.visible = actor.task == 2
		"innkeeper": equipment.visible = actor.task == 1
		"healer": equipment.visible = actor.task == 7
		"farmer": equipment.visible = actor.task == 3 and a.get("title") == "Crofter"
		"bard":
			if actor.get_meta("playing_lute",false): play(seconds)
		"blacksmith":
			if actor.task == 0 and a.has("village") and action not in ["serve","stock"]:
				forge(actor,a,seconds)
				return
	if actor.task in [0,1,2,3,5,7] and action in ["stock","craft","serve"]:
		if role == "hunter": equipment.hide()
		shop(role,action,seconds*actor.profile.tempo+actor.profile.phase)
		return
	if equipment.visible and actor.task in [1,2,3,7]:
		right.rotation.x = -.68+.17*sin(seconds*4)
		equipment.rotation.x = -right.rotation.x

# Keep the ledger, bottle or tankard upright as the shoulder moves.
func shop(role:String,action:String,t:float) -> void:
	var cycle := t*2.6
	var lift := .5-.5*cos(cycle)
	match action:
		"stock": # Check the ledger, then count along the shelf.
			right.rotation.x = -1.18-.27*lift
			torso.rotation.y = -.36+.65*lift
			head.rotation = Vector3(.32,-.39+.81*lift,0)
			left.rotation = Vector3(-.48-.94*lift,0,.26*lift)
			palm.rotation.x = -.44*lift
		"craft": # Hold the ingredients steady and work with the free hand.
			right.rotation.x = -1.05-.21*lift
			torso.rotation.y = -.16
			head.rotation.x = .44+.08*sin(2*cycle)
			match role:
				"farmer": # Press and fold dough with both hands.
					right.rotation.x = -.81-.43*lift
					left.rotation.x = right.rotation.x
					palm.rotation.x = -.38*lift
					hand.rotation.x = palm.rotation.x
				"hunter": # Draw a stitch away from the braced strap.
					left.rotation = Vector3(-1.15,0,.75*lift)
					palm.rotation.x = -.8*lift
				"merchant": # Compare the balance against the ledger.
					left.rotation.x = -.86-.52*(1-lift)
					head.rotation.y = .4*sin(cycle)
				_: reach(left,palm,Vector3(.09+.095*cos(2*cycle),.18+.06*sin(2*cycle),.36))
		"serve": # Present the drink, pause, then withdraw.
			var offer := smoothstep(.1,.8,lift)
			right.rotation.x = -.99-.54*offer
			torso.rotation.y = .24*offer
			head.rotation = Vector3(.16*(1-offer),-.22*offer,0)
			left.rotation = Vector3(-.34-.38*offer,0,.18)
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

# Profile tempo and phase stagger the short accents between quiet stretches.
func idle(t:float) -> void:
	var age := fposmod(t,7.5)
	if age >= 2.2: return
	var ease := smoothstep(0,.75,age)*(1-smoothstep(1.24,2.2,age))
	match floori(t/7.5)%4:
		0:
			head.rotation.x += .27*pow(sin(PI*minf(age,1)),2)
		1:
			head.rotation.y = lerpf(head.rotation.y,.63,ease)
			torso.rotation.y += .1*ease
		2:
			head.rotation.x -= .18*ease
			if equipment.visible: return # Never flourish a drawn weapon.
			left.rotation.z = 2.33*ease
			right.rotation.z = -2.22*ease
			palm.rotation.x = -.43*ease
			hand.rotation.x = -.45*ease
		3:
			left.rotation += Vector3(-.94,0,.44)*ease
			palm.rotation.x = (-.84+.24*sin(age*6))*ease
			head.rotation.z += .12*ease

func chuckle(age:float) -> void:
	var weight := smoothstep(0,.24,age)*(1-smoothstep(.84,1.2,age))
	var bounce := cos(age*TAU*3)
	head.rotation.x = lerpf(head.rotation.x,-.19+.17*bounce,weight)
	head.rotation.z += .1*weight
	torso.rotation.z += .07*weight
	left.rotation.x -= (.89+.12*bounce)*weight
	palm.rotation = Vector3(-1.31,0,-.48)*weight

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
