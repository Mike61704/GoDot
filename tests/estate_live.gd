extends 'res://tests/writ_live.gd'
## The only fixture is the ward provider. Run with -- --wards for physical lots
## or -- --touch for the mobile interaction path. Always use disposable APPDATA.
const TOWN := '(0, 0)/'
const POST := TOWN+'court/steward'
const PRICE := [1250,3200,7500]
var lots:Array
var desk:Vector3
var touch:bool

func listings(_live,town:String) -> Array:
	return lots if town==TOWN else []

func photo(tag:String):
	var dir:=OS.get_environment('ESTATE_VIEW')
	if dir.is_empty() or DisplayServer.get_name()=='headless': return
	for i in 5: await RenderingServer.frame_post_draw
	var path:=dir.path_join(tag+'.png')
	assert(root.get_texture().get_image().save_png(path)==OK)
	print('ESTATE_VIEW ',path)

func activate(button:Button):
	assert(button.visible and not button.disabled)
	if touch: await tap(button)
	else: await click(button)

func stick(move:Vector2):
	for axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
		var event:=InputEventJoypadMotion.new()
		event.axis=axis
		event.axis_value=move.x if axis==JOY_AXIS_LEFT_X else move.y
		root.push_input(event,true)

func aim_at(button:Button):
	var cursor:=root.get_node('GraphicsBoot/PadInput/Pointer') as Node2D
	var target:=button.get_global_transform_with_canvas()*(button.size*.5)
	for frame in 200:
		var delta:=target-cursor.position
		if cursor.visible and delta.length()<12: break
		stick(delta.normalized()*clampf(delta.length()/100,.4,1))
		await process_frame
	stick(Vector2.ZERO)
	await process_frame
	assert(cursor.visible and cursor.position.distance_to(target)<14)
	print('ESTATE_CURSOR ',cursor.position,' ',button.name)
	await pad(JOY_BUTTON_A)
	await process_frame

func check_card(card:Control):
	var vp:=root.get_visible_rect()
	for b in card.get_children():
		if not b.visible or not (b is Button or b is Label): continue
		var rect:Rect2=b.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,b.size)
		assert(vp.encloses(rect),b.text+' outside window')
		if touch: assert(not w.get_node('TouchControls').zones.back.intersects(rect),'Back overlaps '+b.text)
		for other in card.get_children():
			if b==other or not other.visible or not (other is Button or other is Label): continue
			assert(not b.get_rect().intersects(other.get_rect()),b.text+' overlaps '+other.text)

func walk_from_gate():
	await approach(base+Vector3(11,0,7),-2)
	var player=w.player
	player.set_physics_process(false)
	for point in [Vector2(11,14),Vector2(19,14),Vector2(19,24),Vector2(21,24)]:
		for frame in 300:
			await physics_frame
			var rel:Vector3=player.position-base
			var remaining:Vector2=point-Vector2(rel.x,rel.z)
			if remaining.length()<.12: break
			assert(frame<299 and absf(rel.y-.85)<1.25,'Blocked on walk from gate at '+str(rel))
			player.move_and_turn(1.0/60,Vector2(-remaining.x,remaining.y).normalized(),PI,-.18)
	player.set_physics_process(true)
	await physics_frame
	assert(player.is_on_floor())
	print('ESTATE_WALK ',player.position)

