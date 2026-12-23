extends SceneTree

const Living = preload('res://scripts/living_world.gd')
const Skills = preload('res://scripts/skill_paths.gd')
const Fixture = preload('res://tests/realms_test.gd').Fixture

var failed := false

func check(ok:bool, why:String) -> void:
	if not ok:
		failed = true
		push_error(why)

func _initialize() -> void: run.call_deferred()

func spawn(w:Fixture) -> Living:
	var live := Living.new()
	w.add_child(live)
	live.set_physics_process(false)
	return live

func curve(w:Fixture) -> void:
	var sheet = load('res://scripts/character_sheet.gd')
	check(sheet.has_method('stat_hint') and sheet.stat_hint(1,48) == '+54 maximum health' and sheet.stat_hint(2,48) == '+180 mana, +10 spell, +36% ward','sheet must show effective bonuses, not promise linear gains')
	var live := spawn(w)
	var first := live.threshold
	live.gain_xp(first - 1)
	check(live.level == 1 and live.points() == 0, 'no premature points')
	live.gain_xp(1)
	var second := live.threshold
	live.gain_xp(second)
	print('XP_COSTS ', [first, second, live.threshold])
	check(first >= 200 and live.threshold - second > second - first and second > first,
		'level costs should start higher and steepen')
	check(live.level == 3 and live.xp == 0 and live.points() == 6, 'exact thresholds')
	live.gain_xp(live.threshold + 13)
	check(live.level == 4 and live.xp == 13, 'surplus XP carries forward')
	live.gain_xp(1000)
	check(live.level == 6 and live.xp == 68 and live.health == 20, 'multiple levels, no free heal')
	live.free()

func run() -> void:
	var w := Fixture.new()
	root.add_child(w)
	w.add_child(w._inventory)
	w.add_child(w.player)
	w._inventory.set_creative(false)
	var base := w.folder
	for scenario in [curve,legacy,encounters,perks,specialization]:
		w.folder = base.path_join(scenario.get_method())
		scenario.call(w)
	w.free()
	print('PROGRESSION513_FAIL' if failed else 'PROGRESSION513_OK')
	quit(1 if failed else 0)

func perks(w:Fixture) -> void:
	var live := spawn(w)
	for i in 5: live.gain_xp(live.threshold)
	var hp := live.max_health
	var mp := live.max_mana
	live.health = 9
	live.mana = 6
	for key in ['hardy','reservoir','second_wind']:
		w._inventory.set_creative(true)
		check(not Skills.buy(live,key), 'Creative bought ' + key)
		w._inventory.set_creative(false)
		for n in (1 if key == 'second_wind' else 2):
			check(Skills.buy(live,key), 'failed purchase: ' + key)
		check(not Skills.buy(live,key), 'rank limit: ' + key)
	check(live.health == 9 and live.mana == 6, 'purchases must not refill resources')
	live.free()
	live = spawn(w)
	live.stamina = 0
	live.winded = true
	live.can_sprint(false,1.25)
	print('XP_PERKS HP +%d MP +%d recovered stamina %.1f' % [live.max_health-hp,live.max_mana-mp,live.stamina])
	check(live.max_health == hp + 4 and live.max_mana == mp + 20 and Skills.available(live) == 0,
		'capacity purchases and budget survive reload')
	check(live.stamina == 25 and live.can_sprint(true,.5) and live.stamina == 19,
		'second wind shortens exhaustion without reducing sprint cost')
	live.free()

func kill(live:Living, key:String, group:String, kind:String, rank:=1) -> int:
	live.add_actor(key,group,kind,Vector3(128,80,128),rank)
	var actor:Dictionary = live.actors[key]
	var before := live.xp
	live.hit(actor,actor.hp,true)
	live.hit(actor,1,true)
	return live.xp - before

