extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	set_meta("audio_probe", true)
	var shop = preload("res://scripts/trade_panel.gd").new()
	root.add_child(shop)
	var world = preload("res://scripts/world_root.gd").new()
	if not shop.has_method("_trade_sound") or not world.has_method("_mine_sound"):
		printerr("Missing transaction or mining audio")
		world.free()
		shop.free()
		quit(1)
		return
	shop._trade_sound()
	shop.buy = false
	shop._trade_sound()
	shop.feedback = "Insufficient gold"
	shop._trade_sound()
	assert(world._mine_sound(Blocks.Id.LOG,false)=="mining.log_hit")
	for broken in [true,false]: assert(world._mine_sound(Blocks.Id.SAND,broken)=="mining.sand")
	for broken in [false,true]:
		for id in Blocks.COUNT:
			var cue:String=world._mine_sound(id,broken)
			assert(cue!='mining.swing',Blocks.NAMES[id])
			if id in [Blocks.Id.LEAF,Blocks.Id.THATCH] or Blocks.is_plant(id):
				assert(cue=='mining.rustle' and ResourceLoader.exists('res://assets/field_audio/mining.rustle.ogg'))
			if id==Blocks.Id.GLASS and not broken:assert(cue=='mine.stone.contact')
	var materials := [Blocks.Id.STONE, Blocks.Id.LOG, Blocks.Id.GLASS]
	var sounds := [world._mine_sound(Blocks.Id.STONE, false)]
	for material in materials:
		sounds.append(world._mine_sound(material, true))
	world.free()
	if sounds != ["mine.stone.contact", "mining.stone_break", "mining.log_break", "mining.glass"]:
		printerr("Unexpected mining cues: ", sounds)
		quit(1)
		return
	var trades := []
	for sound in shop.get_children():
		trades.append(sound.stream.resource_path.get_file().get_basename())
		sound.stop()
	shop.card.free()
	shop.free()
	if trades != ["trade.buy", "trade.sell", "ui.error"]:
		printerr("Unexpected trade cues: ", trades)
		quit(1)
		return
	preload("res://scripts/play_audio.gd").deadlines.clear()
	var inv := PlayerInventory.new()
	inv.ensure_ready()
	var hud := preload("res://scripts/hud.gd").new()
	root.add_child(hud)
	hud.attach_inventory(inv)
	hud._toggle_inv()
	hud._close_inv()
	hud._toggle_craft()
	var craft = hud._craft
	for i in craft._cards.size():
		if craft._cards[i].r.recipe == "planks":
			craft._select(i)
			craft._do_craft()
			inv.add(Blocks.Id.LOG)
			craft._do_craft()
			break
	var cues := []
	for sound in get_nodes_in_group("field_sound"):
		cues.append(sound.stream.resource_path.get_file().get_basename())
		sound.stop()
	cues.sort() # SceneTree groups use node order, not playback order.
	await process_frame
	hud.free()
	inv.free()
	# Let the Dummy audio driver release its last mix buffers.
	for i in 35:
		OS.delay_msec(12)
		await process_frame
	if cues != ["ui.close", "ui.error", "ui.inventory", "ui.open", "workshop.planks"]:
		printerr("Unexpected action sounds: ", cues)
		quit(1)
		return
	print("ACTION_AUDIO_OK ", cues)
	quit()
