extends SceneTree

const Living = preload('res://scripts/living_world.gd')
const Life = preload('res://scripts/town_life.gd')
const Fixture = preload('res://tests/realms_test.gd').Fixture
const DT := .05
var failures := 0
var w := Yard.new()
var sim := Living.new()

class Yard extends Fixture:
	var wall := true
	func get_block_world(x:int, y:int, _z:int) -> int:
		return Blocks.Id.STONE if y < 0 or (wall and x == 1 and y < 3) else Blocks.Id.AIR

func _initialize(): run.call_deferred()

func check(ok:bool, note:String):
	if not ok:
		print('FAIL ',note)
		failures += 1

func advance(guard:Dictionary, ticks:int):
	for i in ticks:
		sim.clock += DT
		sim.resident(guard,DT)

func run():
	root.add_child(w)
	w.add_child(w.player)
	w.add_child(w._inventory)
	w.add_child(sim)
	sim.set_physics_process(false)
	w.wall = false
	var base := Vector3(.5,0,.5)
	w.player.position = base + Vector3(12,.84,0)
	Life.recruit(sim,'yard',base,'watch','guard','March watch',[Vector3.ZERO],6)
	var g:Dictionary = sim.actors.yardwatch
	sim.add_actor('boss','boss','dragon',base+Vector3.RIGHT*12)
	var boss:Dictionary = sim.actors.boss
	advance(g,70)
	check(boss.hp <= boss.max_hp-8,'watch pursues and strikes a boss near the player within 3.5s')
	sim.remove_actor('boss')
	sim.add_actor('town','town','guard',base)
	var town:Dictionary = sim.actors.town
	town.merge({'village':'yard','square':base,'sleeping':true,'aisle':base,'routine':'bed'})
	town.node.set_process(false)
	sim.add_actor('friend','town','witch',base+Vector3.FORWARD)
	sim.add_actor('local','citizen','sorcerer',base+Vector3.BACK)
	sim.add_actor('pet','animal','dog',base+Vector3.LEFT)
	sim.add_actor('remote','enemy','bandit',base+Vector3.RIGHT*50)
	Life.recruit(sim,'yard',base,'bow','hunter','Tower archer',[Vector3.ZERO],6)
	var bow:Dictionary = sim.actors.yardbow
	for time in [.4,.92]:
		w._time = time
		for kind in Living.Threat.BASE:
			var key:String = str(time)+kind
			sim.add_actor(key,'enemy',kind,base+Vector3.RIGHT*6)
			var foe:Dictionary = sim.actors[key]
			town.node.position = base
			advance(town,46)
			check(not town.sleeping and foe.hp <= foe.max_hp-8,'town melee '+key)
			var before:int = foe.hp
			advance(bow,10)
			check(foe.hp <= before-6,'archery '+key)
			if sim.actors.has(key): sim.remove_actor(key)
	for key in ['friend','local','pet','remote']:
		check(sim.actors[key].hp == sim.actors[key].max_hp,'protected '+key)
	check(sim.xp == 0 and w._inventory.coins.is_empty(),'no passive payouts')
	w.wall = true
	sim.add_actor('blocked','enemy','bandit',Vector3(2.1,0,.5))
	sim.add_actor('visible','boss','witch',base+Vector3.LEFT*9)
	advance(bow,40)
	check(sim.actors.blocked.hp == sim.actors.blocked.max_hp,'no shots through wall')
	check(sim.actors.visible.hp < sim.actors.visible.max_hp,'blocked enemy does not mask visible boss')
	sim.remove_actor('visible')
	g.node.position = Vector3(.65,0,.5)
	advance(g,30)
	check(sim.actors.blocked.hp == sim.actors.blocked.max_hp,'no melee through wall')
	w.wall = false
	sim.player_hit(sim.actors.blocked,sim.actors.blocked.hp-3)
	advance(g,40)
	check(not sim.actors.has('blocked') and sim.xp == 10 and w._inventory.coins.has('blocked/1'),'player keeps assisted kill XP and loot once')
	sim.add_actor('caster','boss','necromancer',base+Vector3.RIGHT*11)
	var caster:Dictionary = sim.actors.caster
	advance(bow,7)
	check(caster.hp==caster.max_hp,'shot must travel before damage')
	var shaft:Node3D = bow.shot.shaft
	check(not bow.has('parts') and shaft.global_position.distance_to(bow.node.global_position)>3,'first bounds query during flight')
	check(not sim.body_bounds(bow).has_point(shaft.global_position),'arrow does not extend archer hitbox')
	w.wall=true
	advance(bow,7)
	check(caster.hp==caster.max_hp,'new wall intercepts arrow in flight')
	await process_frame
	await process_frame
	check(not is_instance_valid(shaft),'intercepted arrow freed')
	check(sim.body_bounds(bow).has_volume(),'archer bounds remain valid after arrow cleanup')
	w.wall=false
	advance(bow,600)
	check(caster.hp==1 and not sim.state.has('dead/caster'),'unclaimed boss bounty remains available')
	sim.player_hit(caster,1)
	check(sim.state.has('dead/caster') and w._inventory.coins.has('caster/1'),'one-time boss payout')
	live_encounters()
	g.node.position=base
	sim.hunt(g,sim.actors.friend)
	sim.clock+=.26
	sim.hunt(g,sim.actors.friend)
	check(sim.actors.friend.hp==sim.actors.friend.max_hp,'friendly caster rejected at melee contact')
	sim.actors.local.village='yard'
	sim.actors.local.node.position=base+Vector3.RIGHT*24
	sim.add_actor('raid','enemy','bandit',base+Vector3.RIGHT*25)
	advance(g,120)
	check(g.goal==sim.actors.raid.node.position and g.node.position.distance_to(base)>15,'respond to villager just beyond normal patrol range')
	print('GUARD_ENCOUNTERS failures=',failures)
	await create_timer(1.5).timeout
	w.free()
	await process_frame
	await process_frame
	quit(int(failures>0))

