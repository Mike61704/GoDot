extends "res://tests/player_magic_test.gd"

func run():
	set_meta("audio_probe", true)
	root.add_child(arena)
	arena.player.free()
	arena.player = preload("res://tests/combat_balance.gd").Player.new()
	arena.add_child(arena.player)
	arena.regions[Vector2i.ZERO] = {}
	live.next_scan = INF
	arena.add_child(arena._inventory)
	arena.add_child(live)
	live.set_physics_process(false)
	arena.player.position.y = .84
	cam.name = "Camera3D"
	arena.player.add_child(cam)
	cam.position.y = .55
	setup_view()
	magic = preload("res://scripts/player_magic.gd").new()
	equip(574)
	live.add_actor("mage", "enemy", "witch", Vector3.FORWARD * 8)
	var mage:Dictionary = live.actors.mage
	var hp := live.health
	advance(21)
	await capture("incoming")
	live.mana = 25
	assert(magic.cast(live, 574) and live.mana == 0)
	step(.25)
	await capture("exchange")
	assert(live.spells.bolts.size() == 3, "Ranged witch must cover three lanes")
	assert(core(live.spells.bolts[0].fx) >= .25 and core(magic.bolts[0].fx) >= .16)
	var before:int = mage.hp
	step(.35)
	assert(mage.hp < before)
	advance(20)
	assert(live.health < hp)
	live.remove_actor("mage")
	live.add_actor("mage", "enemy", "sorcerer", Vector3.FORWARD * 8)
	advance(18)
	assert(live.spells.bolts.size() == 1)
	arena.player.position.x = 1.5
	hp = live.health
	advance(12)
	assert(live.spells.charges.has("mage"), "Sorcerer should telegraph a second shot")
	advance(6)
	assert(live.health == hp and live.spells.bolts.size() == 2)
	assert(live.spells.bolts[0].velocity.x == 0 and live.spells.bolts[1].velocity.x > 0, "Second shot should adjust for the first dodge")
	advance(18)
	assert(live.health < hp and live.spells.charges.is_empty())
	advance(45)
	assert(live.spells.charges.has("mage"))
	assert(live.spells.bolts.size() == 1)
	arena.wall = true
	hp = live.health
	advance(35)
	assert(live.health == hp and live.spells.charges.is_empty() and live.spells.bolts.is_empty())
	live.remove_actor("mage")
	arena.wall = false
	for start_x in [0.0, 4.0]:
		live.add_actor("mage", "enemy", "witch", Vector3.ZERO)
		mage = live.actors.mage
		arena.player.position = Vector3(start_x, 8, 0)
		assert(live.spells.cast(live, mage, "player", .05))
		assert(live.spells.charges.mage.fan == (start_x == 4.0), "Only horizontal range should trigger a fan warning")
		arena.player.position.x = start_x * .25
		live.spells.tick(live, .75)
		assert(live.spells.cast(live, mage, "player", .75))
		assert(live.spells.bolts.size() == 1, "Vertical and steep shots must not stack witch bolts")
		live.remove_actor("mage")
		live.spells.tick(live, .05)
	await create_timer(2).timeout
	arena.queue_free()
	await process_frame
	await process_frame
	print("MAGIC57_OK")
	quit()

func core(fx:Node3D) -> float:
	return fx.get_child(0).mesh.size.x * fx.scale.x

func advance(frames:int):
	for i in frames:
		live._physics_process(.05)
