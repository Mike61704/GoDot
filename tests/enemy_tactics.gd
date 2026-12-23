extends "res://tests/combat_balance.gd"

var grounded := true

func capture(sim, frame:int):
	var cam:Camera3D = sim.world.player.get_child(0)
	cam.position = Vector3(3,1.7,3)
	cam.look_at(Vector3(128,81,127))
	await RenderingServer.frame_post_draw
	var weapon:MeshInstance3D = sim.actors.heavy.node.body.get_node("RightArm/RightHand/Weapon")
	var low := INF
	var high := -INF
	for v in weapon.mesh.get_faces():
		var height:float = (weapon.global_transform * v).y - 80
		low = minf(low,height)
		high = maxf(high,height)
	print("Axe ",frame," ",low,"..",high)
	var shin:MeshInstance3D = sim.actors.heavy.node.body.get_node("LeftLeg/LeftShin")
	var foot := INF
	for v in shin.mesh.get_faces(): foot = minf(foot,(shin.global_transform*v).y - 80)
	print("Foot ",foot)
	if absf(foot) > .14:
		grounded = false
	if frame == 65 and absf(low) > .12:
		grounded = false
	var file := OS.get_environment("TACTIC_SHOT") + str(frame) + ".png"
	print(file, " saved=", root.get_texture().get_image().save_png(file))

func run():
	if not companion_smash(false) or not companion_smash(true):
		push_error("Committed smash must test each body's current feet exactly once")
		quit(1)
		return
	if not await companion_lane() or not companion_duel():
		push_error("Enemy spell failed to target and defeat the spirit, then return to the player")
		quit(1)
		return
	var sim := arena(202)
	var render := DisplayServer.get_name() != "headless" and OS.has_environment("TACTIC_SHOT")
	if render:
		var lamp := DirectionalLight3D.new()
		sim.add_child(lamp)
		lamp.rotation_degrees = Vector3(-43,25,0)
		var ground := MeshInstance3D.new()
		ground.mesh = PlaneMesh.new()
		ground.scale *= 12
		ground.position = Vector3(128,80,128)
		sim.add_child(ground)
	sim.add_actor("heavy","enemy","troll",Vector3(128,80,126.5))
	set_meta("audio_probe",true)
	var loss := 0
	var early := 0
	for i in 132:
		sim._physics_process(DT)
		if i == 40: early = sim.max_health - sim.health
		if render and i in [0,40,65,130]: await capture(sim,i)
	loss = sim.max_health - sim.health
	print("Troll early=",early," damage=",loss)
	remove_meta("audio_probe")
	var sounds := Live.Audio.deadlines.has("combat.warning") and Live.Audio.deadlines.has("mining.stone_break")
	print("Warning + impact cues: ",sounds)
	cleanup(sim)
	var ok := await cover()
	ok = moves() and ok
	ok = warden() and ok
	for kind in ["troll","orc","dark_knight","dragon"]:
		var held := trial(kind,false,kind == "dark_knight")
		var dodge := trial(kind,true,kind == "dark_knight")
		ok = ok and held >= 4 and dodge == 0
	if early != 0 or loss <= 3 or not ok or not sounds or not grounded:
		push_error("Expected a dodgeable heavy attack and mobile bandit")
		quit(1)
		return
	print("ENEMY_TACTICS_OK")
	quit()

# Same world, same weapon and clock. Walk sideways at 4 blocks/s after a
# quarter second reaction; never teleport the target or edit monster HP.
func trial(kind:String, dodge:bool, boss:=false) -> int:
	var sim := arena(202)
	var cam:Camera3D = sim.world.player.get_child(0)
	var id:int = sim.world._inventory.active_item()
	if not dodge: print("Weapon: ",PlayerInventory.item_name(id))
	sim.add_actor("duel","boss" if boss else "enemy",kind,Vector3(128,80,126.5),2)
	var a:Dictionary = sim.actors.duel
	var swing := ArmSwing.new()
	swing.configure(202)
	swing.set_held(true)
	swing.begin_swing()
	var hits := 0
	for i in 100:
		if dodge and i >= 15 and i < 55: sim.world.player.position.x += 4*DT
		sim._physics_process(DT)
		swing.tick(DT)
		if swing.struck:
			cam.look_at(sim.body_bounds(a).get_center())
			if sim.strike(cam,4,true): hits += 1
	var loss := sim.max_health - sim.health
	print(kind," dodge=",dodge," sword hits=",hits," hp lost=",loss)
	cleanup(sim)
	return loss if hits >= 2 else -1

