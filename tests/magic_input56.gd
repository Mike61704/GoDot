extends "res://tests/archery_input.gd"
## Same input dispatcher and fixed-step range as the bow checks.

func left(down: bool) -> void:
	click(down, MOUSE_BUTTON_LEFT)

func run() -> void:
	w.streaming = false
	w._save_base = "user://magic56_%s" % Time.get_ticks_usec()
	w.rd = preload("res://tests/mesher_test.gd")._blank_rd()
	WorldRoot.set_ray_world(w.rd)
	WorldGen.set_block(w.rd,8,7,6,Blocks.Id.STONE)
	root.add_child(w)
	var inv := PlayerInventory.new()
	inv.save_path_override = w._seed_save_dir().path_join("player_save.json")
	w.add_child(inv)
	w._inventory = inv
	w._inv_loaded = true
	inv.ensure_ready()
	w.player = preload("res://scenes/player.tscn").instantiate()
	w.player.external_drive = true
	w.player.position = Vector3(8.5,8.75,9.5)
	w.add_child(w.player)
	var live := preload("res://scripts/living_world.gd").new()
	w._living = live
	w.add_child(live)
	w.player.get_node("Camera3D").global_position = Vector3(8.5,9.3,9.5)
	live.set_physics_process(false)
	live.set_process(false)
	set_meta("audio_probe", true)
	await physics_frame
	live.add_actor("z","enemy","zombie",Vector3(8.5,8,6.5))
	var target: Dictionary = live.actors.z
	target.hp = 100
	inv.add(575)
	inv.select_item(575)
	live.mana = 25
	left(true)
	left(false)
	tick(15)
	check(live.mana == 25 and target.hp == 100, "windup is free")
	tick(1)
	check(w._swing.struck and live.mana == 0 and target.hp == 100, "contact launches without hitscan")
	tick(20)
	check(target.hp == 90 and target.get("frost_until",0) > live.clock, "frost arrives after flight")
	target.goal = target.node.position + Vector3.RIGHT * 2
	var start: Vector3 = target.node.position
	live.walk(target,.05,2)
	check(is_equal_approx(target.node.position.x - start.x,.05), "frost halves walking speed")
	live.clock += 3.1
	var chilled: Vector3 = target.node.position
	live.walk(target,.05,2)
	check(is_equal_approx(target.node.position.x - chilled.x,.1), "normal speed after thaw")
	target.node.position = start
	tick(80)
	live.mana = 24
	WorldGen.set_block(w.rd,8,9,8,Blocks.Id.STONE)
	left(true)
	tick(22)
	check(w._mine_progress == 0 and w.get_block_world(8,9,8) == Blocks.Id.STONE, "failed cast never mines")
	check(live.mana == 24 and live.message == "Need 25 mana", "refusal at 24")
	left(false)
	WorldGen.set_block(w.rd,8,9,8,Blocks.Id.AIR)
	tick(25)
	live.mana = 40
	live.level = 4
	live.state.skill_paths = {"2":"Mage", "4":"Mage"}
	var staff_slot := inv.selected_index()
	left(true)
	left(false)
	key(KEY_1 + (staff_slot+1)%9)
	key(KEY_1 + staff_slot)
	tick(40)
	check(live.mana == 40 and target.hp == 90, "same-frame swap cancels pending tap")
	live.until = 0
	var gold := "    %d gold    " % inv.gold
	live.label.text = gold
	w._process(0)
	check("LMB" in live.label.text and "Frost Spike" in live.label.text and "20 mana" in live.label.text, "Mage price on HUD")
	var feet := w.player.global_position - Vector3.UP * .85
	live.Packs.leave(inv, feet, {"gold":3})
	live.label.text = gold + live.interact(feet,false)
	w._process(0)
	check("F   Take spoils" in live.label.text, "interaction survives spell prompt")
	w._build_preview.prompt = "RMB Place"
	w._process(0)
	check("F   Take spoils" in live.label.text, "interaction survives placement prompt")
	w._build_preview.prompt = ""
	key(KEY_F)
	check(inv.packs.is_empty() and live.mana == 40, "F loots instead of casting")
	live.until = 0
	gold = "    %d gold    " % inv.gold
	left(true)
	tick(80)
	check(live.mana == 20 and target.hp == 79, "Mage bonus and no second hit during cooldown")
	tick(50)
	left(false)
	check(live.mana == 0 and target.hp == 68, "holding resumes after recovery")
	inv.add(205)
	inv.add(206)
	inv.select_item(205)
	tick(1)
	live.label.text = gold
	w._process(0)
	check("Nock arrow" in live.label.text, "bow prompt replaces spell")
	live.until = live.clock + 1
	live.label.text = gold + "Quest complete"
	w._process(0)
	check(live.label.text == gold + "Quest complete", "timed message stays first")
	w.free()
	for i in 20:
		OS.delay_msec(12)
		await process_frame
	if not failed: print("MAGIC_INPUT56_OK")
	quit(int(failed))
