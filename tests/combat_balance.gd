extends SceneTree

const Live = preload("res://scripts/living_world.gd")
const DT := 1.0 / 60.0

class Player extends CharacterBody3D:
	var inventory_open := false
	func captured() -> bool: return true

class Ring extends "res://tests/realms_test.gd".Fixture:
	func get_block_world(_x:int, y:int, _z:int) -> int:
		return Blocks.Id.STONE if y < 80 else Blocks.Id.AIR

func _initialize(): run.call_deferred()

func arena(weapon:int) -> Live:
	var w := Ring.new()
	root.add_child(w)
	w.player.free()
	w.player = Player.new()
	w.add_child(w.player)
	w.add_child(w._inventory)
	w.regions[Vector2i.ONE] = {}
	w.player.position = Vector3(128,80.84,128)
	w._inventory.equipped.weapon = weapon
	var cam := Camera3D.new()
	w.player.add_child(cam)
	cam.position.y = .65
	var sim := Live.new()
	w.add_child(sim)
	sim.set_physics_process(false)
	sim.next_scan = INF
	return sim

func cleanup(sim):
	var w = sim.world
	if FileAccess.file_exists(sim.path):
		DirAccess.remove_absolute(sim.path)
		DirAccess.remove_absolute(w.folder)
	w.free()

# Stationary player holding attack; real swing clock, AI, counterstrikes and loot.
func duel(level:int, weapon:int, kind:String, rank:int, boss:bool) -> int:
	var sim := arena(weapon)
	var cam:Camera3D = sim.world.player.get_child(0)
	sim.level = level
	sim.stats.Strength = 2 * (level - 1)
	sim.health = sim.max_health
	sim.add_actor("duel", "boss" if boss else "enemy", kind, Vector3(128,80,126.5), rank)
	var a:Dictionary = sim.actors.duel
	var swing := ArmSwing.new()
	swing.configure(weapon)
	swing.set_held(true)
	swing.begin_swing()
	var hits := 0
	var frames := 0
	while a.hp > 0 and frames < 1200:
		frames += 1
		sim._physics_process(DT)
		assert(sim.hurt_until - sim.clock < 2, "Player died during measurement")
		swing.tick(DT)
		if swing.struck:
			cam.look_at(sim.body_bounds(a).get_center())
			if sim.strike(cam,4,true): hits += 1
	print("L%d weapon=%d %s R%d hp=%d hits=%d TTK=%.3fs player=%d" % [level,weapon,kind,rank,a.max_hp,hits,frames*DT,sim.health])
	if weapon == 566: assert(sim.health < sim.max_health, "Dagger locked out retaliation")
	assert(a.hp <= 0 and not sim.actors.has("duel"))
	cleanup(sim)
	return frames

func pressure(kind:String, rank:int) -> Dictionary:
	var sim := arena(202)
	sim.add_actor("foe","enemy",kind,Vector3(128,80,120),rank)
	var a:Dictionary = sim.actors.foe
	var start := -1.0
	var velocity := 0.0
	var release := -1.0
	for i in 360:
		sim._physics_process(DT)
		if a.has("aim") and start < 0: start = sim.clock
		if release < 0 and not sim.spells.bolts.is_empty():
			release = sim.clock
			velocity = sim.spells.bolts[0].velocity.length()
		if sim.health < sim.max_health: break
	assert(start >= 0 and sim.health < sim.max_health)
	var result := {"start":start,"impact":sim.clock,"release":release,"speed":velocity,"recovery":a.attack-sim.clock}
	print(kind," rank=",rank," ",result)
	cleanup(sim)
	return result

func scaling() -> bool:
	var sim := arena(202)
	var spawn := Vector3(128,80,124)
	sim.add_actor("starter","enemy","witch",spawn,2)
	var starter:Dictionary = sim.actors.starter
	sim.level = 13
	sim.add_actor("level","enemy","witch",spawn,2)
	sim.stats.Strength = 18
	sim.add_actor("strong","enemy","witch",spawn,2)
	sim.add_actor("warden","boss","necromancer",spawn,5)
	sim.level = 1000000
	sim.stats.Strength = 2999997
	sim.add_actor("limit","boss","necromancer",spawn,99)
	var a:Dictionary = sim.actors
	var ok:bool = starter.hp == 38 and starter.power == 3 and a.level.hp > starter.hp
	ok = ok and a.strong.hp > a.level.hp and a.strong.power > a.level.power
	ok = ok and a.limit.rank == 5 and a.limit.hp == a.warden.hp and a.limit.power == a.warden.power
	cleanup(sim)
	return ok

func run():
	var spider := pressure("giant_spider",1)
	var goblin := pressure("goblin",1)
	var elite := pressure("goblin",3)
	var mage := pressure("sorcerer",3)
	var ok:bool = scaling() and spider.start < 1.3 and elite.start < goblin.start and elite.recovery < goblin.recovery
	ok = ok and goblin.recovery < 1.4 and mage.speed >= 10 and mage.release - mage.start >= .79
	for level in [1,3,10,20]:
		var dagger := duel(level,566,"troll",2,false)
		var sword := duel(level,202,"troll",2,false)
		ok = ok and dagger >= sword and sword >= 60
		var boss := duel(level,202,"necromancer",2,true)
		ok = ok and boss > sword and boss < 1150
		if level>=10: ok = ok and boss>=540 and dagger>=240
	if not ok:
		push_error("Pressure, spell warning or TTK out of bounds")
		quit(1)
		return
	print("COMBAT_BALANCE_OK")
	quit()
