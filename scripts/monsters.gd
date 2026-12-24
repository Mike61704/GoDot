extends Node3D
## Visual actors only. +Z forward. Seeded independently from world generation.
const Gear := preload("res://scripts/frontier_assets.gd")
const CaveRigs = preload('res://scripts/cave_encounters_rigs.gd')
const CharterRigs=preload('res://scripts/charter_beast_rigs.gd')
# Contract actors carry neither a hunting drop nor a roaming spawn weight.
const CONTRACT_KINDS := ['wicker_wisp','bell_revenant']
const KINDS := ["silex_mite","chimejaw","skeleton","zombie","goblin","orc","bandit","troll",
	"dark_knight","necromancer","giant_spider","ghost","slime","dragon"]
const LOADOUTS := {
	"skeleton":[562,566,567],"zombie":[0,566,565],"goblin":[566,565,567],
	"orc":[563,564,565],"bandit":[562,565,566],"troll":[564,565,567],
	"dark_knight":[563,567,582],"necromancer":[574,575,576,584]}
const SCALES := {"goblin":.69,"orc":1.22,"troll":1.65,"dark_knight":1.13}
const HIDES := {
	"silex_mite":["773f39","854734","584456"],"chimejaw":["546a72","507973","556486"],
	"skeleton":["e8ddbc","cbc5b6","c5a680"],"zombie":["819057","74a58a","968879"],
	"goblin":["70a339","979633","39856a"],"orc":["4c773e","788843","557065"],
	"bandit":["794936","b67550","dfac83"],"troll":["748895","70967e","898079"],
	"ghost":["accbec","a6e5d7","c9b4f7"],"slime":["72bd35","3295a2","ab57c6","e09c30"],
	"giant_spider":["422a46","312e37","632f28"],"dragon":["9e3337","277367","52447b","364b63"]}
const CLOTH := ["a2363c","486a91","8655a1","ad6a33","387665","73355a"]
const GLOW := ["ff641c","66ffb0","86dfff","f873ff","ffcd53"]
var profile: Dictionary
var body: Node3D
var elapsed := 0.0
var rest_y: float


static func create(kind: String, world_seed: int, spawn_id: int) -> Node3D:
	if kind not in KINDS and kind not in CONTRACT_KINDS:
		return null
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%s/%d/%d" % [kind,world_seed,spawn_id]).hash()
	var actor = new()
	var weapons: Array = LOADOUTS.get(kind,[0])
	var hides: Array = HIDES.get(kind,["ad9e85","909898","664c44"])
	var colors := {"Hide":hides[rng.randi_range(0,hides.size()-1)],
		"Mantle":CLOTH[rng.randi_range(0,CLOTH.size()-1)],"Glow":GLOW[rng.randi_range(0,GLOW.size()-1)]}
	var weapon: int = weapons[rng.randi_range(0,weapons.size()-1)]
	var shield := 0
	if kind in ["goblin","bandit","skeleton","orc","dark_knight"] and weapon not in [562,563,564] and rng.randf()<.55:
		shield = [568,569,570,583][rng.randi_range(0,3)]
	actor.profile = {"kind":kind,"colors":colors,"weapon":weapon,"shield":shield,
		"crest":rng.randf()<.55,"size":float(SCALES.get(kind,1))*rng.randf_range(.92,1.09),
		"phase":rng.randf_range(0,TAU),"tempo":rng.randf_range(1.3,2.4)}
	var rig:Node3D
	if kind in CONTRACT_KINDS:
		rig=CharterRigs.new().build_beast(kind,colors,rng)
		actor.profile.size=minf(1,actor.profile.size)
	elif kind in ['silex_mite','chimejaw']:
		rig=CaveRigs.build(kind)
		actor.profile.size=minf(1,actor.profile.size)
	else:
		var scene := load("res://assets/models/foe_"+kind+".glb") as PackedScene
		rig=scene.instantiate()
	actor.add_child(rig)
	actor.body = rig.find_child("Body",true,false)
	actor.rest_y = actor.body.position.y
	actor.scale = Vector3.ONE*float(actor.profile.size)
	if not actor.profile.crest:
		rig.find_child("Crest",true,false).free()
	var dyes := {}
	for part in rig.find_children("*","MeshInstance3D",true,false):
		for i in part.mesh.get_surface_count():
			var mat: StandardMaterial3D = part.mesh.surface_get_material(i)
			var key := mat.resource_name
			if not colors.has(key):
				continue
			if not dyes.has(key):
				var copy := mat.duplicate() as StandardMaterial3D
				copy.albedo_color = Color(colors[key])
				if key == "Glow":
					copy.emission_enabled = true
					copy.emission = copy.albedo_color
				if key == "Hide" and kind == "ghost":
					copy.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
					copy.albedo_color.a = .71
				dyes[key] = copy
			part.set_surface_override_material(i,dyes[key])
	if weapon:
		actor.equip(weapon,false)
	if shield:
		actor.equip(shield,true)
	actor.pose(0)
	return actor


