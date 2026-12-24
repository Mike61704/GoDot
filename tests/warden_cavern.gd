extends 'res://tests/writ_assize.gd'
## Natural patrol, streamed cave, belt lantern. No injected enemy, threat or hit.
func guard(down:bool):
	if w.player.touch_mode:
		var e:=InputEventScreenTouch.new()
		e.position=w.get_node('TouchControls').zones.guard.get_center()
		e.pressed=down
		root.push_input(e,true)
	else:
		var e:=InputEventJoypadButton.new()
		e.button_index=JOY_BUTTON_B
		e.pressed=down
		root.push_input(e,true)
	Input.flush_buffered_events()

func run():
	root.size=Vector2i(1280,720)
	var legacy:bool='--old' in OS.get_cmdline_user_args()
	var before:=0
	if legacy:
		# Synthetic pre-sites save, never a player's world. Keep an edit
		# above the tunnel so a regenerated region cannot pass unnoticed.
		var rd:=WorldGen.generate_region(1337,0,0)
		rd.sites53=false
		rd.mine_generated=false
		rd.blocks[(164<<16)+(78<<8)+95]=B.PLANKS
		rd.heightmap[78+(164<<8)]=95
		before=hash(rd.blocks)
		assert(RegionIO.save_region(RegionIO.region_path(folder,1337,0,0),rd)==OK)
	await boot()
	live.set_physics_process(false)
	w._inventory.equipped={belt=524,shield=568,weapon=202}
	await stream_to(Vector3(132.5,18,17.5))
	for i in 155: await physics_frame
	AudioServer.set_bus_mute(0,true)
	live.set_physics_process(true)
	var hp:int=live.health
	var cam:Camera3D=w.player.get_node('Camera3D')
	var a:Dictionary={}
	var warned:=false
	var raised:=false
	for i in 590:
		await physics_frame
		if a.is_empty():
			for actor in live.actors.values():
				if actor.key.begins_with('cave/'):
					a=actor
					print('CAVERN_SPAWN ',a.key,' ',a.home,' T',a.rank)
					break
			if a.is_empty(): continue
		var dir:Vector3=live.body_bounds(a).get_center()-cam.global_position
		w.player.move_and_turn(1.0/60,Vector2.ZERO,atan2(-dir.x,-dir.z),asin(dir.normalized().y),false)
		if not warned and a.has('advance_at'):
			print('CAVERN_ALERT ',live.message,' ',a.node.position,' wait=',a.advance_at-live.clock)
			warned=a.rank>=3 and 'Watch' in live.message and a.advance_at-live.clock>.7 and live.health==hp
			if not warned: break
			await capture('cave_watch')
		if not raised and a.has('tell') and live.clock-a.special_start>.22:
			print('CAVERN_WINDUP ',a.tell.style,' ',live.hud.tell_text,' hp=',live.health)
			guard(true)
			raised=true
			await capture('cave_bite')
		if live.blocked or live.health<hp: break
	var ok:bool=warned and raised and live.guarding and live.blocked and live.health==hp
	print('CAVERN_CONTACT hp=',live.health,' guarding=',live.guarding,' blocked=',live.blocked,' ',live.message)
	if raised: guard(false)
	if legacy:
		assert(not w.regions[Vector2i.ZERO].sites53 and w.get_block_world(78,95,164)==B.PLANKS)
		assert(hash(w.regions[Vector2i.ZERO].blocks)==before)
		print('CAVERN_LEGACY_EDIT_OK')
	AudioServer.set_bus_mute(0,false)
	await stop_world()
	if not ok:
		print('CAVERN_DEFENCE_MISSING')
		quit(1)
		return
	print('WARDEN_CAVERN_OK')
	quit()