func moves() -> bool:
	var sim := arena(202)
	sim.add_actor("bandit","enemy","bandit",Vector3(128,80,123))
	var a:Dictionary = sim.actors.bandit
	var flank_ok := frost_steps(sim,a,false)
	for i in 27: sim._physics_process(DT)
	var lateral:float = absf(a.node.position.x-128)
	a.node.position = Vector3(128,80,126.5)
	sim.player_hit(a,2,202)
	for i in 27: sim._physics_process(DT)
	sim.player_hit(a,2,202)
	var before:float = a.node.position.distance_to(sim.world.player.position)
	for i in 10: sim._physics_process(DT) # Let the sword hit stagger end.
	var retreat_ok := frost_steps(sim,a,true)
	for i in 13: sim._physics_process(DT)
	var back:float = a.node.position.distance_to(sim.world.player.position) - before
	print("Bandit flank=",lateral," retreat=",back)
	cleanup(sim)
	return lateral > .45 and back > .35 and flank_ok and retreat_ok

# Compare consecutive physics steps before frost, during it and exactly at expiry.
func frost_steps(sim:Live, a:Dictionary, retreat:bool) -> bool:
	var start:Vector3 = a.node.position
	sim._physics_process(DT)
	var normal:Vector3 = a.node.position
	a.frost_until = sim.clock + DT + DT
	sim._physics_process(DT)
	var chilled:Vector3 = a.node.position
	sim._physics_process(DT)
	var full := start.distance_to(normal)
	var slow := normal.distance_to(chilled)
	var thawed := chilled.distance_to(a.node.position)
	print("Bandit ","retreat" if retreat else "flank"," normal/frost/expired: ",full,"/",slow,"/",thawed)
	var direction := chilled.z < normal.z if retreat else chilled.z > normal.z
	return direction and absf(chilled.x-normal.x) > .001 and absf(slow-full*.5) < .0001 and absf(thawed-full) < .0001

func cover() -> bool:
	var sim := arena(202)
	sim.world.player.position = Vector3(128.5,80.84,128.5)
	sim.add_actor("heavy","enemy","troll",Vector3(128.5,80,125.5))
	var a:Dictionary = sim.actors.heavy
	sim._physics_process(DT)
	var ok := a.has("tell")
	var cell := Vector3i(128,80,127)
	var decor = sim.decor
	decor.records[str(cell)] = decor.plan(500,cell,Vector3.BACK)
	decor.mount(str(cell))
	await physics_frame
	for i in 110: sim._physics_process(DT)
	ok = ok and not a.has("tell") and sim.health == sim.max_health
	print("Door raised during warning: ",ok)
	cleanup(sim)
	return ok

# Advance just the enemy AI so the party can move across the locked warning.
func companion_smash(swap:bool) -> bool:
	var sim := arena(202)
	var feet := Vector3(128,80,128)
	var origin := feet + Vector3(4,0,-2)
	assert(sim.conjure.join(sim) and sim.conjure.cast(sim))
	var spirit:Dictionary = sim.conjure.ally
	spirit.node.position = origin + Vector3.BACK*1.5
	sim.state.wolf_friend = {source="den/test"}
	sim.wolf_friend.tick(sim,feet)
	var wolf:Node3D = sim.wolf_friend.defender(sim)
	wolf.position = origin + Vector3.BACK*2.5
	var knight_hp:int = spirit.hp
	var wolf_hp:int = sim.state.wolf_friend.hp
	sim.add_actor("heavy","enemy","troll",origin)
	var troll:Dictionary = sim.actors.heavy
	sim.foe_turn(troll,feet,DT)
	var warned:bool = troll.has("tell") and troll.goal == spirit.node.position and spirit.hp == knight_hp
	if swap:
		feet = spirit.node.position
		sim.world.player.position = feet + Vector3.UP*.84
		spirit.node.position += Vector3.RIGHT*4
	for i in 85:
		sim.clock += DT
		sim.foe_turn(troll,feet,DT)
	var power:int = troll.power + 2
	var wolf_loss:int = wolf_hp - sim.state.wolf_friend.hp
	var knight_loss:int = knight_hp - spirit.hp
	var player_loss:int = sim.max_health - sim.health
	print("Troll swap=",swap," damage wolf/knight/player=",wolf_loss,"/",knight_loss,"/",player_loss)
	cleanup(sim)
	return warned and wolf_loss == power and knight_loss == (0 if swap else power) and (player_loss > 0) == swap