func equip(id: int, shield: bool) -> void:
	var hand := body.get_node("LeftArm/LeftHand" if shield else "RightArm/RightHand")
	var item := MeshInstance3D.new()
	item.name = "Shield" if shield else "Weapon"
	item.mesh = Gear.model(id)
	var grip: Array = Items.prop(id,"grip_units",[])
	if not shield:
		# Extend the elbow and counter-rotate the grip so the blade clears the shoulder.
		hand.rotation.x = -.95
		item.rotation = Vector3(1.18,0,.26)
	item.scale = Vector3.ONE * (.73 if shield else .88)
	var socket := Vector3(0,-8,3 if shield else 1)/32.0
	item.position = socket - item.basis * (Vector3(grip[0],grip[1],grip[2])/32.0)
	hand.add_child(item)


func pose(seconds: float) -> void:
	var t: float = seconds*profile.tempo+profile.phase
	var wave := sin(t)
	match profile.kind:
		'wicker_wisp','bell_revenant': CharterRigs.idle(self,body,profile.kind,t)
		'silex_mite','chimejaw':
			CaveRigs.pose(body,profile.kind=='silex_mite',t,get_meta('gait',Vector2.ZERO))
			if has_meta('swing_start'):
				var progress:float=(get_parent().clock-get_meta('swing_start'))/get_meta('windup')
				CaveRigs.strike(body,profile.kind=='silex_mite',progress)
		"dragon":
			body.get_node("WingL").rotation.z = -.22*wave
			body.get_node("WingR").rotation.z = .22*wave
			body.get_node("Tail").rotation.y = .23*wave
			body.get_node("Neck").rotation.x = .06*cos(t)
		"slime":
			body.scale = Vector3(1-.055*wave,1+.11*wave,1-.055*wave)
		"ghost":
			body.position.y = rest_y+.095*wave
			body.get_node("RightArm").rotation.z = -.25+.17*wave
			body.get_node("LeftArm").rotation.z = .25-.17*wave
		"giant_spider":
			body.get_node("Head").rotation.x = .16*wave
			for j in 4:
				body.get_node("L"+str(j)).rotation.y = .075*sin(t+j)
				body.get_node("R"+str(j)).rotation.y = -.075*sin(t+j)
		_:
			body.get_node("Head").rotation.y = .22*wave
			body.get_node("RightArm").rotation.z = -.13
			body.get_node("RightArm").rotation.x = -.08+.04*wave
			body.get_node("LeftArm").rotation.x = -.1-.06*wave
			if profile.kind == "zombie":
				body.get_node("LeftArm").rotation.x = -1.28+.12*wave
			preload('res://scripts/stride.gd').apply(self,body,t,false)


func _process(delta: float) -> void:
	elapsed += delta
	pose(elapsed)
	preload("res://scripts/combat_pose.gd").apply(self,body)
