extends SceneTree

const Live = preload("res://scripts/living_world.gd")
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool, detail:String) -> void:
	if not ok:
		failed = true
		print("WEAPON_PROGRESSION_FAIL ", detail)

func impact(live:Live, cam:Camera3D, target:Dictionary) -> int:
	target.hp = target.max_hp
	cam.look_at(live.body_bounds(target).get_center())
	check(live.strike(cam,4,false) and target.hp == target.max_hp, "aim must not damage")
	check(live.strike(cam,4,true), "missed target")
	return target.max_hp - target.hp

func run() -> void:
	var w := preload("res://tests/realms_test.gd").Fixture.new()
	root.add_child(w)
	var inv := w._inventory
	w.add_child(inv)
	w.add_child(w.player)
	inv.set_creative(false)
	var cam := Camera3D.new()
	w.player.add_child(cam)
	cam.position.y = 1.5
	var live := Live.new()
	w.add_child(live)
	live.set_physics_process(false)
	live.add_actor("target","boss","necromancer",Vector3(0,0,-3),2)
	var target:Dictionary = live.actors.target
	var damage := {}
	for id in [106,107,108,109,110,200,201,202,203,204,582]:
		check(inv.add(id) == 1 and inv.select_item(id), "hold %d" % id)
		damage[id] = impact(live,cam,target)
		check(inv.wear("weapon",id) and inv.selected_id() == 0, "equip %d" % id)
		check(impact(live,cam,target) == damage[id], "equipped differs %d" % id)
		check(inv.wear("weapon",0) and inv.remove(id), "remove %d" % id)
	print("HP lost: ",damage)
	for i in 5:
		check(damage[200+i] > damage[106+i], "sword must beat axe at tier %d" % i)
		if i > 0:
			check(damage[200+i] > damage[199+i] and damage[106+i] > damage[105+i], "upgrade %d" % i)
	check(damage[582] > damage[204], "Rune Blade must beat Diamond")
	var stats := preload("res://scripts/weapon_stats.gd")
	for id in damage:
		check(stats.base_damage(id) == damage[id], "display differs from impact %d" % id)
	for id in [101,102,103,104,105,205,562,563,564,565,566,567,571,574,575,580,581,584]:
		check(stats.base_damage(id) > 0 and stats.base_damage(id) == live.attack_power(id), "base %d" % id)
	for id in [0,206,568,576,99999]:
		check(stats.base_damage(id) == 0, "unexpected damage stat %d" % id)
	live.level = 3
	live.state.skill_paths = {"2":"Mage"}
	check(live.attack_power(576) == 0, "Mend must not gain damage from Mage")
	live.state.skill_paths = {"2":"Warrior"}
	live.stats.Strength = 3
	check(inv.add(582) == 1 and inv.wear("weapon",582), "equip Rune Blade")
	check(inv.add(200) == 1 and inv.select_item(200), "hold wooden sword over Rune Blade")
	check(impact(live,cam,target) == damage[200] + 4, "held priority, Strength and Warrior")
	inv.select_slot(inv.first_empty_slot())
	target.aim = "player"
	check(impact(live,cam,target) == 2 * (damage[582] + 4), "equipped critical")
	w.free()
	if not failed: print("WEAPON_PROGRESSION_OK")
	quit(int(failed))
