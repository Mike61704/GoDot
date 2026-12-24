extends 'res://tests/party_sheet_live.gd'

var w
var live
var folder := 'user://writ_'+str(Time.get_ticks_usec())
var campaign_seed := 1337
var base:Vector3
var king:Vector3
var board:Vector3
const B = Blocks.Id

func boot():
	w = load('res://scenes/world.tscn').instantiate()
	w.world_seed = campaign_seed
	w.save_root = folder
	w.load_radius = 0
	root.add_child(w)
	current_scene = w
	for i in 400:
		await physics_frame
		if w._living.initialized and w.player.is_on_floor(): break
	live = w._living
	assert(w._inv_loaded and live.initialized)
	w._inventory.set_creative(false)
	base = Vector3(live.Sites.plan(live.gen,0,0).center)+Vector3(.5,1,.5)
	live.populate(base)
	king = live.actors['(0, 0)/court/king'].node.position
	board = base+live.Street.center(2)+Vector3(-2.4,0,4.6)

func approach(at:Vector3, dz:float):
	w.player.position = at+Vector3(0,.86,dz)
	w.player.velocity = Vector3.ZERO
	w.player.view_yaw = PI if dz<0 else 0.0
	w.player.view_pitch = -.18
	await physics_frame
	await process_frame
	print('WRIT_APPROACH ',at,' ',live.interact(w.player.position-Vector3.UP*.85,false))

func capture(tag:String):
	if DisplayServer.get_name()=='headless': return
	for i in 6: await RenderingServer.frame_post_draw
	var path := 'user://writ_'+tag+'.png'
	if str(ProjectSettings.get_setting('application/config/name')).begins_with('VoxelCraftQA-'):
		path='res://artifacts/writ517_'+tag+'.png'
	assert(root.get_texture().get_image().save_png(path)==OK)
	print('CAPTURE_OK ',path)

func check_layout(card):
	for child in card.get_children():
		if not child is Label: continue
		var right:int=325 if child.position.x<325 else 1040
		assert(child.get_rect().end.x<=right,'Overwide: '+child.text)
		for other in card.get_children():
			if child==other or not other is Label: continue
			assert(not child.get_rect().intersects(other.get_rect()),'Overlap: '+child.text+' / '+other.text)

func zone(action:String):
	for down in [true,false]:
		var e:=InputEventScreenTouch.new()
		e.position=w.get_node('TouchControls').zones[action].get_center()
		e.pressed=down
		root.push_input(e,true)
		await process_frame

func walk_to_court() -> bool:
	var player=w.player
	player.set_physics_process(false)
	for point in [Vector2(11,14),Vector2(19,14),Vector2(19,28.8)]:
		for frame in 300:
			await physics_frame
			var rel:Vector3=player.position-base
			var remaining:Vector2=point-Vector2(rel.x,rel.z)
			if remaining.length()<.12: break
			if frame==299 or absf(rel.y-.85)>1.25:
				print('WRIT_BLOCKED ',rel,' toward ',point)
				return false
			player.move_and_turn(1.0/60,Vector2(-remaining.x,remaining.y).normalized(),PI,.15,false)
	player.set_physics_process(true)
	await physics_frame
	print('WRIT_WALK ',player.position,' ',live.interact(player.position-Vector3.UP*.85,false))
	return player.is_on_floor() and player.position.distance_to(king)<3.3

