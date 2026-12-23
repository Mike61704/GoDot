extends SceneTree
const Cell=Vector3i(8,9,6)
var w=preload('res://tests/dismantle_test.gd').Bench.new()
func _initialize():run.call_deferred()
func run():
	w.streaming=false
	w._save_base='user://use_'+str(Time.get_ticks_usec())
	w.rd=preload('res://tests/mesher_test.gd')._blank_rd()
	WorldRoot.set_ray_world(w.rd)
	root.add_child(w)
	var inv=PlayerInventory.new()
	inv.save_path_override=w._seed_save_dir().path_join('player_save.json')
	w.add_child(inv)
	w._inventory=inv
	w._inv_loaded=true
	inv.ensure_ready()
	w.player=preload('res://scenes/player.tscn').instantiate()
	w.player.external_drive=true
	w.player.position=Vector3(8.5,9.85,9)
	w.add_child(w.player)
	var live=preload('res://scripts/living_world.gd').new()
	w._living=live
	w.add_child(live)
	live.set_physics_process(false)
	live.set_process(false)
	var d=live.decor
	assert(live.field.has_node('FireMix'),'production fire mixer')
	var torch=preload('res://scripts/torch_model.gd').new(false)
	live.add_child(torch)
	assert(torch.has_node('FireSource'),'placed torch audible')
	var held=preload('res://scripts/torch_model.gd').new(true)
	assert(not held.has_node('FireSource'),'no permanent crackle in ear')
	held.free()
	torch.free()
	d.records.a=[505,0,0,0,0]
	d.mount('a')
	var kiln=d.pieces.a
	var fx=preload('res://scripts/furnace_fx.gd')
	assert(not kiln.has_node('FireSource'))
	fx.set_burning(kiln,true)
	assert(kiln.has_node('FurnaceFX/FireSource'),'burning kiln audible')
	fx.set_burning(kiln,false)
	assert(get_node_count_in_group('open_fire_source')==0)
	var homes=preload('res://scripts/village_homes.gd').new()
	live.add_child(homes)
	for id in [734,1151,1153]:
		var key=str(id)
		d.records[key]=[id,4,0,0,PI/2]
		d.mount(key)
		assert(d.pieces[key].has_node('FireSource'),'placed fire '+key)
		assert(homes.prop(id,Vector3.ZERO).has_node('FireSource'),'town fire '+key)
	assert(get_node_count_in_group('open_fire_source')==6)
	assert(not homes.prop(935,Vector3.ZERO).has_node('FireSource'),'quiet candles')
	for path in [live.path,inv.save_path_override,w._seed_save_dir(),w._save_base]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	w.free()
	print('FIRE_WORLD_OK')
	quit()