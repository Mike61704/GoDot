extends SceneTree
const Bench = preload('res://tests/mining_clock_test.gd').Bench
func _initialize():
	run.call_deferred()

func run():
	var w := Bench.new()
	w.rd = preload('res://tests/mesher_test.gd')._blank_rd()
	WorldRoot.set_ray_world(w.rd)
	w._inv_loaded = true
	w._inventory = PlayerInventory.new()
	w._inventory.ensure_ready()
	w._inventory.add(103)
	w._inventory.select_item(103)
	w.player = preload('res://scenes/player.tscn').instantiate()
	w.player.external_drive = true
	root.add_child(w.player)
	w._living = preload('res://scripts/living_world.gd').new()
	w._living.world = w
	w._living.level = 4
	w._lmb_held = true
	w._swing.begin_swing()
	var times := []
	for y in [74,32,9,9]:
		if times.size()==3: w._living.state.talents = {'efficiency':1}
		w.player.position = Vector3(8.5,y-.25,9.5)
		WorldGen.set_block(w.rd,8,y,6,Blocks.Id.STONE)
		var old := w.breaks
		var frames := 0
		while old == w.breaks and frames < 300:
			w._m9_tick(1.0/60)
			frames += 1
		times.append(frames)
	print('Iron pick frames surface, middle, deep, deep skilled: ', times)
	var ok:bool = times[0]==93 and times[1]>times[0] and times[2]>times[1] and times[2]<150 and absf(times[3]*1.15-times[2])<2
	for node in [w._living.field,w._living.score,w._living.decor,w._living.hud]: node.free()
	w._living.free()
	w._inventory.free()
	w.free()
	if ok: print('HARD_ROCK_OK')
	quit(0 if ok else 1)
