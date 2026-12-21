extends "res://tests/world_map_test.gd"

func run() -> void:
	root.size = Vector2i(1280,720)
	var world := WorldRoot.new()
	world.streaming = true
	world.show_hud = true
	world.world_seed = 1337
	world.save_root = "user://dungeon_chart_" + str(Time.get_ticks_usec())
	world.load_radius = 0
	world.threaded_streaming = false
	root.add_child(world)
	world.player_held_by_stream = false
	world.hud._update_loading()
	var live = world._living
	live.populate(world.player.position)
	var plan: Dictionary = live.vaults.plans[Vector2i.ZERO]
	world.player.position = Vector3(plan.rooms[0])+Vector3(.5,0,.5)
	live.vaults.scan(live,world.player.position)
	var mini = world.hud.get_node("MiniMap")
	mini._process(0)
	key(KEY_M)
	var panel = mini.atlas
	var chart = panel.chart
	if not panel.visible or not chart._pending.is_empty() or not chart.get("dungeon"):
		push_error("M underground still charts surface regions")
		quit(1)
		return
	var survey = chart.dungeon
	assert(survey.inside and survey.rooms.size() == 1 and survey.seals.is_empty())
	assert(chart.heading == mini.heading and panel.vault_key.visible)
	assert(survey.explored[survey.xz(plan.rooms[0])] == survey.FLOOR)
	assert(survey.WALL in survey.explored.values())
	key(KEY_M)
	var v = live.vaults.active[Vector2i.ZERO]
	world.player.position = v.base + Vector3(plan.entry) + Vector3(0,-6,6)
	mini._process(0)
	assert(survey.inside and mini.visible)
	for n in range(1,19):
		world.player.position = v.base + Vector3(plan.entry) + Vector3(0,-n,n)
		mini._process(0)
	for room in plan.rooms:
		world.player.position = v.base + Vector3(room)
		mini._process(0)
	for edge in plan.get("shortcuts",[]):
		if edge[2] != 0: continue
		var mid: Vector3i = (edge[0]+edge[1])/2
		var dir: Vector3i = (edge[1]-edge[0]).sign()
		world.player.position = v.base + Vector3(mid-dir) + Vector3.UP
		mini._process(0)
		assert(survey.explored[survey.xz(mid-dir)] == survey.DECK,"Walkable deck shown as wall")
		assert(survey.explored[survey.xz(mid)] == survey.LOWER,"Missing lower floor")
	assert(survey.rooms.size() == plan.rooms.size() and survey.seals.size() == 2)
	var b=v.bridge
	world.player.position=b.origin-b.dir*1.5
	mini._process(0)
	b.deck.rotation.x=0
	mini._process(0)
	var point=survey.xz(Vector3i((b.origin+b.dir*.5).floor()))
	assert(survey.explored[point]==survey.DECK,'lowered bridge')
	key(KEY_M)
	assert(chart.dungeon.explored[point]==survey.DECK)
	key(KEY_M)
	world.player.position = v.base + Vector3(plan.gate) + Vector3.FORWARD*2
	mini._process(0)
	assert(survey.explored[survey.gate] == survey.GATE)
	world.player.position = v.base + Vector3(plan.switches[0]) + Vector3.RIGHT*2
	world.player.view_yaw = -.9
	mini._process(0)
	assert(mini.heading.is_equal_approx(Vector2.UP.rotated(.9)))
	if DisplayServer.get_name() != "headless" and OS.has_environment("MAP_VIEW"):
		for width in [577,1280,1920]:
			root.size = Vector2i(width,360 if width == 577 else int(width*.5625))
			await capture("mini-%s" % width)
			key(KEY_M)
			assert(paused and panel.visible)
			await capture("vault-%s" % width)
			key(KEY_ESCAPE)
	live.state[v.key+'0'] = live.vaults.answer(plan,0)
	mini._process(0)
	assert(survey.seals[survey.xz(plan.switches[0])]=='Lit','stationary seal')
	for i in 2: live.state[v.key+str(i)] = live.vaults.answer(plan,i)
	live.vaults.refresh(live,v)
	key(KEY_M)
	assert(survey.explored[survey.gate] == survey.FLOOR)
	assert(survey.seals.values().count("Lit") == 2)
	key(KEY_HOME)
	assert(chart.center == chart.player)
	key(KEY_M)
	world.player.position = v.base + Vector3(plan.entry)
	for frame in 32: mini._process(0)
	assert(mini.visible and not survey.inside and mini.texture)
	key(KEY_M)
	assert(panel.surface_key.visible and not chart._pending.is_empty())
	key(KEY_ESCAPE)
	print("DUNGEON_CHART_OK")
	quit()

func capture(label: String) -> void:
	for frame in 4: await RenderingServer.frame_post_draw
	var path := OS.get_environment("MAP_VIEW").path_join(label+".png")
	assert(root.get_texture().get_image().save_png(path) == OK)