func encounters(w:Fixture) -> void:
	var live := spawn(w)
	live.level = 20 # Measure a full set of encounters without wrapping the XP bar.
	live.xp = 0
	var deer := kill(live,'hunt','animal','deer')
	var bandit := kill(live,'patrol/1','enemy','bandit')
	var troll := kill(live,'night1','enemy','troll')
	var ancient := kill(live,'night2','enemy','troll',5)
	var guard := kill(live,'vault/1/guard0','enemy','bandit')
	var elite := kill(live,'vault/2/guard0','enemy','bandit',5)
	var boss := kill(live,'vault/1/warden','boss','necromancer')
	var warden := kill(live,'vault/2/warden','boss','necromancer',5)
	print('XP_KILLS deer, bandit, troll, ancient troll, guards R1/R5, wardens R1/R5 ',
		[deer,bandit,troll,ancient,guard,elite,boss,warden])
	check(deer == 1 and bandit == 10 and troll > bandit and troll < ancient and ancient < 25,
		'roaming XP stays modest even at high ranks')
	check(guard > ancient and elite > guard and boss >= 100 and boss > elite and warden > boss,
		'dungeons pay more than patrols and reward harder ranks')
	# Reuse measured payouts in repeatable routes, not a second XP formula.
	for route in [bandit,6*guard+boss,6*elite+warden]:
		live.level = 1
		live.xp = 0
		var trips := 0
		var milestones := []
		for goal in [3,10,20]:
			while live.level < goal and trips < 3000:
				live.gain_xp(route)
				trips += 1
			milestones.append(trips)
		print('XP_ROUTE %d XP to L3/L10/L20: ' % route, milestones)
		check(live.level == 20 and milestones[2] > 4 * milestones[1], 'steeper late campaign')
		if route == bandit: check(milestones[0] >= 40, 'too fast via patrols')
		if route == 6*elite+warden: check(trips < 50, 'ancient vaults worth clearing')
	live.free()

func specialization(w:Fixture) -> void:
	var live := spawn(w)
	for stage in [3,10,20]:
		live.level = stage
		var spent := live.points()
		# Separate all-in builds: the bonuses must never stack in one budget.
		live.stats.Strength = spent
		var sword := live.attack_power(202)
		live.stats.Strength = 0
		live.stats.Dexterity = spent
		var bow := live.attack_power(205)
		live.stats.Dexterity = 0
		live.stats.Vitality = spent
		var hp := live.max_health
		live.stats.Vitality = 0
		live.stats.Endurance = spent
		var stamina := live.max_stamina
		var defense := live.resist()
		live.stats.Endurance = 0
		live.stats.Intelligence = spent
		var mana := live.max_mana
		var ward := live.resist(true)
		live.stats.Intelligence = 0
		print('XP_BUILDS L%d sword/bow/HP/stamina/resist/mana/ward ' % stage,
			[sword,bow,hp,stamina,defense,mana,ward])
		check(bow == sword - 2 and sword <= 26 and hp <= live.max_health + 54,
			'bounded melee, ranged and vitality bonuses')
		check(stamina <= 280 and mana <= 280 and defense <= 54 and ward <= 36,
			'gear still matters at high levels')
	live.stats.Dexterity = 48
	var left := live.points()
	check(not live.allocate('Dexterity') and live.points() == left and live.allocate('Vitality'),
		'no wasted point above the useful cap')
	live.free()

func legacy(w:Fixture) -> void:
	check(Living.Progression.restore_xp({'xp':14,'xp_curve':[]},1) == 28,
		'malformed marker falls back to legacy XP')
	# The supported level range extends to a million. Here multiplying XP by
	# the new threshold overflows int64, and floating point rounds down.
	check(Living.Progression.restore_xp({'xp':8008343},877617) == 1405662803422,
		'preserve even a tiny positive fraction at high legacy levels')
	var old := {'level':8, 'xp':181, 'stats':{'Strength':11,'Dexterity':10},
		'skill_paths':{'2':'Warrior','4':'Mage'}, 'talents':{'double_jump':1,'stride':2,'fieldwork':1}}
	DirAccess.make_dir_recursive_absolute(w.folder)
	var file := FileAccess.open(w.folder.path_join('living.json'),FileAccess.WRITE)
	file.store_string(JSON.stringify(old))
	file.close()
	var live := spawn(w)
	var migrated := live.xp
	print('XP_RELOAD 181/275 -> %d/%d' % [migrated, live.threshold])
	check(migrated * 275 >= 181 * live.threshold and (migrated-1) * 275 < 181 * live.threshold,
		'legacy fraction rounds up to the nearest XP')
	live.save()
	live.free()
	live = spawn(w)
	check(live.level == 8 and live.xp == migrated, 'no second conversion on reload')
	check(live.points() == 0 and live.stats.Strength == 11 and live.stats.Dexterity == 10,
		'keep old allocations')
	check(Skills.ranks(live) == old.talents and Skills.available(live) == 0
		and Skills.choice(live,2) == 'Warrior' and Skills.choice(live,4) == 'Mage', 'keep paths and ranks')
	live.free()
	old.level = 20
	old.stats = {'Dexterity':57}
	old.xp = 574
	file = FileAccess.open(w.folder.path_join('living.json'),FileAccess.WRITE)
	file.store_string(JSON.stringify(old))
	file.close()
	live = spawn(w)
	check(live.level == 20 and live.xp < live.threshold and live.xp*575 >= 574*live.threshold,
		'near-level legacy save retains progress without levelling')
	check(live.stats.Dexterity == 57 and live.points() == 0 and live.attack_power(205) == 24,
		'legacy points over the limit remain allocated but their power is bounded')
	live.free()
