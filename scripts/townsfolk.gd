extends Node3D
## Spawn with create(role, world_seed, persistent_resident_id). +Z forward.
const ROLES := ["villager","farmer","blacksmith","merchant","guard","hunter",
	"innkeeper","knight","healer","witch","sorcerer","bard"]
const STYLES := ["Crop","Braid","Part","Bob","Knot"]
const HABITS := ["watchful","nodding","foot_tap","sway","curious"]
const SKINS := ["643928","90563e","b6724d","ce8f68","e8ad80","f4c39e"]
const HAIRS := ["231d26","513225","924229","ce9040","e0c9a5","75727a"]
const EYES := ["42718d","508265","73432d","433343","a57434"]
const FABRICS := ["833745","305887","336451","693e73","99512b","306b74","4f5279","8f6a32"]
const EDGES := ["f1ce78","f4dfc4","98cbbc","ed9672"]
var profile: Dictionary
var elapsed := 0.0
var task := -1
var torso: Node3D


static func create(role: String, world_seed: int, resident_id: int) -> Node3D:
	if role not in ROLES:
		return null
	var actor = new()
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%d/%d/%d" % [world_seed,resident_id,1]).hash()
	var colors := {}
	for key in ["Skin","Hair","Iris","Dye","Edging"]:
		var options: Array = {"Skin":SKINS,"Hair":HAIRS,"Iris":EYES,"Dye":FABRICS,"Edging":EDGES}[key]
		colors[key] = options[rng.randi_range(0,options.size()-1)]
	actor.profile = {"role":role,"colors":colors,"style":STYLES[rng.randi_range(0,STYLES.size()-1)],
		"beard":rng.randf()<.32,"habit":HABITS[rng.randi_range(0,HABITS.size()-1)],
		"height":rng.randf_range(.93,1.07),"tempo":rng.randf_range(.75,1.25),
		"phase":rng.randf_range(0,TAU),
		"scarf":rng.randf()<.4,"pouch":rng.randf()<.55,"freckles":rng.randf()<.33}
	var scene := load("res://assets/models/folk_"+role+".glb") as PackedScene
	var model := scene.instantiate()
	actor.add_child(model)
	actor.torso = model.find_child("Torso",true,false)
	var head: Node3D = actor.torso.get_node("Head")
	for style in STYLES:
		if style != actor.profile.style:
			head.get_node(style).free()
	if not actor.profile.beard:
		head.get_node("Beard").free()
	if not actor.profile.freckles:
		head.get_node("Freckles").free()
	for accessory in ["Scarf","Pouch"]:
		if not actor.profile[accessory.to_lower()]:
			actor.torso.get_node(accessory).free()
	actor.scale = Vector3.ONE * float(actor.profile.height)
	var dyed := {}
	for part in model.find_children("*","MeshInstance3D",true,false):
		for i in part.mesh.get_surface_count():
			var mat: StandardMaterial3D = part.mesh.surface_get_material(i)
			var key := mat.resource_name
			if colors.has(key):
				if not dyed.has(key):
					var copy := mat.duplicate() as StandardMaterial3D
					copy.albedo_color = Color(colors[key])
					dyed[key] = copy
				part.set_surface_override_material(i,dyed[key])
	actor.pose(0)
	return actor


func pose(seconds: float) -> void:
	var t: float = seconds*profile.tempo + profile.phase
	var beat := pow(maxf(0,sin(t)),3)
	var head := torso.get_node("Head") as Node3D
	_pose_habit(seconds, t, beat, head)
	preload('res://scripts/stride.gd').apply(self,torso,t,task>=0 or get_meta('playing_lute',false))
	if profile.role=="bard":
		_play_lute(seconds,head)
	if has_meta(&"head_glance"):
		var glance = get_meta(&"head_glance")
		var target := clampf(glance.yaw - torso.rotation.y, -.9, .9)
		head.rotation = head.rotation.lerp(Vector3(0, target, 0), glance.weight)


func _play_lute(seconds:float,head:Node3D) -> void:
	var left:=torso.get_node("LeftArm") as Node3D
	var right:=torso.get_node("RightArm") as Node3D
	var hand:=left.get_node("LeftHand") as Node3D
	var lute:=right.get_node("RightHand/Equipment") as Node3D
	if not has_meta("lute_rest"): set_meta("lute_rest",lute.transform)
	if not get_meta("playing_lute",false):
		left.rotation.z=0
		right.rotation.z=0
		hand.rotation=Vector3.ZERO
		lute.transform=get_meta("lute_rest")
		return
	var beat:=seconds*TAU*1.6
	var pluck:=sin(beat*2+.18*sin(beat))
	torso.rotation.y=.11*sin(beat*.5)
	head.rotation.x=.17+.07*cos(beat)
	right.rotation=Vector3(-.91+.23*pluck,0,.34+.1*pluck)
	left.rotation=Vector3(-.65+.12*pluck,0,-.48)
	hand.rotation=Vector3(-.31+.24*pluck,0,-.63+.19*pluck)
	# The instrument is parented to the hand but rests against the chest.
	var cradle:=Transform3D(Basis(Vector3.BACK,-1.12+.03*sin(beat)),Vector3(-.17,.19,.31))
	lute.global_transform=torso.global_transform*cradle

func _pose_habit(seconds: float, t: float, beat: float, head: Node3D) -> void:
	head.rotation = Vector3.ZERO
	torso.rotation.y = 0
	torso.get_node("LeftLeg/LeftShin").rotation.x = 0
	torso.get_node("LeftArm").rotation.x = .05*sin(t*2)
	torso.get_node("RightArm").rotation.x = 0
	if task>=0:
		var swing := sin(seconds*4)
		var arm := torso.get_node("LeftArm") as Node3D
		match task:
			0: torso.get_node("RightArm").rotation.x = -.82-.74*swing
			1,2,3,5,7:
				arm.rotation.x = -.86-.24*swing
				torso.rotation.y = .29*sin(seconds*2.0)
				head.rotation.x = .24
			4:
				head.rotation.x = .25+.16*sin(seconds)
				arm.rotation.x = -.8
			6: head.rotation.y = .75*sin(seconds*.9)
		return
	match profile.habit:
		"watchful": head.rotation.y = .43*sin(t)
		"nodding": head.rotation.x = .25*beat*sin(5*t)
		"foot_tap": torso.get_node("LeftLeg/LeftShin").rotation.x = -.18*beat*absf(sin(6*t))
		"sway": torso.rotation.y = .12*sin(t)
		"curious": head.rotation.z = .22*beat


func _process(delta: float) -> void:
	elapsed += delta
	pose(elapsed)
	preload("res://scripts/combat_pose.gd").apply(self,torso)