func run():
	root.size = Vector2i(1280,720)
	await boot()
	await approach(board,2.1)
	await capture('market')
	await approach(base+Vector3(11,0,7),-2.0)
	for i in 32:
		await physics_frame
		if live.message.begins_with('Knight:'): break
	print('WRIT_GATE ',live.message)
	assert('King' in live.message and '147' in live.message)
	var after_hail:float=live.until
	live.writs.hail(live,w.player.position)
	assert(live.until==after_hail)
	assert(await walk_to_court())
	await capture('court')
	await press(Bindings.key('interact'))
	if not paused or not live.has_node('CharacterSheet'):
		print('WRIT_MISSING: Interact at King did not open audience')
		quit(1)
		return
	var sheet = live.get_node('CharacterSheet')
	assert(sheet.page=='Journal')
	await capture('audience')
	check_layout(sheet.card)
	await click(sheet.card.get_node('Accept'))
	assert(live.state.writs.has('royal/beacons'))
	assert(live.wayfinder.tracked(live)=='writ/royal/beacons')
	await press(KEY_ESCAPE)
	assert(not paused and w.player.captured())
	await capture('tracking')
	await approach(board,2.1)
	if w.player.touch_mode: await zone('interact')
	else: await pad(JOY_BUTTON_X)
	sheet = live.get_node('CharacterSheet')
	assert(paused and sheet.page=='Journal')
	await capture('offer')
	check_layout(sheet.card)
	if DisplayServer.get_name()!='headless':
		for size in [Vector2i(577,360),Vector2i(1920,1080),Vector2i(1280,720)]:
			root.size=size
			await capture('board_'+str(size.x))
			check_layout(sheet.card)
	if w.player.touch_mode: await tap(sheet.card.get_node('Accept'))
	else: await pad(JOY_BUTTON_A)
	assert(live.state.writs.size()==2 and live.state.writs['royal/beacons'].stage==1)
	await pad(JOY_BUTTON_B)
	assert(not paused)
	var pottery:Dictionary=live.state.writs['local/(0, 0)/0']
	if pottery.kind=='kiln':
		var smith=live.actors['(0, 0)/court/smith']
		var marks:Array=live.wayfinder.markers(live).filter(func(m): return m.id=='writ/'+pottery.id)
		assert(marks.size()==1 and marks[0].pos.distance_to(Vector2(smith.node.position.x,smith.node.position.z))<1,'Find the smith for the firing mark')
		await approach(smith.node.position,-1.5)
		await press(Bindings.key('interact'))
		assert(not paused and pottery.stage==1 and 'kiln' in live.message)
		print('WRIT_SEAL ',live.message)
	await create_timer(.5).timeout
	w.queue_free()
	await process_frame
	await process_frame
	await boot()
	assert(live.state.writs.size()==2 and live.state.writs['royal/beacons'].stage==1)
	SettingsStore.current()['keys/character']=KEY_I
	assert(Bindings.key('character')==KEY_I)
	if w.player.touch_mode: await zone('character')
	else: await press(KEY_I)
	sheet=live.get_node('CharacterSheet')
	await tap(sheet.card.get_node('Journal'))
	await tap(sheet.card.get_node('Next'))
	check_layout(sheet.card)
	assert(sheet.card.has_node('Track') and not sheet.card.has_node('Deliver'))
	if w.player.touch_mode: await zone('back')
	else: await press(KEY_I)
	assert(not paused)
	await approach(king,-1.75)
	await press(Bindings.key('interact'))
	sheet = live.get_node('CharacterSheet')
	var inv = w._inventory
	var gold:int = inv.gold
	var xp:int = live.xp
	inv.remove(B.PLANKS,inv.count_of(B.PLANKS))
	await click(sheet.card.get_node('Deliver'))
	assert(inv.gold==gold and live.xp==xp and live.state.writs.size()==2)
	await press(KEY_ESCAPE)
	inv.add(B.PLANKS,12)
	inv.add(116,4)
	await press(Bindings.key('interact'))
	sheet = live.get_node('CharacterSheet')
	await click(sheet.card.get_node('Deliver'))
	assert(inv.gold>gold and live.xp!=xp and inv.count_of(B.PLANKS)==0)
	assert(live.state.writs.size()==1 and inv.rewards.has('writ/royal/beacons'))
	var reward:int=inv.gold
	var after:int=live.xp
	await capture('settled')
	check_layout(sheet.card)
	assert('Already' in live.writs.deliver(live,sheet.journal.source,sheet.journal.receipt))
	assert(inv.gold==reward and live.xp==after)
	await press(KEY_ESCAPE)
	w._day=8
	await approach(board,2.1)
	var prior:Dictionary=live.state.writs.values()[0]
	if prior.kind=='kiln': assert(prior.stage==1)
	var job:Dictionary=live.writs.BOOK[prior.kind]
	for need in job.needs: inv.add(need[0],need[1])
	await press(Bindings.key('interact'))
	sheet=live.get_node('CharacterSheet')
	assert(sheet.card.has_node('Deliver') and sheet.card.has_node('Next'))
	await tap(sheet.card.get_node('Deliver'))
	assert(live.state.writs.is_empty() and inv.gold==reward+job.gold)
	await tap(sheet.card.get_node('Next'))
	assert(sheet.card.has_node('Accept'))
	print('WRIT_LOCAL ',job.title,' paid ',job.gold,' gold and new posting on day ',w._day)
	await press(KEY_ESCAPE)
	await create_timer(1.0).timeout
	w.queue_free()
	await process_frame
	await process_frame
	await boot()
	assert(w._day==8 and live.state.writs.is_empty() and w._inventory.gold==reward+job.gold)
	assert(live.state.writ_done.size()==2 and live.writs.paid(live,prior.id))
	w.queue_free()
	await process_frame
	await process_frame
	print('WRIT_LIVE_OK')
	quit()
