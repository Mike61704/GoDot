extends 'res://tests/writ_live.gd'
## Real world, input adapter, paused shops, Journal, acceptance and payment.
const Issuers = preload('res://scripts/charter_issuers.gd')
const HOME := '(0, 0)/'
var touch:bool

func interact():
	if touch: await zone('interact')
	else: await press(Bindings.key('interact'))

func check_source(channel:String,actor:String):
	assert(paused and w.player.inventory_open and not w.player.captured())
	var sheet = live.get_node('CharacterSheet')
	var source:Dictionary = sheet.journal.source
	assert(sheet.page=='Journal' and source.channel==channel and source.key==HOME+actor)
	assert(Issuers.in_reach(live,source))
	var offers:Array=live.writs.offers(live,source)
	assert(not offers.is_empty(),'No real offers: '+channel)
	if channel=='guild':
		assert(offers.size()==4)
		for tier in 4:
			assert(offers[tier].tier==tier)
			assert(live.writs.BOOK[offers[tier].kind].get('item',0)==[0,0,664,665][tier])
	var job:Dictionary=offers.back()
	assert(live.writs.accept(live,source,job).begins_with('Accepted'))
	var active:Dictionary=live.writs.active(live)[job.id]
	assert(live.writs.valid(active) and live.state.wayfinder.track=='writ/'+job.id)
	var entry:Dictionary=live.writs.BOOK[job.kind]
	if channel=='resident':
		var today:int=w._day
		while WorldGen._hash2(live.gen._seed,source.key.hash(),live.writs.week(w._day))%3==0:
			w._day+=7
			assert(w._day<today+224)
		assert(Issuers.in_reach(live,source))
		assert(live.writs.offers(live,source).is_empty(),'Quiet week permits turn-in only')
		w._day=today
	if entry.has('field'):
		assert(live.writs.deliver(live,source,active).begins_with('Finish'))
	else:
		var inv:PlayerInventory=w._inventory
		for need in entry.needs: assert(inv.add(need[0],need[1])==need[1])
		var purse:int=inv.gold
		assert(live.writs.deliver(live,source,active).begins_with('Received'))
		assert(inv.gold==purse+entry.gold and live.writs.paid(live,job.id))
		assert(not live.writs.deliver(live,source,active).begins_with('Received'))
	print('CHARTER_JOURNAL ',channel,' ',source.key,' ',source.issuer,' ',job.kind)
	if touch: await zone('back')
	else: await press(KEY_ESCAPE)
	assert(not paused and not w.player.inventory_open and w.player.captured())

func picture(tag:String):
	var out := OS.get_environment('CHARTER_VIEW')
	if out=='' or DisplayServer.get_name()=='headless': return
	for i in 4: await RenderingServer.frame_post_draw
	var file := out.path_join('issuers_%s_%d%s.png'%[tag,root.size.x,'_touch' if touch else ''])
	assert(root.get_texture().get_image().save_png(file)==OK)
	print('CHARTER_VIEW ',file)

func check_button(b:Button):
	assert(b.is_visible_in_tree() and not b.disabled)
	var rect := b.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,b.size)
	assert(root.get_visible_rect().encloses(rect))
	if touch: assert(not w.get_node('TouchControls').zones.back.intersects(rect))

func resident_delivery(parent:Dictionary) -> bool:
	var source := Issuers.resident(parent)
	var today:int = w._day
	var offers:Array = live.writs.offers(live,source)
	assert(offers.size()==3)
	# Play the delivery through the Journal, with receipts for both field requests.
	var job:Dictionary = offers.pop_front()
	var entry:Dictionary = live.writs.BOOK[job.kind]
	var inv:PlayerInventory = w._inventory
	for other in offers: inv.rewards['writ/'+other.id]=true
	var sheet = live.get_node('CharacterSheet')
	assert(sheet.journal.source==source and live.writs.offers(live,source)==[job])
	if touch: await tap(sheet.card.get_node('Accept'))
	else: await click(sheet.card.get_node('Accept'))
	assert(live.writs.active(live).has(job.id))
	if touch: await zone('back')
	else: await press(KEY_ESCAPE)
	while Issuers.has_posting(live,parent.key):
		w._day += 7
		assert(w._day<today+224)
	assert('Has work' in live.interact(base,false))
	for need in entry.needs: assert(inv.add(need[0],need[1])==need[1])
	var gold := inv.gold
	await interact()
	live.clock += 1
	await interact()
	sheet = live.get_node('CharacterSheet')
	assert(sheet.journal.source==source and not sheet.card.has_node('Accept'))
	if touch: await tap(sheet.card.get_node('Deliver'))
	else: await click(sheet.card.get_node('Deliver'))
	assert(inv.gold==gold+entry.gold and live.writs.paid(live,job.id))
	if touch: await zone('back')
	else: await press(KEY_ESCAPE)
	assert('work' not in live.interact(base,false))
	print('CHARTER_DELIVERY ',job.kind,' accepted day=',today,' paid day=',w._day)
	w._day = today
	return 'work' not in live.interact(base,false)