func live_encounters():
	var arena := preload('res://tests/combat_balance.gd').Ring.new()
	root.add_child(arena)
	arena.player.free()
	arena.player = preload('res://tests/combat_balance.gd').Player.new()
	arena.add_child(arena.player)
	arena.add_child(arena._inventory)
	arena.player.add_child(Camera3D.new())
	arena.regions[Vector2i.ONE] = {}
	var post := Vector3(128,80,128)
	arena.player.position = post+Vector3.UP*.84
	var world := Living.new()
	arena.add_child(world)
	world.set_physics_process(false)
	world.next_scan=INF
	Life.recruit(world,'keep',post,'knight','knight','Knight',[Vector3.RIGHT*3],6)
	Life.recruit(world,'keep',post,'lookout','hunter','Archer',[Vector3.UP*6],6)
	Life.recruit(world,'keep',post,'farmer','farmer','Crofter',[Vector3.RIGHT*4],3)
	for time in [.4,.92]:
		arena._time=time
		for kind in Living.Threat.BASE:
			var key:String=str(time)+kind
			var group:='boss' if kind in ['dragon','dark_knight','necromancer'] else 'enemy'
			world.add_actor(key,group,kind,post+Vector3.RIGHT*10)
			var enemy:Dictionary=world.actors[key]
			for frame in 180:
				world._physics_process(1.0/60)
				if enemy.hp<=0: break
			check(enemy.hp<=enemy.max_hp-14,'live pursuit '+key)
			if world.actors.has(key): world.remove_actor(key)
	check(world.actors.has('keepknight') and world.actors.has('keeplookout'),'watch withstands caster volleys')
	check(world.xp==0 and world.actors.has('keepfarmer') and world.actors.keepfarmer.hp==9,'live encounter no passive XP or friendly fire')
	print('LIVE_GUARD_ROSTER day/night species=',Living.Threat.BASE.size())
	arena.free()
