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
