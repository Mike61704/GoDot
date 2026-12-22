extends SceneTree
## Full world boot, mounted terrain, production click edges and mining ticks.
const CELL := Vector3i(8,9,6)
var w := WorldRoot.new()
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		print("FAIL ", label)
func capture(label: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	var path := "user://reward_" + label + ".png"
	check(root.get_texture().get_image().save_png(path) == OK, path)
	print(ProjectSettings.globalize_path(path))

func run() -> void:
	w.save_root = "user://reward_test_%s" % Time.get_ticks_usec()
	w.streaming = false
	w.scripted_drive = false
	w.make_player = true
	w.show_hud = true
	w.walk_window = [0,1,0,1]
	w.spawn_valid = true
	w.spawn_point = Vector3(8.5,9.85,9.2)
	w.rd = preload("res://tests/mesher_test.gd")._blank_rd()
	for x in 16:
		for z in 16: WorldGen.set_block(w.rd,x,8,z,Blocks.Id.STONE)
	WorldRoot.set_ray_world(w.rd)
	root.add_child(w)
	w.set_physics_process(false)
	w.player.external_drive = true
	w.player.set_physics_process(false)
	w._living = preload("res://scripts/living_world.gd").new()
	w.add_child(w._living)
	w._living.set_physics_process(false)
	w._living.set_process(false)
	var cam: Camera3D = w.player.get_node("Camera3D")
	var inv := w._inventory
	set_meta('audio_probe', true)
	w._m9_tick(1.0/60)
	inv.load_data({})
	inv.add(Blocks.Id.STONE, PlayerInventory.MAX_STACK * PlayerInventory.TOTAL_SLOTS)
	w._spawn_block_drop(CELL, Blocks.Id.DIRT)
	w.player.position = w._drops[0].position
	for i in 40: w._tick_drops(1.0/60)
	check(w._drops.size() == 1 and tones().is_empty(), 'full bag silent')
	inv.remove(Blocks.Id.STONE, PlayerInventory.MAX_STACK)
	for i in 40: w._tick_drops(1.0/60)
	check(w._drops.is_empty() and inv.count_of(Blocks.Id.DIRT) == 1, 'ground transfer')
	check(tones().size() == 1, 'one synthesized item bleep')
	var live = w._living
	live.collect(w.player.position)
	inv.coins.test = [8.5,9,6.5,4]
	var gold := inv.gold
	live.collect(w.player.position)
	check(inv.gold == gold, 'coin delay')
	await create_timer(.55).timeout
	live.collect(w.player.position)
	check(inv.gold == gold+4 and tones().size() == 1, 'coin collected with one bleep')
	await create_timer(.4).timeout
	AudioServer.set_bus_mute(0,true)
	w._spawn_block_drop(CELL, Blocks.Id.DIRT)
	for i in 30: w._tick_drops(1.0/60)
	check(inv.count_of(Blocks.Id.DIRT) == 2 and tones().is_empty(), 'silent muted pickup')
	AudioServer.set_bus_mute(0,false)
	w.player.position = w.spawn_point
	var pos := Vector3(8.5,9,5.5)
	cam.look_at(pos+Vector3.UP*.74)
	live.add_actor('hunt','animal','deer',pos)
	await capture('before')
	var prey:Dictionary = live.actors.hunt
	live.hit(prey,999,true)
	live.hit(prey,999,true)
	check(live.xp == 5 and live.state.xp == 5, 'animal XP saved once immediately')
	await create_timer(.46).timeout
	await capture('drop')
	check(get_node_count_in_group('reward_orb') > 0, 'orbs after hunt')
	var orb := get_first_node_in_group('reward_orb') as Node3D
	var distance := orb.global_position.distance_to(w.player.global_position) if orb else 0.0
	await create_timer(.54).timeout
	check(is_instance_valid(orb) and orb.global_position.distance_to(w.player.global_position) < distance*.85, 'orb flies toward player')
	await capture('flight')
	await create_timer(.55).timeout
	check(live.xp == 5 and get_node_count_in_group('reward_orb') == 0, 'arrival does not credit again')
	check(preload('res://scripts/play_audio.gd').deadlines.has('reward.xp'), 'arrival note')
	live.add_actor('friend','town','guard',pos)
	live.actors.friend.village = 'test'
	live.hit(live.actors.friend,999,true)
	live.add_actor('guardkill','enemy','goblin',pos)
	live.hit(live.actors.guardkill,999,false)
	check(live.xp == 5 and get_node_count_in_group('reward_orb') == 0, 'no civilian or passive XP')
	live.add_actor('foe','enemy','goblin',pos)
	live.hit(live.actors.foe,999,true)
	check(live.xp == 30 and get_node_count_in_group('reward_orb') > 0, 'immediate hostile XP')
	await create_timer(.35).timeout
	live.free()
	w._living = preload('res://scripts/living_world.gd').new()
	w.add_child(w._living)
	check(w._living.xp == 30 and get_node_count_in_group('reward_orb') == 0, 'unload cancels flight without losing XP')
	w.free()
	await process_frame
	print('REWARD_FAIL' if failed else 'REWARD_OK')
	quit(1 if failed else 0)

func tones() -> Array:
	return get_nodes_in_group('field_sound').filter(func(p): return p is AudioStreamPlayer and p.bus == 'Effects' and p.stream is AudioStreamWAV)
