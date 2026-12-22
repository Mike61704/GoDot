extends Node3D
## One transient silhouette. Its mount is tack and scenery, never a herd actor.
const People = preload('res://scripts/townsfolk.gd')
const Fauna = preload('res://scripts/fauna.gd')
const Tack = preload('res://scripts/horse_ride_tack.gd')
const Gear = preload('res://scripts/frontier_assets.gd')
const Audio = preload('res://scripts/play_audio.gd')
var family:Array = []
var coach
var horse:Node3D
var person
var phase := 0.0
var low := false
var weight := 0.0
var spear:MeshInstance3D

# Disable the resident idle process after Godot enables it on tree entry.
func _ready():
	person.set_process(false)
	for member in family: member.set_process(false)

func dress(role:String,world_seed:int,id:int):
	if role=='family':
		person = People.create('farmer',world_seed,id)
		add_child(person)
		var child = People.create('villager',world_seed,id+1)
		child.scale = Vector3.ONE*.64
		var head:Node3D = child.torso.get_node('Head')
		head.scale *= 1.22
		if head.has_node('Beard'): head.get_node('Beard').free()
		child.profile.beard = false
		family = [child, People.create('healer',world_seed,id+2)]
		for member in family:
			add_child(member)
			member.top_level = true
			member.profile.height = member.scale.y
		var pack := MeshInstance3D.new()
		pack.mesh = Gear.model(573)
		child.torso.add_child(pack)
		pack.rotation.y = PI
		Gear.fit(pack,.55,Vector3(0,.33,-.31))
		return
	if role=='merchant':
		person = People.create('merchant',world_seed,id)
		add_child(person)
		var cargo := MeshInstance3D.new()
		cargo.name = 'Cargo'
		person.torso.add_child(cargo)
		cargo.mesh = Gear.model(522)
		Gear.fit(cargo,.59,Vector3(0,.29,-.46))
		var cloth := MeshInstance3D.new()
		person.torso.add_child(cloth)
		cloth.mesh = Gear.model(547)
		Gear.fit(cloth,.72,Vector3(0,.69,-.474))
		for side in [-1,1]:
			Tack._block(person.torso,Vector3(.181*side,.532,-.281),Vector3(.059,.149,.95),Tack.HIDE)
			Tack._block(person.torso,Vector3(.181*side,.341,-.76),Vector3(.061,.731,.034),Tack.EDGE)
			Tack._block(person.torso,Vector3(.181*side,.733,-.646),Vector3(.061,.042,.26),Tack.EDGE)
		return
	if role=='carriage':
		horse = Fauna.create('horse')
		add_child(horse)
		horse.rotation.y = -PI/2
		person = People.create('innkeeper',world_seed,id)
		coach = preload('res://scripts/road_folk_coach.gd').new()
		add_child(coach)
		coach.top_level = true
		coach.build(person,horse)
		return
	var mounted := role=='knight'

	person = People.create('knight' if mounted else 'villager',world_seed,id)
	if mounted:
		horse = Fauna.create('horse')
		add_child(horse)
		horse.rotation.y = -PI/2
		Tack.saddle(horse)
		Tack.halter(horse)
		horse.get_node('Body/Saddle').add_child(person)
		person.rotation.y = PI/2
		person.position = Vector3(-.06,.49-.6875*person.scale.y,0)
		for side in ['Left','Right']:
			var hip:Node3D = person.torso.get_node(side+'Leg')
			hip.position.x = .23 if side=='Left' else -.23
	else:
		add_child(person)
		var pack := MeshInstance3D.new()
		pack.mesh = Gear.model(573)
		person.torso.add_child(pack)
		pack.rotation.y = PI
		Gear.fit(pack,.66,Vector3(0,.39,-.31))
	spear = MeshInstance3D.new()
	spear.mesh = Gear.model(562)
	person.actions.hand.add_child(spear)
	Gear.fit(spear,2.64 if mounted else 1.8,Vector3(0,.41 if mounted else .24,.08))

func pose(live,dt:float,distance:float,nearby:bool):
	var before := phase
	phase = fposmod(phase+distance*(3.15 if horse else 4.6),TAU)
	weight = move_toward(weight,1 if distance>.001 else 0,dt*8)
	if horse:
		Fauna.pose(horse,phase,weight)
	else:
		person.set_meta('gait',Vector2(phase,weight))
	for member in family:
		var gait:Vector2 = member.get_meta('gait',Vector2(member.profile.phase,0))
		member.set_meta('gait',Vector2(fposmod(gait.x+distance*4.6/member.scale.x,TAU),weight))
		member.pose(live.clock)
		member.actions.equipment.hide()
	person.pose(live.clock)
	person.actions.equipment.hide()
	person.torso.rotation.x = 0.0
	if coach:
		coach.pose(distance,phase,weight)
	elif horse:
		for side in ['Left','Right']:
			var hip:Node3D = person.torso.get_node(side+'Leg')
			hip.rotation = Vector3(-.61,0,.69 if side=='Left' else -.69)
			hip.get_node(side+'Shin').rotation = Vector3(.82,0,-.75 if side=='Left' else .75)
		person.torso.rotation.x = .075+.052*weight*sin(phase*2)
		person.actions.left.rotation.x = -1.02+.035*sin(phase)
	if spear: _thrust(live)
	if nearby and (before<PI)!=(phase<PI):
		var under := Vector3i((position-Vector3.UP*.1).floor())
		var block:int = live.world.get_block_world(under.x,under.y,under.z)
		var step := 'steps.timber' if Blocks.required_tool(block)=='axe' else 'steps.gravel'
		Audio.emit(live.field,'rpg.hoof' if horse else step,position,.13)

func _thrust(live):
	person.actions.right.rotation.x = -.55+.13*sin(phase)*weight
	var thrust := 0.0
	if has_meta('swing_start'):
		var time:float = live.clock-get_meta('swing_start')
		thrust = smoothstep(.09,.24,time)*(1-smoothstep(.29,.58,time))
		person.actions.right.rotation.x += .48*smoothstep(0,.09,time)*(1-smoothstep(.09,.24,time))-.74*thrust
		if time>.58: remove_meta('swing_start')
	person.torso.rotation.x += .15*thrust
	var pitch := (2.38 if low else 2.15) if horse else (1.94 if low else 1.72)
	person.actions.hand.rotation.x = lerpf(.55,pitch,thrust)-person.actions.right.rotation.x-person.torso.rotation.x