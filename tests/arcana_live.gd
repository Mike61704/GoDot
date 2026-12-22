extends "res://tests/kiln_world.gd"

func run():
	if DisplayServer.get_name()=='headless': root.size=Vector2i(1013,450)
	w.streaming=false
	w._save_base='user://arcana_'+str(Time.get_ticks_usec())
	w.rd=preload('res://tests/mesher_test.gd')._blank_rd()
	WorldRoot.set_ray_world(w.rd)
	root.add_child(w)
	var inv=PlayerInventory.new()
	inv.save_path_override=w._seed_save_dir().path_join('player_save.json')
	w.add_child(inv)
	w._inventory=inv
	w._inv_loaded=true
	inv.ensure_ready()
	w.player=preload('res://scenes/player.tscn').instantiate()
	w.player.external_drive=true
	w.player.position=Vector3(8.5,9.85,9)
	w.add_child(w.player)
	w.hud=GameHUD.new()
	w.hud.setup(w,w.player)
	w.add_child(w.hud)
	w.hud.attach_inventory(inv)
	var live=preload('res://scripts/living_world.gd').new()
	w._living=live
	w.add_child(live)
	live.set_physics_process(false)
	live.set_process(false)
	for x in range(1,16):
		for z in range(1,16): WorldGen.set_block(w.rd,x,8,z,Blocks.Id.STONE)
	await physics_frame
	inv.set_creative(false)
	if live.get('arcana') == null:
		print('FAIL: no magic service in world')
		quit(1)
		return
	var spell = live.arcana
	assert(live.conjure.join(live))
	assert(spell.points(live)==3 and spell.learn(live,'duration') and spell.learn(live,'cohort'))
	live.level = 16
	assert(spell.learn(live,'heal') and spell.learn(live,'armor'))
	live.health=4
	live.mana=100
	live.save()
	var scene = live.get_script()
	live.free()
	live=scene.new()
	w._living=live
	w.add_child(live)
	live.set_physics_process(false)
	live.set_process(false)
	assert(live.arcana.points(live)==13 and live.arcana.rank(live,'heal')==1)
	print('ARCANA_SAVE_OK')
	var profile:Dictionary = live.conjure.profile(live)
	assert(profile.duration == 26 and profile.capacity == 2)
	var old:int = Bindings.key('heal')
	var cfg := SettingsStore.current()
	cfg['keys/heal'] = KEY_BACKSLASH
	press(old)
	assert(live.health==4)
	w.player.inventory_open=true
	press(KEY_BACKSLASH)
	w.player.inventory_open=false
	assert(live.health==4)
	press(KEY_BACKSLASH)
	cfg['keys/heal'] = old
	assert(live.health==10 and live.mana==80)
	press(old)
	assert(live.health==10 and live.mana==80)
	press(Bindings.key('armor'))
	assert(live.mana==55)
	live.damage(8,'Training')
	assert(live.health==4)
	w.flush_dirty()
	var data = JSON.parse_string(FileAccess.get_file_as_string(live.path))
	assert(data.health==4 and data.mana==55 and data.arcana_recovery.heal>0)
	press(Bindings.key('grimoire'))
	await process_frame
	assert(paused and w.player.inventory_open)
	press(KEY_ESCAPE)
	await process_frame
	assert(not paused and not w.player.inventory_open)
	print('ARCANA_LIVE_OK')
	w.queue_free()
	await process_frame
	await process_frame
	quit(0)
