extends SceneTree
func _initialize(): run.call_deferred()
func run():
	var w = preload('res://tests/realms_test.gd').Fixture.new()
	root.add_child(w)
	w.add_child(w._inventory)
	w.add_child(w.player)
	var live = preload('res://scripts/living_world.gd').new()
	w.add_child(live)
	live.set_physics_process(false)
	w._inventory.set_creative(false)
	live.level = 4
	var base = [live.attack_power(566),live.attack_power(205),live.attack_power(574),live.resist(),live.resist(true)]
	for path in ['Warrior','Ranger','Mage']:
		live.state.skill_paths = {'2':path,'4':path}
		var result = [live.attack_power(566),live.attack_power(205),live.attack_power(574),live.resist(),live.resist(true)]
		var expected = base.duplicate()
		expected[['Warrior','Ranger','Mage'].find(path)] += 1
		if path == 'Warrior': expected[3] += 6
		if result != expected:
			print('SKILL_COMBAT_FAIL ',path,result,expected)
			quit(1)
			return
	for id in [580,581]: assert(preload('res://scripts/skill_paths.gd').damage_bonus(live,id)==1)
	w.free()
	print('SKILL_COMBAT_OK')
	quit()
