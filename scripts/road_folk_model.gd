extends Node3D
## One transient silhouette. Its mount is tack and scenery, never a herd actor.
const People = preload('res://scripts/townsfolk.gd')
const Fauna = preload('res://scripts/fauna.gd')
const Tack = preload('res://scripts/horse_ride_tack.gd')
const Gear = preload('res://scripts/frontier_assets.gd')
const Audio = preload('res://scripts/play_audio.gd')
var horse:Node3D
var person
var phase := 0.0
var low := false
var weight := 0.0
var spear:MeshInstance3D

# Disable the resident idle process after Godot enables it on tree entry.
func _ready(): person.set_process(false)

func dress(mounted:bool,world_seed:int,id:int):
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
	person.pose(live.clock)
	person.actions.equipment.hide()
	person.torso.rotation.x = 0.0
	if horse:
		for side in ['Left','Right']:
			var hip:Node3D = person.torso.get_node(side+'Leg')
			hip.rotation = Vector3(-.61,0,.69 if side=='Left' else -.69)
			hip.get_node(side+'Shin').rotation = Vector3(.82,0,-.75 if side=='Left' else .75)
		person.torso.rotation.x = .075+.052*weight*sin(phase*2)
		person.actions.left.rotation.x = -1.02+.035*sin(phase)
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
	if nearby and (before<PI)!=(phase<PI):
		var under := Vector3i((position-Vector3.UP*.1).floor())
		var block:int = live.world.get_block_world(under.x,under.y,under.z)
		var step := 'steps.timber' if Blocks.required_tool(block)=='axe' else 'steps.gravel'
		Audio.emit(live.field,'rpg.hoof' if horse else step,position,.13)