func companion_duel() -> bool:
	var sim := arena(202)
	var feet := Vector3(128,80,128)
	assert(sim.conjure.join(sim) and sim.conjure.cast(sim))
	var spirit:Dictionary = sim.conjure.ally
	spirit.node.position = feet + Vector3(3,0,-3)
	sim.add_actor("caster","enemy","necromancer",feet + Vector3(3,0,-9))
	var mage:Dictionary = sim.actors.caster
	sim.aggro.harm(sim,spirit.node,spirit.hp-1)
	sim.foe_turn(mage,feet,DT)
	var aimed:bool = sim.spells.charges.has("caster") and is_same(sim.spells.charges.caster.target,spirit.node)
	var shot := false
	var defeated := false
	var retargeted := false
	for i in 360:
		sim.clock += DT
		sim.spells.tick(sim,DT)
		sim.foe_turn(mage,feet,DT)
		if not sim.spells.bolts.is_empty(): shot = true
		if sim.conjure.allies.is_empty() and sim.health == sim.max_health:
			defeated = shot
			if mage.get("aim") == "player": retargeted = true
		if sim.health < sim.max_health: break
	var hit:bool = sim.health < sim.max_health
	print("Necromancer: aimed=",aimed," spirit defeated=",defeated," retargeted=",retargeted," player hit=",hit)
	cleanup(sim)
	return aimed and defeated and retargeted and hit

func companion_lane() -> bool:
	var sim := arena(202)
	var feet := Vector3(128,80,128)
	assert(sim.conjure.join(sim) and sim.conjure.cast(sim))
	var spirit:Dictionary = sim.conjure.ally
	var hp:int = spirit.hp
	sim.state.wolf_friend = {source="den/test"}
	sim.wolf_friend.tick(sim,feet)
	var wolf:Node3D = sim.wolf_friend.defender(sim)
	var wolf_hp:int = sim.state.wolf_friend.hp
	wolf.position = feet + Vector3.FORWARD*2
	spirit.node.position = feet + Vector3.FORWARD*5
	sim.add_actor("caster","enemy","necromancer",feet + Vector3.FORWARD*8)
	var mage:Dictionary = sim.actors.caster
	var spells = sim.spells
	# Dodge during the windup. The warning stays put, and a single long
	# travel step must stop at the nearer knight, not the targeted wolf.
	assert(spells.cast(sim,mage,wolf,DT))
	wolf.position.x += 2
	spells.tick(sim,.9)
	assert(spells.cast(sim,mage,wolf,.9))
	wolf.position.x -= 2
	spells.tick(sim,1.0)
	var power:int = mage.power + 1
	var intercepted:bool = spirit.hp == hp-power and sim.state.wolf_friend.hp == wolf_hp and spells.bolts.is_empty()
	spirit.node.position.x += 2
	sim.clock = mage.attack
	assert(spells.cast(sim,mage,wolf,DT))
	spells.tick(sim,.9)
	assert(spells.cast(sim,mage,wolf,.9))
	spells.tick(sim,1.0)
	var hit:bool = sim.state.wolf_friend.hp == wolf_hp-power and sim.health == sim.max_health
	sim.add_actor("friend","town","witch",feet)
	var friend:Dictionary = sim.actors.friend
	assert(not spells.cast(sim,friend,wolf,DT))
	spirit.node.position.x -= 2
	var before:int = mage.hp
	assert(spells.cast(sim,friend,mage,DT))
	spells.tick(sim,.9)
	assert(spells.cast(sim,friend,mage,.9))
	spells.tick(sim,1.2)
	assert(mage.hp < before and spirit.hp == hp-power and sim.state.wolf_friend.hp == wolf_hp-power)
	sim.clock = mage.attack + 1.0
	assert(spells.cast(sim,mage,spirit.node,DT))
	sim.conjure.dismiss()
	await process_frame
	spells.tick(sim,DT)
	var cancelled:bool = not mage.has("aim") and spells.charges.is_empty() and spells.bolts.is_empty()
	print("Wolf lane: intercepted=",intercepted," wolf hit=",hit," stale cast cancelled=",cancelled)
	cleanup(sim)
	return intercepted and hit and cancelled

func warden() -> bool:
	var sim := arena(202)
	sim.add_actor("warden","boss","witch",Vector3(128,80,126))
	var a:Dictionary = sim.actors.warden
	sim._physics_process(DT)
	var cast:bool = sim.spells.charges.has("warden")
	sim.player_hit(a,2,202)
	for i in 55: sim._physics_process(DT)
	var ok:bool = cast and a.has("tell") and sim.spells.charges.is_empty()
	sim.hit(a,a.hp)
	for i in 75: sim._physics_process(DT)
	ok = ok and not a.has("tell") and sim.health == sim.max_health
	print("Warden cast, interruption, reprisal and death cleanup: ",ok)
	cleanup(sim)
	return ok
