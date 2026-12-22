extends SceneTree
## Natural cave, actual chunk meshes and AI. Raise the torch after both spawn.
const Test = preload('res://tests/cave_encounters_test.gd')
func _initialize(): run.call_deferred()
func run():
	var w=preload('res://tests/realms_test.gd').Fixture.new()
	root.add_child(w)
	w.player.free()
	w.player=preload('res://tests/combat_balance.gd').Player.new()
	w.setup()
	w.player.position=Test.P+Vector3.UP*.84
	var cam:=Camera3D.new()
	w.player.add_child(cam)
	cam.position.y=.65
	cam.fov=58
	for x in range(6,10):
		for z in [0,1,2]:
			for y in [0,1,2]:
				var chunk:=MeshInstance3D.new()
				chunk.mesh=Mesher.build_chunk_mesh(w.regions[Vector2i.ZERO],x,y,z)
				chunk.position=Vector3(x,y,z)*16
				w.add_child(chunk)
	var live=Test.Live.new()
	w.add_child(live)
	live.set_physics_process(false)
	live.next_scan=INF
	live.vaults.scan(live,Test.P)
	live._physics_process(.016)
	live.clock+=15
	live._physics_process(.016)
	assert(live.actors.size()==2)
	live.get_node('Status').hide()
	var torch=Test.Torch.new(true)
	w.player.add_child(torch)
	torch.position=Vector3(0,.15,.52)
	torch.light.shadow_enabled=true
	for a in live.actors.values(): a.stagger_until=INF
	for a in live.actors.values():
		a.stagger_until=0
		for frame in 300:
			live._physics_process(1.0/60)
			if a.node.position.distance_to(Test.P)<2.6: break
		a.stagger_until=INF
		cam.look_at(live.body_bounds(a).get_center())
		for frame in 8: await RenderingServer.frame_post_draw
		var file:=OS.get_environment('APPDATA').path_join(str(a.kind)+'.png')
		assert(root.get_texture().get_image().save_png(file)==OK)
		print('CAVE_RENDER ',file)
	w.free()
	quit()
