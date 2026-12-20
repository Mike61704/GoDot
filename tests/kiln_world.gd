extends SceneTree
const Cell=Vector3i(8,9,6)
var w=preload('res://tests/dismantle_test.gd').Bench.new()
func _initialize():run.call_deferred()
func press(code:int):
	for down in [true,false]:
		var e=InputEventKey.new()
		e.keycode=code
		e.pressed=down
		root.push_input(e,true)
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
	w.hud=GameHUD.new()
	w.hud.setup(w,w.player)
	w.add_child(w.hud)
	w.hud.attach_inventory(inv)
	var live=preload('res://scripts/living_world.gd').new()
	w._living=live
	w.add_child(live)
	live.set_physics_process(false)
	live.set_process(false)
	preload('res://scripts/mini_map.gd').attach(w)
	var d=live.decor
	var cam=w.player.get_node('Camera3D')
	var key=str(Cell)
	for x in range(5,12):
		for z in range(4,10): WorldGen.set_block(w.rd,x,8,z,Blocks.Id.STONE)
	await physics_frame
	var kiln=preload('res://scripts/kiln.gd')
	inv.add(505)
	inv.select_item(505)
	assert(d.place(505,Cell,Vector3.FORWARD,w.player.position),'place furnace')
	await physics_frame
	var piece=d.pieces[key]
	cam.look_at(piece.global_transform*piece.mesh.get_aabb().get_center())
	press(Bindings.key('interact'))
	assert(w.hud._furnace!=null and w.player.inventory_open,'F opens actual panel')
	press(KEY_M)
	assert(w.hud._furnace!=null and w.player.inventory_open,'map cannot displace an open furnace')
	press(KEY_ESCAPE)
	assert(w.hud._furnace==null and not w.player.inventory_open,'Escape returns to play')
	inv.add(6,2)
	assert(kiln.start(live,key,6,6)=='')
	assert(not d.take(key),'cannot pick up active furnace')
	var idle_children=piece.get_child_count()
	live.tick_furnaces(4.0)
	assert(piece.get_child_count()>idle_children,'burning furnace has exterior effects')
	w._inventory_save_if_dirty()
	inv.kilns.clear()
	assert(inv.load_from_disk())
	assert(kiln.status(live,key).remaining==8.0,'reload active furnace')
	live.tick_furnaces(8.0)
	assert(not d.take(key),'cannot pick up before claiming')
	inv.kilns.clear()
	assert(inv.load_from_disk())
	assert(kiln.claim(live,key)=='' and inv.has(301))
	assert(inv.load_from_disk() and inv.has(301) and inv.kilns.is_empty())
	assert(d.take(key))
	for path in [live.path,inv.save_path_override,w._seed_save_dir(),w._save_base]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	w.free()
	print('KILN_WORLD_OK')
	quit()