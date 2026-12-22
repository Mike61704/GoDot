extends "res://tests/combat_balance.gd"

func run():
	var sim := arena(202)
	sim.add_actor("cutpurse","enemy","bandit",Vector3(128,80,118))
	var a:Dictionary = sim.actors.cutpurse
	for i in 60: sim._physics_process(DT)
	var approach:float = a.node.position.z-118
	var ok := approach >= 4.2 and approach < 5.0
	for i in 36: sim._physics_process(DT)
	var flank:float = absf(a.node.position.x-128)
	ok = ok and flank > .85
	a.node.position = Vector3(128,80,126)
	sim.player_hit(a,1,202)
	for i in 16: sim._physics_process(DT)
	sim.player_hit(a,1,202)
	print("stagger=",a.stagger_until-sim.clock," retreat=",a.retreat-sim.clock," pos=",a.node.position)
	var start:Vector3 = a.node.position
	var stopped := 0
	var side := 0.0
	for i in 70:
		var last:Vector3 = a.node.position
		sim._physics_process(DT)
		var step := last.distance_to(a.node.position)
		ok = ok and step < .11
		side = maxf(side,absf(a.node.position.x-start.x))
		if step == 0 and side > 1 and not a.has("aim"): stopped += 1
	print("Bandit speed=",approach," flank=",flank," sidestep=",side," planted frames=",stopped)
	ok = ok and side > 1 and side < 2.6 and stopped >= 14 and sim.health == sim.max_health
	for i in 100: sim._physics_process(DT)
	ok = ok and sim.health < sim.max_health
	cleanup(sim)
	if not ok:
		quit(1)
		return
	print("HUMAN_FOOTWORK_OK")
	quit()
