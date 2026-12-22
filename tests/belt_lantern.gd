extends SceneTree

const Realm = preload('res://tests/realms_test.gd')
class Gallery extends Realm.Fixture:
	var covered := false
	var flooded := false
	var wall := false
	func get_block_world(_x:int,y:int,_z:int) -> int:
		if wall and _x == 1: return Blocks.Id.STONE
		if covered and y == 24: return Blocks.Id.STONE
		if flooded and y < 22: return Blocks.Id.WATER
		return Blocks.Id.AIR

func _initialize(): run.call_deferred()
func run():
	var w := Gallery.new()
	root.add_child(w)
	w.add_child(w.player)
	w.add_child(w._inventory)
	w.player.position = Vector3(.5,20.84,.5)
	var inv = w._inventory
	inv.set_creative(false)
	inv.add(524)
	if not inv.wear('belt',524):
		print('FAIL Brass Lantern cannot be worn')
		quit(1)
		return
	inv.load_data(JSON.parse_string(JSON.stringify(inv.save_data())))
	assert(inv.equipped.belt == 524 and not inv.has(524))
	var live = preload('res://scripts/living_world.gd').new()
	w.add_child(live)
	var lamp = live.belt_lantern
	var feet = Vector3(.5,20,.5)
	lamp.tick(live,feet,1.0)
	assert(not lamp.light.visible)
	w.covered = true
	lamp.tick(live,feet,1.0)
	assert(lamp.light.visible and lamp.light.get_parent()==w.player)
	var candle := OmniLight3D.new()
	candle.omni_range = 3.1
	candle.light_energy = .83
	w.add_child(candle)
	candle.position = feet + Vector3(2,1,0)
	lamp.tick(live,feet,1)
	assert(not lamp.light.visible, 'candle should replace belt light')
	for i in 12:
		candle.light_energy = .58 if i%2 else .88
		lamp.tick(live,feet,.4)
		assert(not lamp.light.visible)
	w.wall = true
	for i in 10:
		lamp.tick(live,feet,.4)
		assert(lamp.light.visible)
	w.wall = false
	candle.free()
	var spot := SpotLight3D.new()
	w.add_child(spot)
	spot.position = feet + Vector3(0,1,2)
	spot.spot_range = 6
	lamp.tick(live,feet,1)
	assert(not lamp.light.visible)
	spot.rotate_y(PI)
	lamp.tick(live,feet,1)
	assert(lamp.light.visible)
	spot.free()
	w.flooded = true
	lamp.tick(live,feet,1.0)
	assert(not lamp.light.visible)
	w.flooded = false
	w.covered = false
	w._time = .92
	lamp.tick(live,feet,1.0)
	assert(lamp.light.visible)
	var torch = preload('res://scripts/torch_model.gd').new(true)
	w.player.add_child(torch)
	lamp.tick(live,feet,1)
	assert(not lamp.light.visible)
	torch.hide()
	lamp.tick(live,feet,1)
	assert(lamp.light.visible)
	assert(inv.wear('belt',0) and inv.count_of(524)==1)
	lamp.tick(live,feet,.016)
	assert(lamp.light == null)
	live.free()
	w.free()
	print('BELT_LANTERN_OK')
	quit()
