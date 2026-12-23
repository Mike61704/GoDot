extends SceneTree

const Live = preload("res://scripts/living_world.gd")
const Audio = preload("res://scripts/play_audio.gd")

class Arena extends "res://tests/realms_test.gd".Fixture:
	var wall := false
	func get_block_world(_x:int, _y:int, z:int) -> int:
		return Blocks.Id.STONE if wall and z == -3 else Blocks.Id.AIR

var arena := Arena.new()
var live := Live.new()
var magic
var cam := Camera3D.new()

func _initialize(): run.call_deferred()

func step(dt:float):
	live.clock += dt
	magic.tick(live, dt)

func equip(id:int):
	if not arena._inventory.select_item(id):
		assert(arena._inventory.add(id) == 1)
		assert(arena._inventory.select_item(id))
	step(.001)

func capture(stage:String):
	if DisplayServer.get_name() == "headless": return
	await process_frame
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path("user://magic_" + stage + ".png")
	assert(root.get_texture().get_image().save_png(path) == OK)
	print(path)

func setup_view():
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
	cam.name = "Camera3D"
	arena.player.add_child(cam)
	cam.position.y = 1.4
	live.add_actor("target", "enemy", "troll", Vector3.FORWARD * 7)
	var foe:Dictionary = live.actors.target
	var hp:int = foe.hp
	setup_view()
	await capture("ready")
	if not ResourceLoader.exists("res://scripts/player_magic.gd"):
		print("FAIL: no ranged Sun Codex cast")
		quit(1)
		return
	magic = load("res://scripts/player_magic.gd").new()
	equip(580)
	live.mana = 14
	assert(not magic.cast(live,580) and live.mana == 14)
	live.mana = 15
	assert(magic.cast(live,580) and live.mana == 0)
	step(.15)
	await capture("sun")
	assert(foe.hp == hp and Audio.deadlines.has("magic.ember"))
	step(.4)
	assert(foe.hp < hp)
	var struck:int = foe.hp
	step(2.5)
	assert(foe.hp < struck)
	foe.hp = hp
	live.mana = 100
	equip(581)
	assert(magic.handles(581) and "20 mana" in magic.prompt)
	live.guarding = true
	assert(not magic.cast(live,581))
	live.guarding = false
	assert(magic.cast(live,581) and live.mana == 80)
	equip(580)
	assert(not magic.cast(live,580) and live.mana == 80)
	step(.15)
	await capture("moon")
	step(.4)
	assert(foe.hp < hp and Audio.deadlines.has("magic.frost"))
	assert(foe.frost_until > live.clock + 1.5)
	await capture("chilled")
	step(4)
	assert(foe.frost_until <= live.clock)
	var before_wall:int = foe.hp
	assert(magic.cast(live,580))
	step(.06)
	arena.wall = true
	step(2)
	assert(foe.hp == before_wall and magic.bolts.is_empty() and live.mana == 65)
	arena.wall = false
	equip(574)
	foe.hp = 11
	live.mana = 24
	assert(not magic.cast(live,574) and live.mana == 24)
	live.mana = 25
	assert(magic.cast(live,574) and live.mana == 0)
	step(.55)
	assert(foe.hp == 1)
	step(.85)
	assert(not live.actors.has("target") and live.xp > 0)
	var reward:int = live.xp
	step(3)
	assert(live.xp == reward and arena._inventory.packs.size() == 1)
	equip(575)
	live.mana = 100
	live.add_actor("next", "boss", "troll", Vector3.FORWARD * 9)
	if DisplayServer.get_name() != "headless": await create_timer(4.7).timeout
	assert(magic.cast(live,575) and live.mana == 75)
	step(.65)
	assert(live.actors.next.frost_until > live.clock)
	step(4)
	equip(584)
	var boss:Dictionary = live.actors.next
	var before_wand:int = boss.hp
	live.stats.Intelligence = 2
	assert(magic.cast(live,584) and live.mana == 65)
	step(.15)
	await capture("star")
	step(.55)
	assert(boss.hp == before_wand - 7 and Audio.deadlines.has("magic.cast_start"))
	step(1)
	equip(576)
	assert(not magic.cast(live,576) and live.mana == 65)
	live.health -= 2
	assert(magic.cast(live,576) and live.health == live.max_health and live.mana == 40)
	await capture("mend")
	assert(Audio.deadlines.has("magic.grove"))
	live.health -= 10
	live.save()
	var restored := Live.new()
	arena.add_child(restored)
	restored.set_physics_process(false)
	var fresh = load("res://scripts/player_magic.gd").new()
	fresh.tick(restored,2)
	assert(not fresh.cast(restored,576) and restored.mana == 40)
	fresh.tick(restored,6.1)
	assert(fresh.cast(restored,576) and restored.mana == 15)
	step(1)
	equip(580)
	assert(not magic.cast(live,575))
	live.mana = 100
	var block := StaticBody3D.new()
	var panel := CollisionShape3D.new()
	panel.shape = BoxShape3D.new()
	panel.shape.size = Vector3(3,4,.06)
	block.add_child(panel)
	arena.add_child(block)
	block.position = Vector3(0,1,-4)
	await physics_frame
	await physics_frame
	var sheltered:int = boss.hp
	assert(magic.cast(live,580))
	step(1.1)
	assert(boss.hp == sheltered, "Scene wall must stop a bolt even without nearby homes")
	block.queue_free()
	await physics_frame
	boss.node.position.z = -30
	assert(magic.cast(live,580))
	step(2)
	assert(boss.hp == sheltered and live.mana == 70 and magic.bolts.is_empty())
	boss.node.position.z = -7
	assert(magic.cast(live,580))
	step(.6)
	assert(boss.hp < sheltered)
	live.remove_actor("next")
	live.add_actor("next", "boss", "troll", Vector3.FORWARD * 7)
	var replacement:Dictionary = live.actors.next
	step(3)
	assert(replacement.hp == replacement.max_hp and magic.burns.is_empty())
	equip(574)
	live.stats.Intelligence = 0
	live.mana = 0
	for effect in ["bolt", "burn"]:
		live.add_actor(effect, "enemy", "troll", Vector3.FORWARD * 4)
		var target:Dictionary = live.actors[effect]
		target.hp = 1 if effect == "bolt" else 11
		var xp_before:int = live.xp
		arena._inventory.set_creative(true)
		assert(magic.cast(live,574) and live.mana == 0)
		var fx:Node3D = magic.bolts.front().fx
		if effect == "burn":
			step(.4)
			assert(target.hp == 1 and magic.burns.has(effect))
		arena._inventory.set_creative(false)
		step(1.2)
		assert(target.hp == 1 and live.xp == xp_before, "Creative %s damaged a Survival target" % effect)
		assert(magic.bolts.is_empty() and magic.burns.is_empty() and fx.is_queued_for_deletion())
		live.remove_actor(effect)
	await create_timer(2.3).timeout
	arena.queue_free()
	await create_timer(.4).timeout
	print("PLAYER_MAGIC_OK")
	quit()