func run():
	if DisplayServer.get_name()=='headless': root.size=Vector2i(1280,720)
	await boot()
	touch=w.player.touch_mode
	assert(touch==OS.get_cmdline_user_args().has('--touch'))
	var wards:=OS.get_cmdline_user_args().has('--wards')
	await approach(king,-2)
	assert('King' in live.interact(w.player.position-Vector3.UP*.85,false))
	await photo('court')
	assert(live.actors.has(POST))
	desk=live.actors[POST].node.position
	if OS.get_cmdline_user_args().has('--walk'): await walk_from_gate()
	else: await approach(desk,-1.8)
	assert('Steward' in live.interact(w.player.position-Vector3.UP*.85,false))
	await photo('steward')
	var inv:PlayerInventory=w._inventory
	if wards:
		lots=live.estates.source.call(live,TOWN)
		assert(not lots.is_empty(),'Missing starter ward integration')
		print('ESTATE_WARDS ',lots)
	else:
		lots=[{id=TOWN+'rose',title='Rose Cottage',size=0,door=base+Vector3(11,0,4),bed=base+Vector3(11,0,8)},
			{id=TOWN+'oak',title='White Oak House',size=1,door=base+Vector3(19,0,18),bed=base+Vector3(19,0,23)},
			{id=TOWN+'spire',title='The Three Spires',size=2,door=base+Vector3(11,0,13),bed=base+Vector3(11,0,14)}]
		live.estates.source=listings
	var balance:=0
	for lot in lots: balance+=PRICE[lot.size]
	inv.gold=balance
	if touch: await zone('interact')
	else: await press(Bindings.key('interact'))
	assert(paused and w.player.inventory_open)
	var panel=live.get_node('Estates')
	var card:Control=panel.card
	if not card.has_node('Track') or not card.has_node('Next'):
		print('ESTATE_MISSING: no way to view another house or track its door')
		quit(1)
		return
	check_card(card)
	await photo('register')
	await activate(panel.review)
	check_card(card)
	if touch: await zone('back')
	else: await press(KEY_ESCAPE)
	assert(paused and not panel.reviewing and inv.gold==balance)
	if OS.get_cmdline_user_args().has('--stick'): await aim_at(panel.track_button)
	else: await activate(card.get_node('Track'))
	var target:String=live.wayfinder.tracked(live)
	assert(target.begins_with('pin/'))
	assert(live.wayfinder.markers(live).any(func(m): return m.id==target and m.pos==Vector2(lots[0].door.x,lots[0].door.z)))
	for i in lots.size():
		var lot:Dictionary=lots[i]
		var receipt:String='estate/'+lot.id
		if i>0: await activate(card.get_node('Next'))
		assert(panel.heading.text==lot.title and str(PRICE[lot.size]) in panel.terms.text)
		if i==1: await photo('medium')
		if i==2: await photo('large')
		if not touch and i==1:
			await pad(JOY_BUTTON_DPAD_DOWN)
			assert(root.gui_get_focus_owner()==panel.next)
			await pad(JOY_BUTTON_DPAD_UP)
			assert(root.gui_get_focus_owner()==panel.review)
			await pad(JOY_BUTTON_A)
			assert(root.gui_get_focus_owner()==panel.close_button)
			await pad(JOY_BUTTON_DPAD_LEFT)
			assert(root.gui_get_focus_owner()==panel.confirm)
		else: await activate(panel.review)
		if i==0: await photo('review')
		assert(inv.gold==balance and not inv.rewards.has(receipt))
		if not touch and i==1: await pad(JOY_BUTTON_A)
		else: await activate(panel.confirm)
		balance-=PRICE[lot.size]
		assert(inv.gold==balance and inv.rewards.has(receipt))
		assert(panel.bind.visible and not panel.review.visible and 'Owned' in panel.terms.text)
		check_card(card)
		var saved:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(inv._path())).inventory
		assert(saved.gold==balance and saved.rewards.has(receipt))
		assert(not live.state.has('royal_bed'))
		if i==0: await photo('owned')
	await activate(panel.bind)
	assert(live.Beds._saved(live)==lots.back().bed)
	await photo('home')
	if touch: await zone('back')
	else: await press(KEY_ESCAPE)
	assert(not paused and w.player.captured())
	if touch: await zone('interact')
	else: await pad(JOY_BUTTON_X)
	assert(paused and live.has_node('Estates'))
	panel=live.get_node('Estates')
	assert('Owned' in panel.terms.text)
	if lots.size()>1:
		await activate(panel.bind)
		assert(live.Beds._saved(live)==lots[0].bed)
	if touch: await activate(panel.close_button)
	else: await pad(JOY_BUTTON_B)
	assert(not paused and w.player.captured())
	if wards:
		var cottage:Dictionary=lots.filter(func(l):return '/yard/' in l.id).front()
		var inside:Vector3=cottage.door.lerp(cottage.bed,.4)+Vector3(.95,.86,0)
		w.player.position=inside
		w.player.velocity=Vector3.ZERO
		for frame in 5: await physics_frame
		assert(w.player.is_on_floor() and w.player.position.distance_to(inside)<.05)
		assert(w._save_player())
		w.flush_dirty()
		w.queue_free()
		await process_frame
		await process_frame
		await boot()
		inv=w._inventory
		assert(inv.rewards.has('estate/'+cottage.id) and w.player.position.distance_to(inside)<.05)
		var listed:bool=live.estates.source.call(live,TOWN).has(cottage)
		var furnished:bool=not live.homes[TOWN].nearby(cottage.door).is_empty()
		print('ESTATE_RESUME ',cottage.title,' pos=',w.player.position,' listed=',listed,' furnished=',furnished)
		assert(listed and furnished and w.player.is_on_floor())
	print('ESTATE_LIVE_OK lots=',lots.size(),' touch=',touch,' wards=',wards,' gold=',inv.gold)
	quit()
