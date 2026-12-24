extends "res://tests/touch_controls_test.gd"
## Ordinary seeded Survival world. No water edits, actor injection or AI calls
## for the approach, bite and boarding. Optional -- --capture saves player views.
const SEA := Vector3(202.5,88.57,234.5)
var folder := "user://sea_shark_%d" % Time.get_ticks_usec()
var live
var sounds:Array[String] = []
var recorder:AudioEffectRecord
var source:AudioStreamPlayer3D

func _sound(node:Node):
	if node is AudioStreamPlayer3D and node.stream:
		var file:String = node.stream.resource_path.get_file()
		if file in ['combat.warning.ogg','combat.flesh.ogg']:
			source = node
			sounds.append(file)
			check(node.bus=='Effects' and node.stream.get_length()>0,'Silent cue or wrong bus')

func boot() -> bool:
	world.streaming = true
	world.show_hud = true
	world.load_radius = 0
	world.mesh_radius_blocks = 64
	world.world_seed = 23
	world.save_root = folder
	world._time = .43
	world._day_len = 100000
	root.add_child(world)
	live = world._living
	live.field.child_entered_tree.connect(_sound)
	for frame in 360:
		await physics_frame
		if not world.player_held_by_stream and world._inv_loaded: return true
	return false

func shot(tag:String):
	if not "--capture" in OS.get_cmdline_user_args(): return
	await RenderingServer.frame_post_draw
	var path := folder.path_join(tag+".png")
	check(root.get_texture().get_image().save_png(path)==OK,"Capture failed")
	print("SHARK_VIEW ",ProjectSettings.globalize_path(path))

func close_world():
	world.queue_free()
	await process_frame
	await process_frame

func _run() -> void:
	if not await boot():
		push_error("Startup failed")
		quit(1)
		return
	set_meta("audio_probe",true)
	var player = world.player
	var floor_y := WorldGen.top_solid(world.rd,202,234)
	print("SHARK_SEA seed=23 pos=",SEA," floor=",floor_y)
	check(floor_y<=82 and live.gen.landscape(202,234).y==WorldGen.Biome.SEA,"Expected naturally deep sea")
	world._inventory.select_item(202)
	player.global_position = SEA
	player.velocity = Vector3.ZERO
	player.view_pitch = -.06
	var hp:int = live.health
	for frame in 160: await physics_frame
	check(player._water_depth()>.65 and not player.is_on_floor(),"Not swimming")
	await shot("circle")
	if '--record' in OS.get_cmdline_user_args():
		recorder = AudioEffectRecord.new()
		recorder.format = AudioStreamWAV.FORMAT_16_BITS
		AudioServer.add_bus_effect(0,recorder)
		recorder.set_recording_active(true)
	var fin = live.get_node_or_null("SeaShark")
	check(fin!=null and fin.visible and live.health==hp,"Expected circling fin before any damage")
	if fin:
		var start:Vector3 = fin.position
		var swing:float = fin.tail.rotation.y
		var warned := -1
		var bitten := -1
		for frame in 410:
			await physics_frame
			if warned<0 and "Shark" in live.message:
				warned = frame
				check(start.distance_to(fin.position)>2 and fin.tail.rotation.y!=swing,'Static fin')
				check(sounds==['combat.warning.ogg'],'Warning missing or doubled: '+str(sounds))
				check(is_instance_valid(source) and source.playing and source.global_position.distance_to(fin.position)<.3 and source.stream.get_length()/source.pitch_scale>.65,'Warning too brief or misplaced')
			if warned>=0 and frame==warned+58:
				check(fin.jaw.rotation.x<-.5,'No visible tell')
				await shot("tell")
			if warned>=0 and frame==warned+105: await shot("lunge")
			if live.health!=hp:
				bitten = frame
				check(is_instance_valid(source) and source.playing and source.global_position.distance_to(SEA)<1.3 and source.stream.get_length()/source.pitch_scale<.4,'Missing short positional bite')
				await shot("bite")
				break
		print("SHARK_CONTACT warning=",warned," bite=",bitten," hp=",hp,"->",live.health)
		check(warned>=0 and bitten-warned>=72 and live.health<hp,"No warned bite")
		check(sounds==['combat.warning.ogg','combat.flesh.ogg'],'Incorrect bite cues: '+str(sounds))
		if failures==0: await aboard(fin)
	remove_meta('audio_probe')
	await create_timer(1.0).timeout
	await close_world()
	if failures==0: print("SEA_SHARK_OK")
	quit(1 if failures else 0)

func aboard(fin):
	var player = world.player
	var inv = world._inventory
	var hp:int = live.health
	for i in 220:
		await physics_frame
		if recorder and i==90:
			recorder.set_recording_active(false)
			var path := folder.path_join('shark.wav')
			check(recorder.get_recording().save_to_wav(path)==OK,'Mixer capture failed')
			print('SHARK_MIX ',ProjectSettings.globalize_path(path))
			AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	check(not fin.visible and live.health==hp,'Bite repeated during recovery')
	check(inv.remove(100) and inv.add(643)==1 and inv.select_item(643),'Boat in hotbar')
	# Wait through the real cooldown, then launch by Interact in mid-lunge.
	for i in 1150:
		await physics_frame
		if live.sea_shark.phase==live.sea_shark.Phase.LUNGE: break
	check(live.sea_shark.phase==live.sea_shark.Phase.LUNGE,'Expected second lunge')
	hp = live.health
	player.view_pitch = -.26
	for i in 5: await physics_frame
	check(live.sea_shark.phase==live.sea_shark.Phase.LUNGE,'Not charging at launch')
	var event := InputEventKey.new()
	event.keycode = Bindings.key('interact')
	event.pressed = true
	live._unhandled_key_input(event)
	check(live.rowboat.mounted and not inv.has(643),'Launch failed: '+live.message)
	if not live.rowboat.mounted: return
	for i in 100: await physics_frame
	check(not fin.visible and hp==live.health,'Hit after launch')
	var seat:Vector3 = player.position
	world.flush_dirty()
	await close_world()
	world = WorldRoot.new()
	check(await boot(),'Stream held on boat reload')
	check(world.player.position.distance_to(seat)<.01 and live.rowboat.mounted,'Not remounted')
	Input.action_press('move_forward')
	for i in 34: await physics_frame
	Input.action_release('move_forward')
	for i in 436: await physics_frame
	check(live.rowboat.mounted and seat.z-world.player.position.z>.6,'Could not row after reload')
	check(live.health>=hp and live.sea_shark.body==null,'Shark attacked saved boat')
	check(sounds==['combat.warning.ogg','combat.flesh.ogg','combat.warning.ogg'],'Unexpected sounds: '+str(sounds))
	print('SHARK_ABOARD seat=',seat,' rowed=',seat.z-world.player.position.z,' hp=',hp,'->',live.health,' cues=',sounds)
	await shot('aboard')
