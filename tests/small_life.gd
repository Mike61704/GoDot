extends SceneTree

const Live = preload("res://scripts/living_world.gd")
const P := Vector3(128, 41, 128)
class Field extends WorldRoot:
	func _ready(): pass
	func _seed_save_dir() -> String: return "user://small-life-probe"

func _initialize():
	call_deferred("probe")

func probe():
	set_meta("audio_probe", true)
	var w := Field.new()
	w.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(w)
	w.rd = {"heightmap":PackedByteArray(), "blocks":PackedByteArray()}
	w.rd.heightmap.resize(65536)
	w.rd.blocks.resize(256*256*256)
	for x in range(90,166):
		for z in range(90,166): WorldGen.set_block(w.rd,x,40,z,Blocks.Id.GRASS)
	w.regions[Vector2i.ZERO] = w.rd
	w._inventory = PlayerInventory.new()
	w.tree_exiting.connect(w._inventory.free)
	var live := Live.new()
	w.add_child(live)
	live.process_mode = Node.PROCESS_MODE_PAUSABLE
	live.set_physics_process(false)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = P + Vector3.UP*1.6
	var light := DirectionalLight3D.new()
	root.add_child(light)
	light.rotation_degrees = Vector3(-55,-35,0)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("97c8ec")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = .65
	camera.environment = env
	var lawn := MeshInstance3D.new()
	lawn.mesh = BoxMesh.new()
	lawn.scale = Vector3(76,1,76)
	lawn.position = P-Vector3.UP*.5
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("6d9945")
	lawn.material_override = mat
	root.add_child(lawn)
	var life = live.small_life
	life.rng.seed = 53
	var effects := AudioEffectCapture.new()
	var ambience := AudioEffectCapture.new()
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Effects"),effects)
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Ambience"),ambience)
	var wing := 0.0
	var start := Vector3.INF
	var called := false
	for frame in 720:
		life.tick(live,P,1.0/60)
		var bird = live.get_node_or_null("Songbird")
		if not bird or not bird.visible: continue
		if not start.is_finite():
			start = bird.position
			wing = bird.get_child(0).rotation.z
		var voice = get_first_node_in_group("field_sound")
		if voice is AudioStreamPlayer3D and voice.playing and voice.global_position.distance_to(bird.position)<.1:
			print("FLYBY ",voice.stream.resource_path," ",bird.position)
			called = wing != bird.get_child(0).rotation.z and start.distance_to(bird.position)>3 and camera.is_position_in_frustum(bird.position)
			break
	if not called:
		push_error("Missing flapping flyby with spatial playback")
		quit(1)
		return
	await snap("flight")
	await measure(effects,"song")
	if failed: return
	for i in 300: life.tick(live,P,1.0/60)
	if count(live,"Songbird"):
		push_error("Flyby never leaves")
		quit(1)
		return
	var village := Node3D.new()
	live.add_child(village)
	live.homes.test = village
	village.position = P
	var street := preload("res://scripts/street_details.gd").new()
	street.name = "StreetDetails"
	village.add_child(street)
	street.detail(-1,-3,1084)
	street.detail(1,-3,1002)
	street.refresh(w)
	camera.look_at(P+Vector3(0,.8,-3))
	for i in 90: life.tick(live,P,1.0/60)
	await snap("garden")
	var buzz = live.get_node_or_null("HiveBuzz")
	if not buzz or not buzz.playing or buzz.global_position.distance_to(street.get_child(0).global_position)>1 or count(live,"Bee")<2 or count(live,"Butterfly")<1:
		push_error("Town skep or flower lacks pollinators and spatial buzz")
		quit(1)
		return
	var butterfly := live.get_node("ButterflyBlue0")
	var old_pos:Vector3 = butterfly.position
	var old_wing:float = butterfly.get_child(0).rotation.z
	for i in 10: life.tick(live,P,1.0/60)
	if butterfly.position==old_pos or butterfly.get_child(0).rotation.z==old_wing:
		push_error("Static butterfly")
		quit(1)
		return
	await snap("flutter")
	await measure(ambience,"buzz")
	if failed: return
	print("HIVE ",buzz.stream.get_length()," ",buzz.global_position," pitch ",buzz.pitch_scale)
	street.get_child(0).hide()
	for i in 90: life.tick(live,P,1.0/60)
	if count(live,"Bee") or buzz.playing:
		push_error("Phantom bees")
		quit(1)
		return
	live.homes.clear()
	village.hide()
	live.decor.records["probe"] = [1084,128,41,126,0]
	live.decor.mount("probe")
	for i in 60: life.tick(live,P,1.0/60)
	if not buzz.playing or count(live,"Bee")<2:
		push_error("Mounted skep missed")
		quit(1)
		return
	live.decor.pieces.probe.queue_free()
	live.decor.pieces.clear()
	live.decor.records.clear()
	for x in range(118,139,3):
		for z in range(118,139,2):
			WorldGen.set_block(w.rd,x,41,z,Blocks.Id.FLOWER_RED)
			w.rd.heightmap[x+256*z] = 40 # generated flowers leave the grass height intact
	for i in 90: life.tick(live,P,1.0/60)
	if count(live,"WildHive")!=2 or count(live,"Bee")<2 or count(live,"Butterfly") not in range(1,6):
		push_error("Wild flower meadow lacks bounded colony")
		quit(1)
		return
	var first:Vector3 = life.flowers[0]
	life.tick(live,P+Vector3.RIGHT*1.3,.7)
	if life.flowers.has(first) and life.flowers[0]!=first:
		push_error("A short player step teleports butterflies between retained flowers")
		quit(1)
		return
	var hive := live.get_node("WildHive0")
	camera.position = hive.position+Vector3(1,1.5,3)
	camera.look_at(hive.position+Vector3.UP*.6)
	await snap("wild")
	w._time = .92
	for i in 6: life.tick(live,P,1.0/60)
	if life.scan<=0 or not hive.visible or count(live,"Bee") or count(live,"Butterfly") or buzz.playing:
		push_error("Night must preserve stationary hives without rescanning every frame")
		quit(1)
		return
	w._time = .48
	var pos := Vector3i(hive.position.floor())
	WorldGen.set_block(w.rd,pos.x,pos.y-1,pos.z,Blocks.Id.AIR)
	for i in 60: life.tick(live,P,1.0/60)
	if hive.visible and Vector3i(hive.position.floor())==pos:
		push_error("Floating nest after support removal")
		quit(1)
		return
	life.tick(live,P-Vector3.UP*10,.03)
	if count(live,"Bee") or count(live,"Butterfly") or buzz.playing or count(live,"Songbird"):
		push_error("Underground wildlife")
		quit(1)
		return
	w.rd = WorldGen.generate_region(w._cfg_seed,0,0)
	w.regions[Vector2i.ZERO] = w.rd
	var before := hash(w.rd.blocks)
	var groups := {}
	var meadows := 0
	var started := Time.get_ticks_usec()
	for x in range(12,245,16):
		for z in range(12,245,16):
			var pos3 := Vector3(x,1+WorldGen.column_height(w.rd,x,z),z)
			life.tick(live,pos3,.7)
			if count(live,"Butterfly"): meadows += 1
			if hive.visible: groups[hive.position] = true
	print("GENERATED ",w._cfg_seed," groups=",groups.size()," meadows=",meadows," scan_us=",Time.get_ticks_usec()-started)
	if groups.is_empty() or not meadows or hash(w.rd.blocks)!=before:
		push_error("Generated habitat missing or terrain modified")
		quit(1)
		return
	print("SMALL_LIFE_OK")
	quit()

func count(live,kind:String) -> int:
	var n := 0
	for child in live.get_children():
		if child is Node3D and child.visible and child.name.begins_with(kind): n += 1
	return n

func snap(tag:String):
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	var path := "user://small_life_"+tag+".png"
	print(ProjectSettings.globalize_path(path)," status ",root.get_texture().get_image().save_png(path))

var failed := false
func measure(capture:AudioEffectCapture,tag:String):
	capture.clear_buffer()
	var peak := Vector2.ZERO
	for i in 35:
		await process_frame
		for sample in capture.get_buffer(capture.get_frames_available()): peak = peak.max(sample.abs())
	print(tag," L/R peak ",peak)
	if peak.length()<.001 or is_equal_approx(peak.x,peak.y):
		failed = true
		push_error("Silent "+tag)
		quit(1)
