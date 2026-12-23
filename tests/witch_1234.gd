extends SceneTree

const Fixture = preload("res://tests/realms_test.gd").Fixture
const Live = preload("res://scripts/living_world.gd")
const START := Vector3(30.31752, 78.85082, 153.61337)
const FIRST := "vault/(0, 0)/guard0"

const KEY := "vault/(0, 0)/guard1"
const ROOM := Vector3(24.5, 78.85, 189.5)

class Player extends CharacterBody3D:
	var inventory_open := false
	func captured() -> bool: return true

func _initialize(): run.call_deferred()

func run():
	var region := WorldGen.generate_region(1234, 0, 0)
	var missing_coins := 0
	for trial in 9:
		var w := Fixture.new()
		root.add_child(w)
		w._cfg_seed = 1234
		w.player.free()
		w.player = Player.new()
		w.add_child(w.player)
		w.add_child(w._inventory)
		w.regions[Vector2i.ZERO] = region
		w.player.position = START
		w._inventory.equipped = {"head":254, "weapon":202}
		var cam := Camera3D.new()
		w.player.add_child(cam)
		cam.position.y = .65
		var live := Live.new()
		w.add_child(live)
		live.state["dead/" + FIRST] = 1
		var result: String = await fight(live, cam, trial)
		if FileAccess.file_exists(live.path):
			DirAccess.remove_absolute(live.path)
			DirAccess.remove_absolute(w.folder)
		w.free()
		if result == "missing coins":
			missing_coins += 1
		elif result != "ok":
			push_error("WITCH_1234 trial %d: %s" % [trial, result])
			quit(1)
			return
	if missing_coins:
		push_error("WITCH_1234_FAIL missing witch coin drops=%d/6 despawns=3" % missing_coins)
		quit(1)
		return
	print("WITCH_1234_OK trials=9 kills=6 despawns=3")
	quit()

func bolt(live) -> bool:
	for b in live.spells.bolts:
		if b.actor.key == KEY: return true
	return false

func slash(live, cam, witch) -> bool:
	cam.look_at(live.body_bounds(witch).get_center())
	return live.strike(cam, 4.0, true)

func fight(live, cam, trial:int) -> String:
	await physics_frame
	await physics_frame
	if live.actors.has(FIRST) or not live.actors.has(KEY): return "wrong vault population"
	if live.level != 1 or live.health != 20 or live.world._inventory.active_item() != 202: return "wrong loadout"
	var witch: Dictionary = live.actors[KEY]
	if witch.title != "Veteran Witch" or witch.hp != 38: return "wrong opponent"
	if trial == 0: print("entry=", live.vaults.active[Vector2i.ZERO].plan.entry, " witch=", witch.home, " combat=", ROOM)
	# Jump from the recorded save position into guard1's generated room.
	live.world.player.position = ROOM
	for i in 120:
		await physics_frame
		if live.spells.charges.has(KEY): break
	if not live.spells.charges.has(KEY): return "no cast"
	for i in trial * 4: await physics_frame
	# Iron sword: 8 base damage, doubled while interrupting the cast.
	if not slash(live, cam, witch) or witch.hp != 22: return "counterstrike failed: hp=%d" % witch.hp
	await physics_frame
	if live.spells.charges.has(KEY) or bolt(live): return "interrupted spell survived"
	for i in 150:
		await physics_frame
		if bolt(live): break
	if not bolt(live): return "no projectile"
	for i in 60:
		await physics_frame
		if not bolt(live): break
	if live.health != 16 or bolt(live): return "projectile impact: hp=%d" % live.health
	for hp in [14, 6]:
		if not slash(live, cam, witch) or witch.hp != hp: return "expected %d HP, got %d" % [hp, witch.hp]
		for i in 24: await physics_frame
	if not live.hud.last.has("Veteran Witch") or live.focused_enemy.key != KEY: return "lost HUD focus"
	var windup := trial % 3 == 0
	var unload := trial % 3 == 2
	for i in 180:
		await physics_frame
		if windup and live.spells.charges.has(KEY): break
		if not windup and bolt(live): break
	if windup and not live.spells.charges.has(KEY): return "missing low HP cast"
	if not windup and not bolt(live): return "missing low HP bolt"
	var body: Node3D = witch.node
	if unload:
		live.world.player.position = Vector3(128, 100, 128)
		live.next_scan = live.clock
	elif not slash(live, cam, witch) or witch.hp > 0: return "finisher failed"
	# Inspect before collection. A failed economy.roll can log a script error
	# yet return zero and let the rest of the death animation complete.
	var coins: Array = live.world._inventory.coins.get(KEY + "/1", [])
	if unload and not coins.is_empty(): return "despawn granted coins"
	for i in 3: await physics_frame
	if live.actors.has(KEY) or live.spells.charges.has(KEY) or bolt(live): return "stale actor or magic"
	if live.state.has("dead/" + KEY) == unload: return "incorrect death state"
	if unload == is_instance_valid(body): return "incorrect corpse lifetime"
	for i in 280: await physics_frame
	if is_instance_valid(body) or live.actors.has(KEY): return "body or actor survived cleanup"
	if not unload and (coins.size() != 4 or coins[3] <= 0): return "missing coins"
	return "ok"
