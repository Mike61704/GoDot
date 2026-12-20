extends SceneTree

const Living = preload("res://scripts/living_world.gd")
const Yard = preload("res://tests/overnight_navigation.gd").Yard
const CELL := Vector3i(2,0,0)
const DT := .04

class Walker extends CharacterBody3D:
	func captured() -> bool: return false

var w := Yard.new()
var live = Living.new()
var failures := 0

func _initialize(): run.call_deferred()

func check(ok:bool, label:String):
	if not ok:
		failures += 1
		print("FAIL ",label)

func run():
	root.add_child(w)
	w.player.free()
	w.player = Walker.new()
	w.add_child(w.player)
	w.add_child(w._inventory)
	w.regions[Vector2i.ZERO] = true
	w._time = .9
	w.wall(3,6,0)
	w.player.position = Vector3(5.5,.84,.5)
	w.add_child(live)
	live.set_physics_process(false)
	live.next_scan = INF
	var key := str(CELL)
	var d = live.decor
	d.records[key] = d.plan(500,CELL,Vector3.RIGHT)
	d.mount(key)
	live.add_actor("foe","enemy","zombie",Vector3(-3.5,0,.5))
	await physics_frame
	var foe = live.actors.foe
	var leaf = d.pieces[key]
	var stages := 0
	var last := 0
	var last_time := 0.0
	set_meta("audio_probe", true)
	var safe := true
	for frame in 350:
		live._physics_process(DT)
		if not d.records.has(key): break
		var marks := leaf.get_node_or_null("Cracks") as MeshInstance3D
		if marks:
			var size:int = marks.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()
			if size > last:
				check(live.clock-last_time>1.4 and marks.visible,"distinct visible impact")
				last_time = live.clock
				last = size
				stages += 1
		safe = safe and foe.node.position.x < 2.23 and live.health == live.max_health
	check(stages==4,"four progressive crack stages")
	check(Living.Audio.deadlines.has("mining.log_hit") and Living.Audio.deadlines.has("mining.log_break"),"impact and break sounds")
	remove_meta("audio_probe")
	print("oak chase ",live.clock," at ",foe.node.position)
	check(safe and live.clock > 7,"held outside until delayed breach")
	check(not d.records.has(key) and not d.pieces.has(key),"oak breached")
	check(w._inventory.packs.size()==1,"single pack")
	await physics_frame
	for frame in 100: live._physics_process(DT)
	check(foe.node.position.x>3 and live.health<live.max_health,"resumed pursuit")
	check(not JSON.parse_string(FileAccess.get_file_as_string(live.path)).furniture.has(key),"saved removal")
	var inv = w._inventory
	inv.load_data(JSON.parse_string(JSON.stringify(inv.save_data())))
	if inv.packs.size()==1:
		Living.Packs.take(inv,0)
		check(inv.count_of(500)==1 and inv.packs.is_empty(),"recovered once after reload")
	# Iron: no remote blows, no damage through a second wall, reset on disengage.
	d.records[key] = d.plan(501,CELL,Vector3.LEFT)
	d.mount(key)
	leaf = d.pieces[key]
	await physics_frame
	foe.node.position = Vector3(-4,0,.5)
	for frame in 50: live._physics_process(DT)
	check(not leaf.has_node("Cracks"),"no remote strikes")
	w.edits[Vector3i(4,1,0)] = true
	for frame in 100: live._physics_process(DT)
	check(not leaf.has_node("Cracks"),"wall beyond door screens player")
	w.edits.erase(Vector3i(4,1,0))
	for frame in 85: live._physics_process(DT)
	check(leaf.has_node("Cracks"),"iron damage")
	live.save()
	check(JSON.parse_string(FileAccess.get_file_as_string(live.path)).furniture[key].size()==5,"no saved partial damage")
	w.player.position.x = 40
	live._physics_process(DT)
	check(not leaf.has_node("Cracks"),"retreat")
	w.player.position.x = 5.5
	for frame in 70: live._physics_process(DT)
	check(leaf.has_node("Cracks"),"resumed siege")
	d.records[key].append(true)
	live._physics_process(DT)
	check(not leaf.has_node("Cracks"),"opened")
	d.records[key][5] = false
	var start:float = live.clock
	for frame in 450:
		live._physics_process(DT)
		if not d.records.has(key): break
	print("iron hold ",live.clock-start)
	check(live.clock-start>13 and inv.packs.size()==1 and inv.packs[0].goods.has("501"),"fresh iron siege and drop")
	await physics_frame
	w.edits.clear()
	var village := Living.Homes.new()
	live.add_child(village)
	live.homes["yard"] = village
	village.build()
	var door:Dictionary = village.doors[0]
	w.player.position = Vector3(-16,.84,-6)
	foe.node.position = Vector3(-16,0,1)
	await physics_frame
	for frame in 330:
		live._physics_process(DT)
		if door.open: break
	check(door.manual and door.open and inv.packs.size()==1,"village door forced open without minting loot")
	check(not door.node.has_node("Cracks"),"village cleanup")
	# Fixed-fps frames can outrun the real audio thread. Drain the probe
	# before deleting the playback nodes and their Ogg resources.
	var deadline := Time.get_ticks_msec()+2500
	while get_node_count_in_group('field_sound')>0 and Time.get_ticks_msec()<deadline:
		OS.delay_msec(10)
		await process_frame
	for player in get_nodes_in_group("field_sound"):
		player.stop()
		player.queue_free()
	DirAccess.remove_absolute(live.path)
	DirAccess.remove_absolute(w.folder)
	w.queue_free()
	await create_timer(.4).timeout
	if not failures: print("DOOR_SIEGE_OK")
	quit(1 if failures else 0)
