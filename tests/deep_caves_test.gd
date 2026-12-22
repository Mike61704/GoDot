extends SceneTree
const C = Vector3i(177,2,183)
const P = Vector3(177.5,2,183.5)
const VIEW = P+Vector3(-2,0,2)
class Explorer extends "res://tests/combat_balance.gd".Player:
	var touch_mode := false
	func camera(): return get_child(0)
var w
var live
func _initialize(): run.call_deferred()

func capture(label:String):
	if DisplayServer.get_name()=='headless': return
	for i in 4: await RenderingServer.frame_post_draw
	var file:=OS.get_environment('APPDATA').path_join('deep_'+label+'.png')
	assert(root.get_texture().get_image().save_png(file)==OK)
	print(file)

func run():
	w=preload('res://tests/realms_test.gd').Fixture.new()
	root.add_child(w)
	w.player.free()
	w.player=Explorer.new()
	w.setup()
	w.player.position=VIEW+Vector3.UP*.84
	var cam:=Camera3D.new()
	w.player.add_child(cam)
	cam.position.y=.65
	cam.look_at(P+Vector3(.6,.72,0))
	for x in [10,11,12]:
		for z in [10,11,12]:
			var chunk:=MeshInstance3D.new()
			chunk.mesh=Mesher.build_chunk_mesh(w.regions[Vector2i.ZERO],x,0,z)
			chunk.position=Vector3(x,0,z)*16
			w.add_child(chunk)
	live=preload('res://scripts/living_world.gd').new()
	w.add_child(live)
	live.set_physics_process(false)
	live.next_scan=INF
	live.vaults.scan(live,VIEW)
	live._physics_process(.016)
	var caves=live.deep_caves
	print('POOLS ',caves.pools.keys())
	assert(caves.pools.has(C))
	var vent:Dictionary=caves.pools[C]
	print('VENT_CELLS ',vent.tiles,' nearby ',caves.pools.keys(),' health ',live.health,' immunity ',live.hurt_until)
	await capture('pool')
	var hp:int=live.health
	w.player.position=P+Vector3.UP*.84
	live._physics_process(.016)
	assert(live.health<hp)
	print('LAVA_DAMAGE ',hp-live.health)
	assert(caves.webs.size()>0 and vent.has('ball'))
	w.player.position=VIEW+Vector3.UP*.84
	live.clock=vent.launch-.4
	caves.tick(live,VIEW)
	assert(vent.ball.visible and vent.ball.position.y<.5)
	await capture('warning')
	live.clock=vent.launch+.48
	caves.tick(live,VIEW)
	assert(vent.ball.visible and vent.ball.position.y>1.5)
	await capture('eruption')
	var landing:=P+Vector3(2.65,0,0)
	w.player.position=landing+Vector3.UP*.84
	hp=live.health
	live.clock=vent.launch+.91
	caves.tick(live,landing)
	assert(not vent.ball.visible and live.health==hp-5)
	print('BURST_DAMAGE ',hp-live.health)
	# A late frame must still sweep the descending arc, not just its endpoint.
	vent.turn=0
	live.clock=vent.launch-.4
	caves.tick(live,landing)
	live.clock=vent.launch+.48
	caves.tick(live,landing)
	assert(vent.ball.visible)
	hp=live.health
	live.clock=vent.launch+1.12
	caves.tick(live,landing)
	assert(not vent.ball.visible and live.health==hp-5, 'missed final lava sweep')
	assert(vent.turn==1 and vent.progress==0 and vent.launch>live.clock)
	live.health=hp # Keep the later reload damage check nonlethal.
	print('LAVA_FINAL_SWEEP_OK')
	# Replay the same direction with a wall placed after the warning.
	var region:Dictionary=w.regions[Vector2i.ZERO]
	vent.turn=0
	live.clock=vent.launch-.8
	caves.tick(live,landing)
	assert(vent.ball.visible)
	WorldGen.set_block(region,C.x+1,C.y+2,C.z,Blocks.Id.STONE)
	hp=live.health
	live.clock=vent.launch+.91
	caves.tick(live,landing)
	assert(not vent.ball.visible and live.health==hp)
	w._inventory.set_creative(true)
	caves.tick(live,P)
	assert(live.health==hp)
	w._inventory.set_creative(false)
	WorldGen.set_block(region,C.x,C.y,C.z,Blocks.Id.PLANKS)
	caves.tick(live,P)
	assert(not caves.pools.has(C) and live.health==hp)
	var path:="user://deep_caves_test.gdr"
	assert(RegionIO.save_region(path,region)==OK)
	w.regions[Vector2i.ZERO]=RegionIO.load_region(path)
	live.clock+=1
	caves.tick(live,P)
	assert(not caves.pools.has(C) and w.get_block_world(C.x,C.y,C.z)==Blocks.Id.PLANKS)
	WorldGen.set_block(w.regions[Vector2i.ZERO],C.x,C.y,C.z,Blocks.Id.AIR)
	live.clock+=1
	caves.tick(live,VIEW)
	assert(caves.pools.has(C))
	w.regions[Vector2i.ZERO]=null
	live.clock+=1
	caves.tick(live,P)
	assert(caves.pools.is_empty() and caves.webs.is_empty())
	w.regions[Vector2i.ZERO]=region
	WorldGen.set_block(region,C.x,C.y,C.z,Blocks.Id.AIR)
	live.clock+=2
	caves.tick(live,P)
	assert(caves.pools.has(C) and live.health==hp, 'allow escape on load')
	live.clock+=1.6
	caves.tick(live,P)
	assert(live.health<hp)
	print('WALL_CREATIVE_COVER_RELOAD_UNLOAD_OK')
	if AudioServer.get_driver_name()!='Dummy': await create_timer(4.0).timeout
	w.free()
	print('DEEP_CAVES_OK')
	quit()
