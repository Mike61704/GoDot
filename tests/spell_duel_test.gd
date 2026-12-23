extends SceneTree

const Live = preload("res://scripts/living_world.gd")
const Audio = preload("res://scripts/play_audio.gd")
const STEP := .05

class Arena extends "res://tests/realms_test.gd".Fixture:
	var wall := false
	func get_block_world(_x:int, _y:int, z:int) -> int:
		return Blocks.Id.STONE if wall and z == -3 else Blocks.Id.AIR

var arena := Arena.new()
var live := Live.new()
var spells
var mage: Dictionary

func _initialize(): run.call_deferred()

func advance(frames:int, target:Variant = "player") -> void:
	for i in frames:
		live.clock += STEP
		spells.tick(live, STEP)
		if target != null: spells.cast(live, mage, target, STEP)

func capture(stage:String) -> void:
	if DisplayServer.get_name() == "headless": return
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path("user://spell_duel_" + stage + ".png")
	var result := root.get_texture().get_image().save_png(path)
	assert(result == OK)
	print(path)

func setup_view() -> void:
	var cam := Camera3D.new()
	arena.add_child(cam)
	cam.position = Vector3(1.85, 1.62, .25)
	cam.look_at(Vector3(0, 1.12, -4.8))
	cam.fov = 45
	var sun := DirectionalLight3D.new()
	arena.add_child(sun)
	sun.rotation_degrees = Vector3(-48, 30, 0)
	sun.shadow_enabled = true
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = PlaneMesh.new()
	floor_mesh.mesh.size = Vector2(30,30)
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color("586068")
	floor_mesh.material_override = stone
	arena.add_child(floor_mesh)

func run():
	set_meta("audio_probe", true)
	root.add_child(arena)
	arena.add_child(arena.player)
	arena.add_child(arena._inventory)
	arena.add_child(live)
	live.set_physics_process(false)
	arena.player.position = Vector3.UP * .84
	live.add_actor("mage", "enemy", "necromancer", Vector3.FORWARD * 6)
	mage = live.actors.mage
	spells = preload("res://scripts/spell_duel.gd").new()
	var hp := live.health
	advance(1)
	for i in 20:
		assert(spells.cast(live, mage, "player", STEP))
	assert(spells.bolts.is_empty(), "Duplicate AI requests must not speed up a charge")
	advance(9)
	assert(mage.aim == "player" and Audio.deadlines.has("magic.cast_start"))
	advance(10)
	assert(live.health == hp and spells.bolts.size() == 1)
	var start:Vector3 = spells.bolts[0].fx.position
	advance(3)
	assert(spells.bolts[0].fx.position.z > start.z and live.health == hp)
	advance(20)
	assert(live.health < hp and spells.bolts.is_empty() and not mage.has("aim"))
	# Fresh scene, no stored cooldown or in-flight effects.
	live.save()
	live.queue_free()
	await process_frame
	live = Live.new()
	arena.add_child(live)
	live.set_physics_process(false)
	spells = preload("res://scripts/spell_duel.gd").new()
	live.add_actor("mage", "boss", "necromancer", Vector3.FORWARD * 6)
	mage = live.actors.mage
	hp = live.health
	advance(10)
	arena.wall = true
	advance(20)
	assert(spells.charges.is_empty() and spells.bolts.is_empty() and not mage.has("aim"))
	arena.wall = false
	advance(20)
	assert(spells.bolts.size() == 1)
	arena.wall = true
	advance(20, null)
	assert(spells.bolts.is_empty() and live.health == hp and Audio.deadlines.has("magic.fizzle"))
	arena.wall = false
	advance(50, null)
	advance(20)
	arena.player.position.x += 2
	advance(50, null)
	assert(live.health == hp and spells.bolts.is_empty())
	arena.player.position.x = 0
	arena._inventory.equipped.shield = 568
	live.guarding = true
	advance(40)
	assert(live.health == hp and live.stamina == 82 and live.blocked)
	live.guarding = false
	advance(50, null)
	advance(8)
	live.player_hit(mage, 1)
	advance(25, null)
	assert(spells.charges.is_empty() and spells.bolts.is_empty() and live.health == hp)
	mage.hp = mage.max_hp / 2
	if DisplayServer.get_name() != "headless":
		await create_timer(.72).timeout
	setup_view()
	await capture("idle")
	advance(18)
	await capture("charge")
	assert(spells.bolts.is_empty(), "Boss fan should have a longer warning")
	advance(8)
	assert(spells.bolts.size() == 3)
	advance(10, null)
	await capture("fan")
	assert(absf(spells.bolts[0].fx.position.x - spells.bolts[2].fx.position.x) > 1)
	live.remove_actor("mage")
	advance(10, null)
	assert(spells.bolts.is_empty() and live.health == hp)
	for kind in ["witch", "sorcerer"]:
		live.add_actor("friend", "town", kind, Vector3.FORWARD * 6)
		live.add_actor("foe", "enemy", "zombie", Vector3.BACK * 2)
		mage = live.actors.friend
		var foe:Dictionary = live.actors.foe
		var before:int = foe.hp
		assert(not spells.cast(live, mage, "player", STEP))
		advance(52, foe)
		assert(foe.hp < before and live.health == hp and spells.bolts.is_empty())
		live.remove_actor("friend")
		live.remove_actor("foe")
		live.add_actor("hostile", "enemy", kind, Vector3.FORWARD * 6)
		mage = live.actors.hostile
		advance(12)
		if DisplayServer.get_name() != "headless": await create_timer(.38).timeout
		await capture(kind)
		advance(34)
		assert(live.health < hp)
		hp = live.health
		live.remove_actor("hostile")
	live.add_actor("defender", "citizen", "sorcerer", Vector3.FORWARD * 6)
	mage = live.actors.defender
	mage.power = 6
	live.add_actor("raider", "enemy", "zombie", Vector3.BACK * 2)
	var raider:Dictionary = live.actors.raider
	var xp := live.xp
	live.player_hit(raider, raider.hp - 3)
	advance(20, raider)
	assert(spells.bolts.size() == 1 and raider.hp == 3)
	advance(50, null) # Resolve the hit and let the defender recover.
	assert(not live.actors.has("raider") and spells.bolts.is_empty())
	assert(live.xp == xp + 10 and arena._inventory.coins.has("raider/1"), "Guild mage finish must credit the player's assist")
	live.add_actor("warden", "boss", "necromancer", Vector3.BACK * 2)
	var boss:Dictionary = live.actors.warden
	boss.hp = 3
	xp = live.xp
	advance(20, boss)
	assert(spells.bolts.size() == 1 and boss.hp == 3)
	advance(20, null)
	assert(boss.hp == 1 and not live.state.has("dead/warden"), "Guild mage must leave an unassisted boss alive")
	assert(live.xp == xp and not arena._inventory.rewards.has("crypt_bounty/warden"))
	live.player_hit(boss, 1)
	assert(arena._inventory.rewards.has("crypt_bounty/warden"))
	# Allow the last positional hurt sounds to drain before tearing down the mixer.
	await create_timer(2.0).timeout
	arena.queue_free()
	await create_timer(.4).timeout
	print("SPELL_DUEL_OK")
	quit()
