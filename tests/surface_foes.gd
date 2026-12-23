extends "res://tests/realms_test.gd"

func run() -> void:
	var w := Fixture.new()
	root.add_child(w)
	w.setup()
	var live := Living.new()
	w.add_child(live)
	live.set_physics_process(false)
	var rd:Dictionary = w.regions[Vector2i.ZERO]
	var base := Vector3(Sites.plan(live.gen,0,0).center)+Vector3(.5,1,.5)
	live.populate(base)
	for i in 6: live.wilderness(base,true)
	var night := 0
	var bad := 0
	for a in live.actors.values():
		if not a.key.begins_with("night"): continue
		night += 1
		var cell := Vector3i(a.home.floor()) + Vector3i.DOWN
		var id := w.get_block_world(cell.x,cell.y,cell.z)
		if id not in [B.GRASS,B.DIRT,B.SAND,B.GRAVEL,B.STONE]:
			print("Building spawn ",cell," block=",id)
			bad += 1
	# Replace a valid spawn's support, leaving the rest of its column unchanged.
	for a in live.actors.values():
		if not a.key.begins_with("night"): continue
		var cell := Vector3i(a.home.floor()) + Vector3i.DOWN
		WorldGen.set_block(rd,cell.x,cell.y,cell.z,B.OAK_SHINGLES)
		live.remove_actor(a.key)
		live.wilderness(base,true)
		if live.actors.has(a.key):
			print("Shingle spawn ",cell)
			bad += 1
		break
	# Legacy towns use full voxel roofs. Generate a real shingled house.
	var builder := Sites.new()
	builder.center = Vector3i(base.floor()) + Vector3i.DOWN
	builder.blocks = rd.blocks
	builder.hm = rd.heightmap
	builder.house(0,0,1,false)
	var shingles := 0
	for x in range(124,133):
		for z in range(124,133):
			var y := live.ground(x,z)
			if w.get_block_world(x,y-1,z) != B.OAK_SHINGLES: continue
			shingles += 1
			if Living.SpawnGround.allowed(live,Vector3(x+.5,y,z+.5)): bad += 1
	if shingles < 60: bad += 1
	var patrol := false
	for x in range(20,250,40):
		for z in range(20,250,40):
			var p := Vector3(x,95,z)
			Living.Threat.patrols(live,p)
			for a in live.actors.values():
				if not a.key.begins_with("patrol/"): continue
				for point:Vector3 in [a.patrol,a.home]:
					var cell := Vector3i(point.floor()) + Vector3i.DOWN
					var id := w.get_block_world(cell.x,cell.y,cell.z)
					# Edits rescan the heightmap, including non-solid grass tufts.
					WorldGen.set_block(rd,cell.x,cell.y+1,cell.z,B.AIR)
					WorldGen.set_block(rd,cell.x,cell.y,cell.z,B.OAK_SHINGLES)
					if live.actors.has(a.key): live.remove_actor(a.key)
					Living.Threat.patrols(live,p)
					print(a.key," shingle ",point," accepted=",live.actors.has(a.key))
					if live.actors.has(a.key): bad += 1
					WorldGen.set_block(rd,cell.x,cell.y,cell.z,id)
					Living.Threat.patrols(live,p)
					if not live.actors.has(a.key): bad += 1
				patrol = true
				break
			if patrol: break
		if patrol: break
	if not patrol: bad += 1
	# A bandit pushed into a corner cannot step up or through the side wall.
	for x in range(18,23):
		for z in range(18,24):
			for y in range(99,103):
				var solid := y == 99 or x != 20
				WorldGen.set_block(rd,x,y,z,B.STONE if solid else B.AIR)
	var start := Vector3(20.5,100,20.5)
	live.add_actor("corner","enemy","bandit",start)
	var a:Dictionary = live.actors.corner
	Living.Tactics.pressure(live,a,202)
	live.clock += .3
	Living.Tactics.pressure(live,a,202)
	for i in 18:
		live.clock += 1.0/60
		Living.Tactics.maneuver(live,a,start+Vector3.BACK*2,1.0/60)
		if absf(a.node.position.x-start.x) > .22 or a.node.position.y != start.y: bad += 1
	print("Wall dodge stopped at ",a.node.position)
	if start == a.node.position or live.clock >= a.get("planted_until",0): bad += 1
	print("Night ",night," shingles=",shingles," patrol=",patrol," bad=",bad)
	w.free()
	if bad or not night:
		quit(1)
		return
	print("SURFACE_FOES_OK")
	quit()
