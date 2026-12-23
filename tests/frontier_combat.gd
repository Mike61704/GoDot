extends SceneTree
const Fixture=preload('res://tests/realms_test.gd').Fixture
const Live=preload('res://scripts/living_world.gd')
func _initialize(): run.call_deferred()
func run():
	var w:=Fixture.new()
	root.add_child(w)
	w.add_child(w.player)
	w.add_child(w._inventory)
	var sim:=Live.new()
	w.add_child(sim)
	sim.set_physics_process(false)
	var inv:=w._inventory
	inv.add(Blocks.Id.LOG,5)
	inv.gold=13
	inv.equipped.shield=568
	var death:=Vector3(8,0,2)
	w.player.position=death+Vector3.UP*.84
	sim.origin=Vector3.UP*.84
	sim.damage(500,'Zombie')
	assert(w.player.position==sim.origin and sim.health==sim.max_health)
	assert(inv.gold==7 and inv.count_of(Blocks.Id.LOG)==0 and inv.equipped.shield==568,'missing recovery pack')
	var roundtrip=JSON.parse_string(JSON.stringify(inv.save_data()))
	inv.load_data(roundtrip)
	assert('Recover' in sim.interact(death,false))
	sim.interact(death,true)
	sim.interact(death,true)
	assert(inv.gold==13 and inv.count_of(Blocks.Id.LOG)==5,'lost or duplicated supplies')
	sim.clock=8
	sim.guarding=true
	sim.damage(5,'Guard',Vector3.FORWARD)
	assert(sim.health==sim.max_health and sim.stamina==82 and sim.impact_direction==Vector2.UP)
	sim.clock+=2
	sim.damage(5,'Guard',Vector3.BACK)
	assert(sim.health<sim.max_health and sim.impact_direction==Vector2.DOWN)
	sim.add_actor('foe','enemy','zombie',Vector3.FORWARD)
	var foe:Dictionary=sim.actors.foe
	foe.aim='player'
	sim.player_hit(foe,2)
	assert(foe.hp==foe.max_hp-4 and not foe.has('aim') and foe.stagger_until>sim.clock)
	assert(sim.focused_enemy==foe)
	sim.state.hunger=68.0
	sim.hud.refresh(sim)
	assert(sim.hud.last.has('Zombie') and sim.hud.last.has(68))
	if OS.has_environment('VC_HUD_CAPTURE') and DisplayServer.get_name()!='headless':
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment('VC_HUD_CAPTURE'))
	sim.hit(foe,99,true)
	assert(not inv.packs.is_empty() or not inv.coins.is_empty())
	inv.packs.clear()
	inv.add(Blocks.Id.LOG,99999)
	var before:=inv.count_of(Blocks.Id.LOG)
	Live.Packs.leave(inv,death,{Blocks.Id.LOG:5})
	assert(Live.Packs.take(inv,0)=='' and inv.packs.size()==1)
	assert(inv.remove(Blocks.Id.LOG,2))
	Live.Packs.take(inv,0)
	assert(inv.count_of(Blocks.Id.LOG)==before and inv.packs[0].goods[str(Blocks.Id.LOG)]==3)
	DirAccess.remove_absolute(sim.path)
	DirAccess.remove_absolute(w.folder)
	print('FRONTIER_COMBAT_OK')
	quit()