extends SceneTree
const Market = preload('res://scripts/trade_panel.gd')
func _initialize(): run.call_deferred()

func run():
	var w := (load('res://scenes/world.tscn') as PackedScene).instantiate() as WorldRoot
	w.world_seed=1337
	w.save_root='user://road_sale_'+str(Time.get_ticks_usec())
	w.load_radius=0
	root.add_child(w)
	current_scene=w
	for i in 180:
		await physics_frame
		if w._living.initialized and not w._living.actors.is_empty(): break
	var live=w._living
	var roads:Array=w.regions[Vector2i.ZERO].king_roads
	var road:PackedVector3Array=roads.filter(func(path): return path[-1].z==255.5)[0]
	# Stand on a level stretch rather than intersecting a generated tread.
	var spot:=10
	while spot<road.size()-2 and (road[spot].y!=road[spot-1].y or road[spot].y!=road[spot+1].y or road[spot].y!=road[spot-2].y or road[spot]-road[spot-2]!=Vector3.BACK*2): spot+=1
	assert(spot<road.size()-2)
	var p:=road[spot]
	w.player.global_position=p+Vector3.UP*.85
	w.player.velocity=Vector3.ZERO
	w.player.view_yaw=0
	w.player.view_pitch=-.21
	for i in 20: await physics_frame
	live.set_physics_process(false)
	assert(live.road_folk._spawn(live,Vector2i.ZERO,roads,road,spot-2,1,'merchant',62))
	var t:Dictionary=live.road_folk.travelers[-1]
	var trader:Node3D=t.node
	var start:=trader.position
	var hint:String=live.interact(p,false)
	assert('travelling merchant' in hint and hint.begins_with('Interact' if w.player.touch_mode else 'F'),hint)
	trader.position=p+Vector3.BACK*2.2
	assert(not 'travelling merchant' in live.interact(p,false).to_lower())
	trader.position=start
	w._inventory.add(Blocks.Id.LOG,10)
	var n:int=w._inventory.count_of(Blocks.Id.LOG)
	var event:=InputEventKey.new()
	event.keycode=KEY_F
	event.pressed=true
	root.push_input(event,true)
	assert(paused)
	var panel=live.get_child(-1)
	assert(panel is Market and panel.key=='road_market')
	panel.choose(Blocks.Id.LOG,false)
	panel.transact()
	assert(w._inventory.gold>0 and w._inventory.count_of(Blocks.Id.LOG)<n)
	var gold:int=w._inventory.gold
	trader.position+=Vector3.RIGHT*10
	panel.transact()
	assert(w._inventory.gold==gold and not paused)
	live.road_folk.travelers.erase(t)
	if paused: panel.close()
	for i in 10: await process_frame
	w.queue_free()
	for i in 10: await process_frame
	print('HIGHWAY_MARKET_OK')
	quit()