func legacy_tenant() -> bool:
	# Recreate an active delivery issued by a tenant in an earlier build.
	var tenant:Dictionary = live.actors[HOME+'ward/46/-28']
	var source := Issuers.resident(tenant)
	var service = live.writs
	var job:Dictionary = service.Charters.postings(live,source,0).front()
	assert(service.valid(job) and not job.has('field'))
	service.active(live)[job.id] = job
	tenant.node.position = base+Vector3.FORWARD*2
	tenant.node.show()
	var reachable:bool = service.in_reach(live,source)
	var closed:bool = service.offers(live,source).is_empty()
	var entry:Dictionary = service.BOOK[job.kind]
	for need in entry.needs: assert(w._inventory.add(need[0],need[1])==need[1])
	var gold:int = w._inventory.gold
	var xp:int = live.xp
	# The issuer no longer mounts after a renovation. Use the local board.
	live.remove_actor(tenant.key)
	await approach(board,2.1)
	var post:Dictionary = service.nearby(live,w.player.position-Vector3.UP*.85)
	assert(not post.is_empty() and post.town==HOME)
	var fallback:bool = service.matches(post,job) and service.destination(job,live).is_equal_approx(post.node.global_position)
	print('WARD_RECOVERY tenant=',reachable,' new_offers_blocked=',closed,' board=',fallback)
	if not (reachable and closed and fallback): return false
	assert(not service.matches(post.merged({town='(1, 0)/'},true),job))
	assert(not service.matches(post,job.merged({issuer_key=HOME+'family/0'},true)))
	assert(not service.in_reach(live,source))
	await interact()
	var sheet = live.get_node('CharacterSheet')
	assert(sheet.journal.source==post and sheet.card.has_node('Deliver'))
	if touch: await tap(sheet.card.get_node('Deliver'))
	else: await click(sheet.card.get_node('Deliver'))
	assert(service.paid(live,job.id) and not service.active(live).has(job.id))
	assert(service.deliver(live,post,job)=='Already settled.')
	assert(w._inventory.gold==gold+entry.gold and live.xp==xp+entry.xp)
	if touch: await zone('back')
	else: await press(KEY_ESCAPE)
	w.player.position=base+Vector3.UP*.85
	return true

func run():
	if DisplayServer.get_name()=='headless': root.size=Vector2i(1280,720)
	await boot()
	touch = w.player.touch_mode
	w.player.set_physics_process(false)
	w.player.position = base+Vector3.UP*.85
	w.player.view_pitch = -.1
	w.player.view_yaw = 0
	w.player.move_and_turn(.016,Vector2.ZERO,0,-.1)
	live.set_physics_process(false)
	live.populate(base)
	for a in live.actors.values(): a.node.hide()
	if not await legacy_tenant():
		quit(1)
		return
	var parent:Dictionary = live.actors[HOME+'family/0']
	parent.node.position = base+Vector3.FORWARD*2
	parent.node.show()
	parent.pause = live.clock+45
	for week in 32:
		w._day = week*7+1
		if Issuers.available(live,parent): break
	assert('Has work' in live.interact(base,false))
	await interact()
	assert(not paused and live.message.begins_with('Parent:'))
	live.clock += 1
	live._physics_process(.016)
	assert('about work' in live.label.text, live.label.text)
	await picture('talk')
	if touch: await interact()
	else: await pad(JOY_BUTTON_X)
	assert(await resident_delivery(parent),'Paid week still advertises work')
	for week in 32:
		w._day += 7
		if Issuers.available(live,parent): break
	assert('Has work' in live.interact(base,false))
	await interact()
	live.clock += 1
	await interact()
	await check_source('resident','family/0')
	parent.node.hide()
	w._time = .5
	var smith:Dictionary = live.actors[HOME+'blacksmith']
	smith.node.show()
	for i in 800:
		live.resident(smith,.05)
		if smith.has('shop_action'): break
	var feet:Vector3 = smith.node.position+Vector3.BACK*1.4
	w.player.position = feet+Vector3.UP*.85
	assert('Trade with Blacksmith' in live.interact(feet,false))
	await interact()
	var panel = live.get_child(-1)
	var order := panel.card.get_node('Orders') as Button
	check_button(order)
	await picture('smith')
	var preview := panel.card.find_children('*','TextureRect',false,false)[0] as TextureRect
	for label in panel.card.find_children('*','Label',false,false):
		assert(not label.get_rect().intersects(preview.get_rect()),'Preview covers '+label.text+' '+str(preview.get_rect()))
	if touch: await tap(order)
	else:
		await pad(JOY_BUTTON_DPAD_RIGHT)
		await pad(JOY_BUTTON_DPAD_RIGHT)
		assert(root.gui_get_focus_owner()==order)
		await pad(JOY_BUTTON_A)
	await check_source('shop','blacksmith')
	var hall := base+Vector3(30,0,18.5)
	w.player.position = hall+Vector3.UP*.85
	live.mage_hall.tick(live,hall)
	await physics_frame
	assert('Archmage' in live.interact(hall,false))
	await interact()
	panel = live.get_node('Merchant')
	if touch: await tap(panel.card.get_node('Join'))
	else: await click(panel.card.get_node('Join'))
	order = panel.card.get_node('Orders')
	check_button(order)
	await picture('guild')
	if touch: await tap(order)
	else: await click(order)
	await check_source('guild','guild/archmage')
	w.queue_free()
	await process_frame
	await process_frame
	print('CHARTER_ISSUERS_LIVE_OK touch=',touch,' size=',root.size)
	quit()
